## In-game controller: owns the world, player, camera and UI, and turns
## interactions into gameplay.
class_name Game
extends Node3D

signal exit_to_menu
signal reload_requested(slot: String)

const WORKSHOP_SPAWN := Vector3(0.0, 0.05, -2.5)
const COT_SPAWN := Vector3(5.0, 0.05, 3.2)

var world: World
var player: Player
var camera: Camera3D
var ui: GameUI
var post_fx: PostFX
var new_game := false
var _was_outside := false
var _passing_out := false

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
	_setup_prompts()
	EventBus.objective_changed.connect(world.refresh_markers)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.mission_completed.connect(func(_m): world.refresh_markers())
	EventBus.power_outage.connect(func(): camera.shake(0.6))
	EventBus.weather_changed.connect(func(_s): _update_audio())
	EventBus.power_changed.connect(func(): _update_audio())
	GameState.in_game = true
	ResourceManager.active = true
	world.refresh_markers()
	_was_outside = player.is_outside()
	_update_audio(true)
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
	var wind_v: float = 0.25 + wx["rain"] * 0.5
	var outside := player.is_outside()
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
				return ("Search " if not LootTables.contents(cid).is_empty() else "Empty: ") + base.to_lower()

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
		_:
			if t.id.begins_with("npc_"):
				NpcManager.talk(t.id.substr(4))
			elif LootTables.CONTAINERS.has(t.id):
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
	var def: Dictionary = LootTables.CONTAINERS[id]
	if def.has("note"):
		_read_note(def["note"])
	if not GameState.has_flag("searched_" + id):
		GameState.set_flag("searched_" + id)
		GameState.add_xp("exploration", 8)
	ui.open_panel("container", {"id": id})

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
	GameState.add_xp("engineering", 15)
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
		GameState.add_xp("engineering", 40)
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
		GameState.add_xp("engineering", 30)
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
	player.controls_enabled = false
	await ui.fade_to(1.0, 0.4).finished
	player.position = WORKSHOP_SPAWN
	player.velocity = Vector3.ZERO
	camera.snap()
	await ui.fade_to(0.0, 0.4).finished
	player.controls_enabled = true

func _pass_out() -> void:
	_passing_out = true
	player.controls_enabled = false
	await ui.fade_to(1.0, 1.2).finished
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
			"You connected two points on a dark map.\nHarbor is listening. The carrier keeps counting.\n\n%s\n\nChapter 2: FIRST CONNECTION is the next milestone. Until then the city is yours: research, tune your network, and explore." % _chapter_stats())
		card.done.connect(func():
			_update_audio(true)
			EventBus.chapter_completed.emit(1)
			SaveManager.save_game())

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
