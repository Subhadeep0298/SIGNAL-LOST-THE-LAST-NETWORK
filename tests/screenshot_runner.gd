## Renders screenshots of key moments for visual QA.
extends Node

var out_dir := "user://shots"
var _settings_backup := PackedByteArray()
var A := {}

func shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	img.save_png("%s/%s.png" % [out_dir, name])
	print("shot %s  draw_calls=%d objects=%d fps=%d" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), Engine.get_frames_per_second()])

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func run() -> void:
	# SL_QUALITY=0/1/2 renders the set at Low/Medium/High into shots_q<n>.
	var q := OS.get_environment("SL_QUALITY")
	if q != "":
		Settings.graphics_quality = int(q)
		out_dir = "user://shots_q" + q
	# SL_SAFE_INSET="left,top,right,bottom" simulates a notch; SL_UI_SCALE sets
	# the interface size. Both are for checking mobile layouts on desktop.
	_settings_backup = FileAccess.get_file_as_bytes(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else PackedByteArray()
	Settings.auto_quality = false   # software rendering is slow; keep the tier fixed
	var ins := OS.get_environment("SL_SAFE_INSET")
	if ins != "":
		var p := ins.split(",")
		SafeArea.override = Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
		out_dir += "_inset"
	var us := OS.get_environment("SL_UI_SCALE")
	if us != "":
		Settings.ui_scale = float(us)
		Settings.apply_ui_scale()
		out_dir += "_ui" + us
	for n in ["GameState", "InventoryManager", "ResourceManager", "ResearchManager", "WorkshopManager", "NetworkManager", "QuestManager", "DialogueManager", "SaveManager", "Data"]:
		A[n] = get_tree().root.get_node(n)
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await wait(1.5)
	await shot("01_main_menu")
	main.start_new("3", "Kai")
	await wait(1.5)
	await shot("02_chapter_card")
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await wait(1.2)
	await shot("03_intro_dialogue")
	A["DialogueManager"].skip_all()
	await wait(0.5)
	await shot("04_workshop_dark")
	A["ResourceManager"].set_solar(true)
	A["ResourceManager"].set_breaker(true)
	A["DialogueManager"].skip_all()
	A["ResourceManager"].set_weather("rain")
	await wait(1.0)
	await shot("05_workshop_powered")
	game.ui.open_panel("power")
	await wait(0.5)
	await shot("06_power_panel")
	game.ui.close_panels()
	A["GameState"].set_flag("radio_inspected")
	A["ResearchManager"].research("basic_circuits")
	game.player.position = Vector3(-5.6, 0.05, -1.2)
	game.camera.snap()
	game.ui.open_panel("bench")
	await wait(0.4)
	var bench = game.ui.current_panel
	var board = bench.board
	for i in 6:
		var st = board.current_step()
		if st["type"] == "place":
			board.try_place(st["slot"], A["Data"].blueprint("led_tester").get_slot(st["slot"])["accepts"])
		else:
			board.add_wire(st["a"], st["b"])
	bench._refresh_step()
	await wait(0.4)
	await shot("07_bench_guided")
	for i in 4:
		var st = board.current_step()
		if st.is_empty(): break
		if st["type"] == "place":
			board.try_place(st["slot"], A["Data"].blueprint("led_tester").get_slot(st["slot"])["accepts"])
		else:
			board.add_wire(st["a"], st["b"])
	bench._run_test()
	await wait(1.6)
	await shot("08_bench_test_passed")
	game.ui.close_panels()
	A["DialogueManager"].skip_all()
	# Unlock & build the receiver via the managers for later screenshots
	for k in ["telescopic_antenna", "capacitor_variable", "diode_germanium", "transistor_npn", "speaker"]:
		A["InventoryManager"].add_to_storage(k, 1)
	A["GameState"].set_flag("built_led_tester")
	A["InventoryManager"].add_to_storage("copper_wire", 4)
	A["ResearchManager"].research("radio_receivers")
	game.ui.open_panel("bench")
	await wait(0.3)
	bench = game.ui.current_panel
	bench._select("fm_receiver")
	Settings.assembly_mode_advanced = true
	bench._toggle_mode()
	bench._toggle_mode()
	board = bench.board
	var bp = A["Data"].blueprint("fm_receiver")
	for s in bp.slots:
		board.try_place(s["id"], s["accepts"])
	var n := 0
	for net in bp.nets:
		for i in range(1, net["pins"].size()):
			if n < 9:
				board.add_wire(net["pins"][i - 1], net["pins"][i])
			n += 1
	board.meter_mode = true
	board._tap(board.to_screen(board.pin_pos("B1.+")))
	board._tap(board.to_screen(board.pin_pos("Q1.b")))
	bench._refresh_actions()
	bench._run_test()
	await wait(1.4)
	await shot("09_bench_advanced_fault")
	# 0.3 DC solver: finish the wiring and read Q1's collector current.
	for net in bp.nets:
		for i in range(1, net["pins"].size()):
			board.add_wire(net["pins"][i - 1], net["pins"][i])
	board.meter_mode = true
	board.meter_amps = true
	bench._refresh_actions()
	board._tap(board.to_screen(board.pin_pos("Q1.c")))
	await wait(0.4)
	await shot("25_bench_ammeter")
	board.meter_amps = false
	game.ui.close_panels()
	A["WorkshopManager"].complete_build(bp, CircuitBuilder.parts_used(bp))
	A["WorkshopManager"].install("receiver", "fm_receiver")
	A["DialogueManager"].skip_all()
	game.ui.open_panel("radio")
	await wait(0.3)
	var radio = game.ui.current_panel
	radio._tune(104.3)
	await wait(2.0)
	await shot("10_radio_carrier")
	radio._tune(98.6)
	await wait(1.5)
	await shot("11_radio_harbor_garbled")
	radio._cycle_bandwidth()   # 25 kHz -> 200 kHz
	await wait(1.5)
	await shot("26_radio_wide_bandwidth")
	radio._cycle_bandwidth()
	radio._cycle_bandwidth()   # back to 25 kHz
	game.ui.close_panels()
	A["DialogueManager"].skip_all()
	# Outside
	game.player.position = Vector3(-6, 0.05, -20)
	game.camera.snap()
	await wait(1.0)
	await shot("12_street_van")
	game.player.position = Vector3(10, 0.05, -24)
	game.player.model.rotation.y = PI * 0.3
	game.camera.snap()
	A["ResourceManager"].set_weather("storm")
	await wait(1.2)
	await shot("13_tower_storm")
	game.player.position = Vector3(-8, 0.05, -36)
	game.camera.snap()
	await wait(1.0)
	await shot("14_store_neon")
	game.ui.open_panel("container", {"id": "store_shelf"})
	await wait(0.4)
	await shot("15_loot")
	game.ui.close_panels()
	A["GameState"].set_flag("tower_repaired")
	A["GameState"].set_flag("yagi_mounted")
	A["GameState"].set_flag("heard_harbor")
	A["ResourceManager"].set_weather("clear")
	A["ResourceManager"].set_circuit("tower", true)
	A["NetworkManager"].set_tower_config("antenna", "yagi")
	A["NetworkManager"].set_tower_config("height", 25.0)
	A["NetworkManager"].set_tower_config("bearing_deg", 50.0)
	A["NetworkManager"].set_tower_config("power_w", 6.0)
	A["DialogueManager"].skip_all()
	game.player.position = Vector3(5.5, 0.05, -3.3)
	game.camera.snap()
	game.ui.open_panel("network", {"console": true})
	await wait(1.0)
	await shot("16_network_map")
	game.ui.close_panels()
	game.ui.open_panel("research")
	await wait(0.4)
	await shot("17_research_tree")
	game.ui.close_panels()
	game.ui.open_panel("inventory")
	await wait(0.4)
	await shot("18_inventory")
	game.ui.close_panels()
	A["NetworkManager"].establish_link("harbor")
	A["DialogueManager"].start("harbor_contact")
	await wait(0.2)
	A["DialogueManager"].advance()
	await wait(1.5)
	await shot("19_harbor_dialogue_choice")
	A["DialogueManager"].skip_all()
	await wait(2.0)
	await shot("20_chapter_complete")
	game.player.position = Vector3(12.5, 0.05, -21.0)
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	game.camera.snap()
	await wait(1.4)
	await shot("21_tower_with_yagi")
	# 0.3 orbit camera: rotated, zoomed and wall-collision views.
	game.player.position = Vector3(-6, 0.05, -20)
	game.camera.yaw_goal = deg_to_rad(-120.0)
	game.camera.pitch_goal = deg_to_rad(28.0)
	game.camera.zoom_goal = 0.7
	game.camera.snap()
	await wait(1.0)
	await shot("22_camera_orbit_street")
	game.player.position = Vector3(-4.5, 0.05, -4.6)
	game.camera.yaw_goal = PI
	game.camera.pitch_goal = deg_to_rad(40.0)
	game.camera.zoom_goal = 1.0
	game.camera.snap()
	await wait(1.0)
	await shot("23_camera_collision_workshop")
	# 0.3 asset pipeline: GLB bench equipment and the baked engineer.
	game.player.position = Vector3(-5.6, 0.05, 1.1)
	game.camera.yaw_goal = deg_to_rad(65.0)
	game.camera.pitch_goal = deg_to_rad(30.0)
	game.camera.zoom_goal = 0.55
	game.camera.snap()
	var npc := AssetLibrary.instantiate("engineer")
	if npc:
		game.world.add_child(npc)
		npc.position = Vector3(-5.9, 0.05, -3.2)
		npc.rotation.y = PI / 2
		(npc.get_node("AnimationPlayer") as AnimationPlayer).play("walk")
	await wait(1.0)
	await shot("24_bench_assets")
	if npc:
		npc.queue_free()
	game.camera.reset_view()
	A["SaveManager"].delete_slot("3")
	A["SaveManager"].delete_slot("auto")
	# Env overrides are for this run only: put the settings file back.
	if _settings_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	else:
		var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		f.store_buffer(_settings_backup)
		f.close()
	get_tree().quit()
