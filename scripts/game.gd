## In-game controller: owns the world, player, camera and UI, and turns
## interactions into gameplay.
class_name Game
extends Node3D

signal exit_to_menu
signal reload_requested(slot: String)

const WORKSHOP_SPAWN := Vector3(0.0, 0.05, -2.5)
const COT_SPAWN := Vector3(5.0, 0.05, 3.2)
## Back from a trip you arrive by the city route map at the bus stop.
const ROUTE_SPAWN := Vector3(-17.6, 0.05, -12.6)

var world: World
var player: Player
var camera: Camera3D
var ui: GameUI
var post_fx: PostFX
var new_game := false
var _was_outside := false
var _passing_out := false
var district: DistrictWorld
var labs_world: LabsWorld
var _travelling := false

func _ready() -> void:
	world = World.new()
	add_child(world)
	player = Player.new()
	add_child(player)
	camera = Camera3D.new()
	camera.set_script(load("res://scripts/world/follow_camera.gd"))
	add_child(camera)
	camera.target = player
	camera.snap()
	world.follow = player
	post_fx = PostFX.new()
	post_fx.add_to_group("post_fx")
	add_child(post_fx)
	ui = GameUI.new()
	add_child(ui)
	ui.hud.player = player
	ui.hud.interact_pressed.connect(_interact)
	ui.pause_action.connect(_on_pause_action)
	ui.return_to_workshop.connect(_return_to_workshop)
	ui.travel_requested.connect(travel_to)
	_setup_prompts()
	EventBus.objective_changed.connect(world.refresh_markers)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.mission_completed.connect(func(_m): world.refresh_markers())
	EventBus.power_outage.connect(func(): camera.shake(0.6))
	EventBus.weather_changed.connect(func(_s): _update_audio())
	EventBus.game_loaded.connect(_apply_area)
	EventBus.flag_set.connect(func(_f): _check_unlocks.call_deferred())
	EventBus.flag_set.connect(func(f: String):
		if f == "c5_power_on" and district and district.data.id == "level_b":
			_relight.call_deferred())
	EventBus.inventory_changed.connect(func(): _check_unlocks.call_deferred())
	EventBus.power_changed.connect(func(): _update_audio())
	GameState.in_game = true
	ResourceManager.active = true
	if Travel.in_district() or in_labs():
		_apply_area()
	world.refresh_markers()
	_was_outside = player.is_outside()
	_update_audio(true)
	_check_unlocks.call_deferred()
	if new_game:
		_start_new_game()
	else:
		ui.hud.show_toast("Welcome back, %s." % GameState.player_name, "save")

func _exit_tree() -> void:
	get_tree().paused = false
	GameState.in_game = false
	ResourceManager.active = false
	# Ambience is not stopped here: this runs after the next screen (menu or a
	# reloaded game) has already set its own ambience, and used to silence it.

func _start_new_game() -> void:
	QuestManager.start("m01_silence", false)
	var card := ui.show_chapter_card("THE SILENCE", "CHAPTER 1", "Day 9 after the blackout.\nA small workshop. A flat battery. A radio that heard something before it died.")
	AudioManager.play_music("music_story")
	card.done.connect(func():
		DialogueManager.start("intro")
		_update_audio(true)
		SaveManager.save_game())

# ------------------------------------------------------------ input & loop

func _unhandled_input(event: InputEvent) -> void:
	if DialogueManager.is_active():
		return
	if event.is_action_pressed("interact") and not ui.is_blocking():
		_interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not ui.is_blocking():
		ui.open_panel("pause")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory") and not ui.is_blocking():
		ui.open_panel("inventory")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map") and not ui.is_blocking():
		ui.open_panel("network", {"console": not player.is_outside()})
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	# App going to the background (phone call, home button): save and pause.
	# Closing the window is handled (and saved) once, by main.gd.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if GameState.in_game:
			SaveManager.save_game("auto")
		if ui and not ui.is_blocking() and not DialogueManager.is_active():
			ui.open_panel("pause")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if ui.is_blocking():
			ui.close_panels()
		else:
			ui.open_panel("pause")

func _process(_delta: float) -> void:
	var outside := player.is_outside()
	if outside != _was_outside:
		_was_outside = outside
		_update_audio()
	if GameState.health <= 0.0 and not _passing_out:
		_pass_out()

## Ambience always follows location, weather and power; music only changes
## outside conversations (unless forced) so story moments keep their track.
func _update_audio(force := false) -> void:
	var music_ok := force or not DialogueManager.is_active()
	var wx: Dictionary = ResourceManager.weather_params()
	var rain_v: float = wx["rain"] * 0.9
	var wind_v: float = 0.25 + maxf(float(wx["rain"]) * 0.5, float(wx.get("wind", 0.0)) * 0.6)
	var outside := player.is_outside() and not (district != null and district.data.hazard == "dark")
	# Indoors the weather is quieter and low-pass filtered, as if heard through walls.
	AudioManager.set_ambient_muffled(not outside)
	if outside:
		if music_ok:
			AudioManager.play_music("music_explore")
		AudioManager.set_ambient({"workshop_hum": 0.0, "street_drone": 0.45, "rain_loop": rain_v, "wind_loop": wind_v})
	else:
		if music_ok:
			AudioManager.play_music("music_workshop")
		AudioManager.set_ambient({"workshop_hum": 0.35 if ResourceManager.is_powered() else 0.08, "street_drone": 0.1,
			"rain_loop": rain_v * 0.6, "wind_loop": wind_v * 0.45})

# ------------------------------------------------------------ interactions

func _setup_prompts() -> void:
	var it: Dictionary = world.interactables
	it["labs_hatch"].prompt_provider = func() -> String:
		return "Climb down to the lab annex" if WorkshopManager.labs_unlocked() else "Basement hatch (no power down there)"
	it["tower"].prompt_provider = func() -> String:
		if not NetworkManager.tower_repaired():
			return "Repair junction box"
		if InventoryManager.total_count("yagi_antenna") > 0 and not NetworkManager.yagi_mounted():
			return "Mount Yagi antenna"
		return "Tower status"
	it["car"].prompt_provider = func() -> String:
		return "Search wrecked car" if GameState.has_flag("car_salvaged") else "Salvage car radio"
	it["comm_lab"].prompt_provider = func() -> String:
		return "Inspect old radio" if not GameState.has_flag("radio_inspected") else "Use radio"
	it["cot"].prompt_provider = func() -> String:
		return "Rest (3 h) & save"
	for id in LootTables.CONTAINERS.keys():
		if it.has(id):
			var cid: String = id
			var base: String = it[id].prompt
			it[id].prompt_provider = func() -> String:
				return LootTables.search_label(cid, base.to_lower())

func _interact() -> void:
	if DialogueManager.is_active() or ui.is_blocking():
		return
	var t := player.current_target
	if t == null:
		return
	AudioManager.play_sfx("ui_click", -10.0)
	match t.id:
		"power_station":
			ui.open_panel("power")
		"electronics_bench":
			ui.open_panel("bench")
		"component_storage":
			ui.open_panel("storage")
		"comm_lab":
			if not GameState.has_flag("radio_inspected"):
				AudioManager.play_sfx("radio_static", -6.0)
				DialogueManager.start("old_radio")
			else:
				ui.open_panel("radio")
		"network_console":
			ui.open_panel("network", {"console": true})
		"research_station":
			_read_note("note_workshop")
			ui.open_panel("research")
		"cot":
			_rest()
		"locker":
			ui.open_panel("wardrobe")
		"car":
			_car()
		"tower":
			_tower()
		"route_board", "district_exit":
			ui.open_panel("travel")
		"labs_hatch":
			if WorkshopManager.labs_unlocked():
				enter_labs()
			else:
				EventBus.toast.emit("The hatch leads to the old basement, but it's pitch dark and the wiring is dead. Get the workshop powered first.", "info")
		"labs_exit":
			exit_labs()
		"contract_board", "contract_board_labs":
			if ContractManager.board_unlocked():
				ui.open_panel("contracts")
			else:
				EventBus.toast.emit("An empty corkboard. Once the workshop has power, survivors will pin jobs here.", "info")
		_:
			if t.id.begins_with("lab_room_"):
				var rid := t.id.substr(9)
				if WorkshopManager.has_lab(rid):
					var ps := WorkshopManager.available_projects(rid)
					ui.open_panel("labs", {"tab": "projects", "project": ps[0].id if not ps.is_empty() else ""})
				else:
					ui.open_panel("labs", {"tab": "rooms"})
				return
			if t.id.begins_with("npc_"):
				NpcManager.talk(t.id.substr(4))
			elif t.id.begins_with("dn_"):
				_read_district_note(t.id)
			elif t.id.begins_with("rf_site_"):
				_investigate_rf(t.id.substr(8))
			elif t.id.begins_with("net_node_"):
				var nid: String = t.id.substr(9)
				NetGrid.inspect(nid)
				ui.open_panel("netops", {"node": nid})
			elif t.id.begins_with("saga_"):
				_saga_site(t.id.substr(5))
			elif t.id.begins_with("restore_"):
				var rid: String = t.id.substr(8)
				if rid == "shelter" and Restoration.claim_pantry():
					return
				ui.open_panel("restore", {"project": rid})
			elif LootTables.is_container(t.id):
				_open_container(t.id)

func _read_note(note_id: String) -> void:
	if GameState.has_flag(note_id):
		return
	var n: Dictionary = LootTables.NOTES[note_id]
	GameState.add_journal(note_id, n["title"], n["body"], "note")
	GameState.set_flag(note_id)
	GameState.add_xp("exploration", 10)

func _open_container(id: String) -> void:
	AudioManager.play_sfx("container_open", -4.0, 0.1)
	var def: Dictionary = LootTables.container_def(id)
	if def.has("note"):
		_read_note(def["note"])
	if not GameState.has_flag("searched_" + id):
		GameState.set_flag("searched_" + id)
		GameState.add_xp("exploration", 8)
		if id.begins_with("dc_"):
			GameState.add_xp("exploration", 20)
			var d: DistrictData = Data.district(id.substr(3))
			EventBus.toast.emit("Hidden stash! %s" % String(d.cache.get("hint", "")), "item")
			AudioManager.play_sfx("pickup")
	ui.open_panel("container", {"id": id})

## A note lying around in a district: read it as a short scene, keep it in
## the journal. Reading can complete objectives ("read_<id>" flags).
func _read_district_note(id: String) -> void:
	var n := Travel.note_def(id)
	if n.is_empty():
		return
	AudioManager.play_sfx("ui_click", -4.0)
	var first := not GameState.has_flag("read_" + id)
	GameState.add_journal(id, String(n["title"]), String(n["body"]), "note")
	var dd := DialogueData.new()
	dd.id = "note_" + id
	dd.lines = [{"speaker": "narrator", "text": String(n["title"]).to_upper()}, {"speaker": "narrator", "text": String(n["body"])}]
	DialogueManager.start_data(dd)
	if first:
		GameState.set_flag("read_" + id)
		GameState.add_xp("exploration", 10)

## Story places in Chapters 3 to 6 (see Saga.SITES).
func _saga_site(id: String) -> void:
	var r := Saga.interact(id)
	if r.has("panel"):
		ui.open_panel(String(r["panel"]))
	elif r.has("dialogue"):
		DialogueManager.start(String(r["dialogue"]))
	elif r.has("tape"):
		var s: Dictionary = Saga.SITES[id]
		AudioManager.play_sfx("radio_static", -8.0)
		Saga.take_tape(id)
		var dd := DialogueData.new()
		dd.id = "tape_" + id
		dd.lines = [{"speaker": "narrator", "text": String(s["title"]).to_upper()}, {"speaker": "narrator", "text": String(s["body"])}]
		DialogueManager.start_data(dd)

## Closing card for Chapters 3 to 5, or the epilogue after Chapter 6. The
## next chapter opens when the card is dismissed.
func _saga_card(n: int) -> void:
	GameState.set_flag("c%d_card_shown" % n)
	AudioManager.play_music("music_story")
	var card: ChapterCard
	if n == Saga.LAST_CHAPTER:
		card = ui.show_epilogue()
	else:
		card = ui.show_chapter_card(String(Saga.CHAPTERS[n]["title"]), "CHAPTER %d COMPLETE" % n, "%s\n\n%s" % [Saga.chapter_card_text(n), _chapter_stats()])
	card.done.connect(func():
		_update_audio(true)
		EventBus.chapter_completed.emit(n)
		Saga.begin(n + 1)
		if n == Saga.LAST_CHAPTER:
			EventBus.toast.emit("The city is still yours. The Lantern file (Workshop menu) keeps the epilogue.", "mission")
		SaveManager.save_game())

## Walk up to a transmitter found with the direction finder.
func _investigate_rf(id: String) -> void:
	var res := RfManager.investigate(id)
	if not res.get("ok", false):
		return
	AudioManager.play_sfx("pickup" if not res.get("again", false) else "ui_click", -4.0)
	var dd := DialogueData.new()
	dd.id = "rf_find_" + id
	dd.lines = [{"speaker": "narrator", "text": String(res["title"]).to_upper()}, {"speaker": "narrator", "text": String(res["body"])}]
	DialogueManager.start_data(dd)

# ------------------------------------------------------------ travel

## Walk to a district (or home): time passes, the scene swaps behind a fade.
func travel_to(id: String) -> void:
	if _travelling:
		return
	var why := Travel.blocker(id)
	if why != "":
		EventBus.toast.emit(why, "warning")
		return
	_travelling = true
	player.controls_enabled = false
	await ui.fade_to(1.0, 0.5).finished
	var mins := Travel.minutes_to(id)
	var by_boat := id == "platform" or Travel.area() == "platform"
	Travel.go(id)
	_apply_area()
	await get_tree().create_timer(0.25).timeout
	await ui.fade_to(0.0, 0.6).finished
	player.controls_enabled = true
	_travelling = false
	if id == Travel.HOME:
		_auto_store()
		EventBus.toast.emit("%s (%d min). %s." % ["Mara's boat takes you home" if by_boat else "You walk home", int(mins), GameState.clock_string()], "info")
	else:
		var d: DistrictData = Data.district(id)
		EventBus.toast.emit("%s · %d min %s. %s" % [d.display_name, int(mins), "by boat" if by_boat else "on foot", _arrival_hint(d)], "mission")
	SaveManager.save_game("auto")

## The mains come back while you stand there: build the place again with its
## lights and screens on, and leave the player where they are.
func _relight() -> void:
	if district == null:
		return
	var at := player.position
	remove_child(district)
	district.queue_free()
	district = null
	_apply_area()
	player.position = at
	camera.snap()

func _arrival_hint(d: DistrictData) -> String:
	match d.hazard:
		"electric":
			return "Stay clear of the live transformers."
		"wind":
			return "The wind up here wears you out."
		"dark":
			return "No daylight down here."
	if NpcManager.has_perk("scout") and not GameState.has_flag("searched_" + Travel.cache_id(d.id)):
		return "Noor marked a hiding place."
	if Skills.has("cache_sense") and not GameState.has_flag("searched_" + Travel.cache_id(d.id)):
		return "You spot a likely hiding place."
	return "Search everything; the exit sign leads back to the map."

## Build or drop the district scene so the world matches the saved area.
func _apply_area() -> void:
	var a := Travel.area()
	if a != Travel.HOME and Data.district(a) == null:
		GameState.world["area"] = Travel.HOME
		a = Travel.HOME
	if district and (a == Travel.HOME or district.data.id != a):
		remove_child(district)
		district.queue_free()
		district = null
	var home := a == Travel.HOME
	var labs := home and in_labs()
	if not home:
		GameState.world["in_labs"] = false
	for n in ["Workshop", "Street"]:
		world.get_node(n).visible = home and not labs
	for n in world.npcs.values():
		n.visible = home and not labs
	if labs_world:
		labs_world.visible = labs
	if labs:
		if labs_world == null:
			labs_world = LabsWorld.new()
			labs_world.setup(world)
			add_child(labs_world)
		if player.position.x < 500.0:
			player.position = LabsWorld.ORIGIN + LabsWorld.SPAWN
		world.rain.visible = false
	elif home:
		if player.position.z < -500.0:
			player.position = ROUTE_SPAWN
		if player.position.x > 500.0:
			player.position = World.LAB_HATCH + Vector3(0, 0.05, -1.2)
		world.rain.position = Vector3(0, 14, -25)
		world.rain.visible = true
	else:
		if district == null:
			district = DistrictWorld.new()
			district.setup(Data.district(a), world)
			add_child(district)
		player.position = DistrictWorld.ORIGIN + DistrictWorld.SPAWN
		world.rain.position = DistrictWorld.ORIGIN + Vector3(0, 14, -6)
		world.rain.visible = district.data.hazard != "dark"
	world.set_underground(labs or (district != null and district.data.hazard == "dark"),
		district != null and district.data.id == "level_b" and GameState.has_flag("c5_power_on"))
	player.velocity = Vector3.ZERO
	camera.snap()
	world.refresh_markers()
	_update_audio(true)

## Tell the player once when new places open up on the travel map.
func _check_unlocks() -> void:
	if not GameState.in_game:
		return
	var fresh := Travel.newly_unlocked()
	if fresh.is_empty():
		return
	var names: Array = []
	for id in fresh:
		names.append(Data.district(id).display_name)
	GameState.add_journal("travel_map", "The city route map", "The old transit map by the bus stop shows the whole city. From there, or from the Workshop menu while outside, you can walk to any district you know a way into. Walking takes time and energy.", "note")
	EventBus.toast.emit(("New place on the travel map: " if names.size() == 1 else "New places on the travel map: ") + ", ".join(names), "mission")

func _car() -> void:
	if GameState.has_flag("car_salvaged"):
		if LootTables.contents("car").is_empty():
			EventBus.toast.emit("Nothing useful left in the car.", "info")
		else:
			ui.open_panel("container", {"id": "car"})
		return
	if InventoryManager.total_count("toolkit") <= 0:
		EventBus.toast.emit("The radio is bolted into the dash. You need a toolkit (try the bench drawer in the workshop).", "warning")
		AudioManager.play_sfx("beep_err", -6.0)
		return
	AudioManager.play_sfx("container_open")
	AudioManager.play_sfx("solder", -4.0)
	GameState.world["containers"]["car"] = LootTables.CAR_SALVAGE.duplicate()
	GameState.set_flag("car_salvaged")
	GameState.add_xp("electronics", 15)
	EventBus.toast.emit("You pry the car radio loose and strip it for parts.", "item")
	ui.open_panel("container", {"id": "car"})

func _tower() -> void:
	if not NetworkManager.tower_repaired():
		var need := {"fuse_10a": 1, "copper_wire": 2}
		if not InventoryManager.has_all(need):
			var missing: Array = []
			for k in need.keys():
				if InventoryManager.total_count(k) < need[k]:
					missing.append("%s (%d/%d)" % [Data.item_name(k), InventoryManager.total_count(k), need[k]])
			EventBus.toast.emit("Blown fuse and corroded feed wiring. Need: " + ", ".join(missing), "warning")
			AudioManager.play_sfx("beep_err", -6.0)
			return
		InventoryManager.consume_all(need)
		AudioManager.play_sfx("spark")
		camera.shake(0.4)
		GameState.set_flag("tower_repaired")
		GameState.add_xp("repair", 40)
		EventBus.toast.emit("Junction box repaired. Feed line to the workshop restored. Now power the TOWER circuit.", "mission")
		EventBus.power_changed.emit()
		EventBus.network_changed.emit()
		return
	if InventoryManager.total_count("yagi_antenna") > 0 and not NetworkManager.yagi_mounted():
		if InventoryManager.count("yagi_antenna") == 0:
			InventoryManager.retrieve("yagi_antenna", 1)
		InventoryManager.remove("yagi_antenna", 1)
		GameState.set_flag("yagi_mounted")
		NetworkManager.set_tower_config("antenna", "yagi")
		NetworkManager.set_tower_config("height", 25.0)
		AudioManager.play_sfx("relay_click")
		GameState.add_xp("rf", 30)
		EventBus.toast.emit("You climb the tower and bolt the Yagi on. Aim it from the network console.", "mission")
		return
	var status := "ONLINE" if NetworkManager.tower_online() else "repaired, no power (TOWER circuit off)"
	EventBus.toast.emit("Tower %s · %s, %d m, %.1f W." % [status, NetworkManager.ANTENNAS[NetworkManager.tower_config["antenna"]]["name"], int(NetworkManager.tower_config["height"]), float(NetworkManager.tower_config["power_w"])], "info")

func _rest() -> void:
	player.controls_enabled = false
	await ui.fade_to(1.0, 0.6).finished
	ResourceManager.pass_time(180.0)
	GameState.energy = 100.0
	GameState.health = 100.0 if NpcManager.has_perk("field_medic") else minf(GameState.health + 25.0, 100.0)
	GameState.food = maxf(GameState.food - 6.0, 0.0)
	GameState.water = maxf(GameState.water - 9.0, 0.0)
	EventBus.stats_changed.emit()
	await get_tree().create_timer(0.4).timeout
	await ui.fade_to(0.0, 0.6).finished
	player.controls_enabled = true
	EventBus.toast.emit("You rest for three hours. %s." % GameState.clock_string(), "info")
	SaveManager.save_game()

func _return_to_workshop() -> void:
	if Travel.in_district():
		travel_to(Travel.HOME)
		return
	if in_labs():
		exit_labs()
		return
	player.controls_enabled = false
	await ui.fade_to(1.0, 0.4).finished
	player.position = WORKSHOP_SPAWN
	player.velocity = Vector3.ZERO
	camera.snap()
	await ui.fade_to(0.0, 0.4).finished
	player.controls_enabled = true

func in_labs() -> bool:
	return bool(GameState.world.get("in_labs", false))

## Climb down the hatch into the lab annex.
func enter_labs() -> void:
	if _travelling:
		return
	_travelling = true
	player.controls_enabled = false
	await ui.fade_to(1.0, 0.35).finished
	GameState.world["in_labs"] = true
	player.position = LabsWorld.ORIGIN + LabsWorld.SPAWN
	_apply_area()
	await ui.fade_to(0.0, 0.35).finished
	player.controls_enabled = true
	_travelling = false
	if not GameState.has_flag("labs_visited"):
		GameState.set_flag("labs_visited")
		EventBus.toast.emit("The lab annex: four rooms waiting to be set up. Each room's bench opens its projects; the board by the ladder has paid work.", "mission")

func exit_labs() -> void:
	if _travelling:
		return
	_travelling = true
	player.controls_enabled = false
	await ui.fade_to(1.0, 0.35).finished
	GameState.world["in_labs"] = false
	player.position = World.LAB_HATCH + Vector3(0, 0.05, -1.2)
	_apply_area()
	_auto_store()
	await ui.fade_to(0.0, 0.35).finished
	player.controls_enabled = true
	_travelling = false

## Automated storage files loose materials away whenever you come home.
func _auto_store() -> void:
	if not WorkshopManager.has_equipment("auto_storage"):
		return
	var n := InventoryManager.store_all_materials()
	if n > 0:
		EventBus.toast.emit("Automated storage filed away %d materials." % n, "item")

func _pass_out() -> void:
	_passing_out = true
	player.controls_enabled = false
	await ui.fade_to(1.0, 1.2).finished
	if Travel.in_district() or in_labs():
		GameState.world["area"] = Travel.HOME
		GameState.world["in_labs"] = false
		_apply_area()
	player.position = COT_SPAWN
	camera.snap()
	GameState.health = 35.0
	GameState.food = maxf(GameState.food, 25.0)
	GameState.water = maxf(GameState.water, 25.0)
	ResourceManager.pass_time(240.0)
	await ui.fade_to(0.0, 1.0).finished
	player.controls_enabled = true
	_passing_out = false
	EventBus.toast.emit("You collapsed and woke on your cot hours later. Eat and drink something.", "warning")

func _on_dialogue_finished(id: String) -> void:
	_update_audio(true)
	var pending := NpcManager.take_pending_panel()
	if not pending.is_empty():
		ui.open_panel.call_deferred(String(pending["panel"]), {"npc": String(pending.get("arg", ""))})
	if id == "harbor_contact":
		AudioManager.play_music("music_story")
		var card := ui.show_chapter_card("THE SILENCE IS BROKEN", "CHAPTER 1 COMPLETE",
			"You connected two points on a dark map.\nHarbor is listening. The carrier keeps counting.\n\n%s\n\nChapter 2: FIRST CONNECTION starts when you want it to: The 104.3 transmission, in the Workshop menu. Until then the city is yours." % _chapter_stats())
		card.done.connect(func():
			_update_audio(true)
			EventBus.chapter_completed.emit(1)
			SaveManager.save_game())
	elif id == "c2_decision" and Story.part1_complete() and not GameState.has_flag("c2_card_shown"):
		GameState.set_flag("c2_card_shown")
		AudioManager.play_music("music_story")
		var card2 := ui.show_chapter_card("FIRST CONNECTION", "PART ONE COMPLETE", _chapter2_text())
		card2.done.connect(func():
			_update_audio(true)
			SaveManager.save_game())
	elif id == "c2_rivermouth" and Story.complete() and not GameState.has_flag("c2_final_card_shown"):
		GameState.set_flag("c2_final_card_shown")
		AudioManager.play_music("music_story")
		var card3 := ui.show_chapter_card("FIRST CONNECTION", "CHAPTER 2 COMPLETE", _chapter2_final_text())
		card3.done.connect(func():
			_update_audio(true)
			EventBus.chapter_completed.emit(2)
			Saga.begin(3)
			SaveManager.save_game())
	elif Saga.closes_with(id) > 0 and not GameState.has_flag("c%d_card_shown" % Saga.closes_with(id)):
		_saga_card(Saga.closes_with(id))

func _chapter2_text() -> String:
	var what := ""
	if Story.relinked():
		what = "You answered the sync. Every feeder in the city came back at once.\n%s" % ("The restored substation held." if GameState.has_flag("restored_substation") else "The surge ran through the network. Some nodes need repairs.")
	else:
		what = "You sent HOLD. The districts stay islanded, the bursts went quiet,\nand the hospital keeps its fridges on its own generator."
	return "%s\n\nNode four of nine. Eight more are out there, beyond the city.\nPart two begins: the 104.3 transmission (Workshop menu) shows what's next.\n\n%s" % [what, _chapter_stats()]

func _chapter2_final_text() -> String:
	var what := "You answered the sync, kept the network standing through the brownouts\nand gave St. Agnes a battery to ride them out." if Story.relinked() else "You held the city apart, gave the civil defence desk its own power\nand made peace with Harbor."
	return "%s\n\nAt dawn the carrier went east, and Rivermouth answered: node five of nine.\nIt sends a parcel of parts every morning. Seven nodes are still out there, and the carrier is still counting.\n\n%s" % [what, _chapter_stats()]

## One line of end-of-chapter stats for the completion card.
func _chapter_stats() -> String:
	var pt := int(GameState.play_time)
	var built := 0
	for k in WorkshopManager.devices_built.keys():
		built += int(WorkshopManager.devices_built[k])
	var a := NetworkManager.analyze_link("harbor")
	return "Played %dh %02dm  ·  survived to %s  ·  %d devices built  ·  %d technologies  ·  %d journal entries  ·  link SNR %.1f dB" % [
		pt / 3600, (pt / 60) % 60, GameState.clock_string(), built, ResearchManager.researched.size(),
		GameState.journal.size(), float(a.get("snr", 0.0))]

func _on_pause_action(a: String) -> void:
	if a == "main_menu":
		SaveManager.save_game("auto")
		exit_to_menu.emit()
	elif a.begins_with("load:"):
		reload_requested.emit(a.substr(5))
