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
var new_game := false
var _was_outside := false
var _passing_out := false
var adaptive := AdaptiveQuality.new()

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
	GameState.in_game = false
	ResourceManager.active = false
	AudioManager.stop_all_ambient()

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
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			# App going to the background (or closing): save progress and
			# drop held touches, whose release events will never arrive.
			release_touches()
			if GameState.in_game:
				SaveManager.save_game("auto")
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			release_touches()
		NOTIFICATION_APPLICATION_RESUMED:
			# Come back to the pause menu, not straight into the action.
			if GameState.in_game and is_instance_valid(ui) and not ui.is_blocking() and not DialogueManager.is_active():
				ui.open_panel("pause")
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android back: close the open panel, else open the pause menu.
			# Dialogue keeps its own flow (tap to continue).
			if DialogueManager.is_active():
				return
			if ui.is_blocking():
				ui.close_panels()
			else:
				ui.open_panel("pause")

## Clears every held touch: joystick, run hold, camera gestures.
func release_touches() -> void:
	if not is_instance_valid(ui) or not is_instance_valid(player):
		return
	if ui.hud and ui.hud.joystick:
		ui.hud.joystick.release()
	player.joystick_vector = Vector2.ZERO
	if camera:
		camera.gestures.clear()

func _process(delta: float) -> void:
	_check_frame_rate(delta)
	var outside := player.is_outside()
	if outside != _was_outside:
		_was_outside = outside
		_update_audio()
	if GameState.health <= 0.0 and not _passing_out:
		_pass_out()

func _update_audio(force := false) -> void:
	if DialogueManager.is_active() and not force:
		return
	if player.is_outside():
		AudioManager.play_music("music_explore")
		AudioManager.set_ambient({"workshop_hum": 0.0, "street_drone": 0.45})
	else:
		AudioManager.play_music("music_workshop")
		AudioManager.set_ambient({"workshop_hum": 0.35 if ResourceManager.is_powered() else 0.08, "street_drone": 0.1})

# ------------------------------------------------------------ interactions

func _setup_prompts() -> void:
	var it: Dictionary = world.interactables
	# Data-driven prompts (data/interactions/interactions.json).
	for id in it.keys():
		if InteractionRegistry.has_prompts(id):
			var iid: String = id
			var base: String = it[id].prompt
			it[id].prompt_provider = func() -> String: return InteractionRegistry.prompt(iid, base)
	# Prompts that depend on more than flags stay in code.
	it["tower"].prompt_provider = func() -> String:
		if not NetworkManager.tower_repaired():
			return "Repair junction box"
		if InventoryManager.total_count("yagi_antenna") > 0 and not NetworkManager.yagi_mounted():
			return "Mount Yagi antenna"
		return "Tower status"
	for id in LootTables.CONTAINERS.keys():
		if it.has(id):
			var cid: String = id
			var base: String = it[id].prompt
			it[id].prompt_provider = func() -> String:
				return ("Search " if not LootTables.contents(cid).is_empty() else "Empty: ") + base.to_lower()

## Multi-step interactions named by "handler" in the interaction data.
func handlers() -> Dictionary:
	return {"rest": _rest, "car": _car, "tower": _tower}

func _interact() -> void:
	if DialogueManager.is_active() or ui.is_blocking():
		return
	var t := player.current_target
	if t == null:
		return
	AudioManager.play_sfx("ui_click", -10.0)
	run_interaction(t.id)

## Runs the interaction defined for `id` (see InteractionRegistry).
func run_interaction(id: String) -> void:
	var d := InteractionRegistry.definition(id)
	var fu: Dictionary = d.get("first_use", {})
	if not fu.is_empty() and not GameState.has_flag(fu.get("until_flag", "")):
		if fu.has("sfx"):
			AudioManager.play_sfx(fu["sfx"], -6.0)
		if fu.has("dialogue"):
			DialogueManager.start(fu["dialogue"])
		return
	if d.has("note"):
		_read_note(d["note"])
	match d.get("action", ""):
		"panel":
			ui.open_panel(d["panel"], (d.get("args", {}) as Dictionary).duplicate())
		"handler":
			var h: Callable = handlers().get(d.get("handler", ""), Callable())
			if h.is_valid():
				h.call()
		"container":
			_open_container(id)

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
	GameState.health = minf(GameState.health + 25.0, 100.0)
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
	if id == "harbor_contact":
		AudioManager.play_music("music_story")
		var card := ui.show_chapter_card("THE SILENCE IS BROKEN", "CHAPTER 1 COMPLETE",
			"You connected two points on a dark map.\nHarbor is listening. The carrier keeps counting.\n\nChapter 2: FIRST CONNECTION is the next milestone. Until then the city is yours: research, tune your network, and explore.")
		card.done.connect(func():
			_update_audio(true)
			EventBus.chapter_completed.emit(1)
			SaveManager.save_game())

func _on_pause_action(a: String) -> void:
	if a == "main_menu":
		SaveManager.save_game("auto")
		exit_to_menu.emit()
	elif a.begins_with("load:"):
		reload_requested.emit(a.substr(5))

## Adaptive quality: if frames stay slower than the FPS target, step the
## graphics tier down one level and tell the player (Settings can undo it).
func _check_frame_rate(delta: float) -> void:
	if not Settings.auto_quality or Settings.graphics_quality <= 0:
		return
	adaptive.target_fps = Settings.fps_limit
	if ui.is_blocking() or DialogueManager.is_active():
		return
	if adaptive.feed(delta * 1000.0):
		var avg := adaptive.budget_ms() * AdaptiveQuality.SLOW_FACTOR
		Settings.graphics_quality -= 1
		Settings.save_settings()
		ui.hud.show_toast("Graphics lowered to %s to keep the game smooth (frames over %.0f ms). Change it in Settings." % [["Low", "Medium", "High"][Settings.graphics_quality], avg], "warning")
