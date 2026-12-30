## Renders screenshots of key moments for visual QA.
extends Node

var out_dir := "user://shots"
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
	# Drawing is off while waiting, to save time. This needs --fixed-fps 60, and
	# has to go if the game ever gets GPU particles.
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(maxf(t - 0.09, 0.01)).timeout
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await get_tree().process_frame

func run() -> void:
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
	if OS.get_environment("SHOTS") == "labs":
		await _labs(game)
		return
	if OS.get_environment("SHOTS") == "radio":
		await _radio(game)
		return
	if OS.get_environment("SHOTS") == "net":
		await _net(game)
		return
	if OS.get_environment("SHOTS") == "env":
		await _env(game)
		return
	if OS.get_environment("SHOTS") == "auto":
		await _auto(game)
		return
	if OS.get_environment("SHOTS") == "story":
		await _story(game)
		return
	if OS.get_environment("SHOTS").begins_with("saga"):
		await _saga(game, OS.get_environment("SHOTS"))
		return
	if OS.get_environment("SHOTS") == "dlg":
		await _dlg(game)
		return
	if OS.get_environment("SHOTS") == "supply":
		await _story(game)
		await _supply(game)
		return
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
	# v0.4 survivors
	A["ResourceManager"].set_weather("clear")
	A["WorkshopManager"].devices_built["led_tester"] = 1
	game.world.refresh_npcs()
	game.player.position = Vector3(-1.0, 0.05, -11.0)
	game.player.model.rotation.y = PI * 0.75
	game.camera.snap()
	await wait(1.5)
	await shot("22_survivors_street")
	A["DialogueManager"].reset()
	A["DialogueManager"].start("ravi_intro")
	for i in 3:
		A["DialogueManager"].advance()
	await wait(1.5)
	await shot("23_survivor_dialogue")
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()
	game.ui.open_panel("trade", {"npc": "ravi"})
	await wait(0.4)
	await shot("24_trade")
	game.ui.close_panels()
	NpcManager.talk("tomas")
	A["DialogueManager"].skip_all()
	NpcManager.recruit("tomas")
	NpcManager.talk("asha")
	A["DialogueManager"].skip_all()
	NpcManager.recruit("asha")
	game.ui.open_panel("inventory", {"tab": "people"})
	await wait(0.4)
	await shot("25_people")
	game.ui.close_panels()
	game.player.position = Vector3(0.5, 0.05, -1.0)
	game.player.model.rotation.y = PI
	game.camera.snap()
	await wait(1.2)
	await shot("26_workshop_crew")
	# v0.5 districts and travel
	for f in ["bill_radio_working", "met_asha", "read_dn_university_telescope", "tower_online", "visited_underground", "chapter1_complete", "workshop_powered"]:
		A["GameState"].set_flag(f)
	A["GameState"].energy = 100.0
	game.ui.open_panel("travel")
	await wait(0.5)
	game.ui.current_panel._select("hospital")
	await wait(0.3)
	await shot("27_travel_map")
	game.ui.close_panels()
	var shot_n := 28
	for id in ["residential", "electronics_market", "industrial", "hospital", "university", "research_lab", "substation", "comm_tower", "underground", "settlement"]:
		A["GameState"].energy = 100.0
		A["GameState"].health = 100.0
		await game.travel_to(id)
		A["DialogueManager"].skip_all()
		A["DialogueManager"].reset()
		game.player.global_position = DistrictWorld.ORIGIN + Vector3(0, 0.05, 4.0)
		game.player.model.rotation.y = 0.0
		game.camera.snap()
		await wait(1.2)
		await shot("%d_district_%s" % [shot_n, id])
		shot_n += 1
	await game.travel_to("home")
	await wait(0.5)
	await shot("38_back_home")
	await _labs(game)
	get_tree().quit()

## v0.6: lab annex, circuit projects and the contract board.
func _labs(game) -> void:
	var gs = A["GameState"]
	var wm = A["WorkshopManager"]
	var inv = A["InventoryManager"]
	gs.set_flag("workshop_powered")
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()
	A["ResearchManager"].researched.append("radio_receivers")
	A["ResourceManager"].set_breaker(true)
	A["ResourceManager"].battery_wh = A["ResourceManager"].battery_capacity()
	A["ResourceManager"].set_circuit("labs", true)
	game.ui.close_panels()
	game.player.position = World.LAB_HATCH + Vector3(0, 0.05, -1.4)
	game.player.model.rotation.y = 0.0
	game.camera.snap()
	await wait(1.0)
	await shot("39_lab_hatch")
	for r in ["electronics", "rf", "battery"]:
		for k in Labs.room(r)["cost"].keys():
			inv.add(k, int(Labs.room(r)["cost"][k]), false)
		wm.build_lab(r)
	for e in ["oscilloscope", "function_generator", "prog_psu", "spectrum_analyzer", "rf_generator", "network_analyzer", "battery_tester", "charging_station", "solar_array"]:
		for k in Labs.equipment(e)["cost"].keys():
			inv.add(k, int(Labs.equipment(e)["cost"][k]), false)
		wm.install_equipment(e)
	await game.enter_labs()
	game.player.position = LabsWorld.ORIGIN + Vector3(0, 0.05, 1.0)
	game.player.model.rotation.y = 0.0
	game.camera.snap()
	await wait(1.2)
	for t in game.ui.hud.toast_box.get_children():
		t.queue_free()
	await wait(0.2)
	await shot("40_lab_annex")
	game.player.position = LabsWorld.ORIGIN + Vector3(-4.0, 0.05, -3.0)
	game.player.model.rotation.y = PI / 2
	game.camera.snap()
	await wait(1.0)
	await shot("41_electronics_lab")
	game.ui.open_panel("labs", {"tab": "rooms"})
	await wait(0.5)
	await shot("42_lab_rooms_panel")
	game.ui.close_panels()
	game.ui.open_panel("labs", {"tab": "projects", "project": "reg_supply"})
	await wait(0.5)
	var lp = game.ui.current_panel
	lp.picks = {"R1": 3}
	lp._on_picks_changed()
	lp._on_probe("out")
	lp._on_probe("bat")
	await wait(0.3)
	await shot("43_project_schematic")
	inv.add("resistor_220", 2, false)
	inv.add("zener_diode", 1, false)
	lp._run_test(wm.project("reg_supply"))
	await wait(0.5)
	await shot("44_project_passed")
	game.ui.close_panels()
	game.ui.open_panel("labs", {"tab": "projects", "project": "rc_timer"})
	await wait(0.5)
	lp = game.ui.current_panel
	lp.picks = {"R1": 3}
	lp._on_picks_changed()
	lp._on_probe("g")
	await wait(0.3)
	await shot("45_scope_trace")
	game.ui.close_panels()
	game.ui.open_panel("labs", {"tab": "projects", "project": "amp_repair"})
	await wait(0.5)
	lp = game.ui.current_panel
	for n in ["c", "e", "b"]:
		lp._on_probe(n)
	await wait(0.3)
	await shot("46_repair_probing")
	game.ui.close_panels()
	game.ui.open_panel("contracts")
	await wait(0.5)
	await shot("47_contract_board")
	game.ui.close_panels()
	A["SaveManager"].delete_slot("3")
	A["SaveManager"].delete_slot("auto")
	get_tree().quit()


## v0.7 field scanner, direction finder, city map bearings and a hunt site.
func _radio(game) -> void:
	var gs = A["GameState"]
	var qm = A["QuestManager"]
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()
	gs.set_flag("radio_inspected")
	gs.set_flag("heard_harbor")
	gs.set_flag("chapter1_complete")
	gs.set_flag("read_dn_university_telescope")
	A["InventoryManager"].add("df_kit", 1, false)
	game.ui.close_panels()
	for t in game.ui.hud.toast_box.get_children():
		t.queue_free()
	game.ui.open_panel("scanner", {"lab": true})
	await wait(2.0)
	await shot("48_scanner_fm")
	game.ui.close_panels()
	# The weather beacon from the comm tower: record and identify it.
	gs.world["area"] = "comm_tower"
	RfManager.set_band("uhf")
	RfManager.set_filter("narrow")
	RfManager.set_span(1)
	RfManager.set_freq(432.4)
	var rx := RfManager.scanner_rx()
	RfManager.set_bearing(roundf(RfManager.apparent_bearing("weather_beacon", "comm_tower", rx["pos"], RfSources.source("weather_beacon")["pos"])))
	RfManager.save_recording("weather_beacon", 31.0, 432.4, "comm_tower")
	RfManager.identify("weather_beacon")
	RfManager.save_recording("harbor_marine", 4.0, 156.8, "home")
	game.ui.open_panel("scanner")
	await wait(2.0)
	for t in game.ui.hud.toast_box.get_children():
		t.queue_free()
	await wait(0.2)
	await shot("49_scanner_uhf_listen")
	game.ui.close_panels()
	# Direction finding on the data bursts from the university.
	qm.start("s10_hunt_bursts", false)
	gs.world["area"] = "hospital"
	RfManager.set_freq(433.92)
	rx = RfManager.scanner_rx()
	RfManager.set_bearing(roundf(RfManager.apparent_bearing("uhf_bursts", "hospital", rx["pos"], RfSources.source("uhf_bursts")["pos"])))
	RfManager.take_bearing()
	gs.world["area"] = "university"
	rx = RfManager.scanner_rx()
	RfManager.set_bearing(roundf(RfManager.apparent_bearing("uhf_bursts", "university", rx["pos"], RfSources.source("uhf_bursts")["pos"])) + 4.0)
	game.ui.open_panel("scanner", {"tab": "df"})
	await wait(1.0)
	var sp = game.ui.current_panel
	sp._sweep()
	await wait(1.2)
	for t in game.ui.hud.toast_box.get_children():
		t.queue_free()
	await wait(0.2)
	await shot("50_scanner_direction_finder")
	game.ui.close_panels()
	# Second bearing for the voice, then the city map.
	qm.start("s08_hunt_voice", false)
	gs.world["area"] = "home"
	RfManager.set_band("fm")
	RfManager.set_freq(106.7)
	rx = RfManager.scanner_rx()
	RfManager.set_bearing(roundf(RfManager.apparent_bearing("fm_voice", "home", rx["pos"], RfSources.source("fm_voice")["pos"])))
	RfManager.take_bearing()
	game.ui.open_panel("travel")
	await wait(1.0)
	await shot("51_city_map_bearings")
	game.ui.close_panels()
	gs.world["area"] = "electronics_market"
	rx = RfManager.scanner_rx()
	RfManager.set_bearing(roundf(RfManager.apparent_bearing("fm_voice", "electronics_market", rx["pos"], RfSources.source("fm_voice")["pos"])))
	RfManager.take_bearing()
	gs.world["area"] = "home"
	gs.energy = 100.0
	await game.travel_to("residential")
	await wait(1.0)
	var site: Vector3 = RfSources.source("fm_voice")["site"]
	game.player.global_position = DistrictWorld.ORIGIN + site + Vector3(-0.6, 0.05, 2.2)
	game.player.model.rotation.y = PI
	game.camera.snap()
	await wait(1.2)
	for t in game.ui.hud.toast_box.get_children():
		t.queue_free()
	await wait(0.3)
	await shot("52_hunt_site")
	A["SaveManager"].delete_slot("3")
	A["SaveManager"].delete_slot("auto")
	get_tree().quit()

func _clear_toasts(game) -> void:
	for t in game.ui.hud.toast_box.get_children():
		t.queue_free()

func _net(game) -> void:
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var rm = A["ResourceManager"]
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()
	for f in ["radio_inspected", "workshop_powered", "bill_radio_working", "met_asha", "read_dn_university_telescope", "tower_online", "chapter1_complete", "visited_underground", "tower_repaired", "heard_harbor"]:
		gs.set_flag(f)
	rm.battery_wh = 1000.0
	rm.circuits["tower"] = true
	game.ui.close_panels()
	# Build the hub and a handful of nodes; leave the far east unbuilt.
	for id in ["hub", "market", "maple", "ridge", "university", "research", "bunker", "hospital"]:
		for it in NetGrid.build_cost(id).keys():
			inv.add(String(it), int(NetGrid.build_cost(id)[it]), false)
		var d := String(NetSites.site(id)["district"])
		gs.world["area"] = "home" if d == "home" else d
		NetGrid.build(id)
	gs.world["area"] = "home"
	NetGrid.nodes["hospital"]["fault"] = "water"
	NetGrid.nodes["hospital"]["fault_known"] = true
	NetGrid.nodes["ridge"]["battery_wh"] = 140.0
	NetGrid._status_changed()
	await wait(0.5)
	_clear_toasts(game)
	game.ui.open_panel("netops", {"node": "ridge"})
	await wait(1.5)
	_clear_toasts(game)
	await wait(0.2)
	await shot("53_network_map_ridge")
	game.ui.close_panels()
	game.ui.open_panel("netops", {"node": "hospital"})
	await wait(1.2)
	_clear_toasts(game)
	await wait(0.2)
	await shot("54_network_fault_hospital")
	game.ui.close_panels()
	gs.energy = 100.0
	inv.add("canned_food", 2, false)
	await game.travel_to("comm_tower")
	await wait(1.0)
	var site: Vector3 = NetSites.site("ridge")["site"]
	game.player.global_position = DistrictWorld.ORIGIN + site + Vector3(1.2, 0.05, 3.2)
	game.player.model.rotation.y = PI
	game.camera.snap()
	await wait(1.2)
	_clear_toasts(game)
	await wait(0.2)
	await shot("55_ridge_relay_in_world")
	gs.set_flag("net_regional")
	gs.world["area"] = "home"
	gs.energy = 100.0
	await game.travel_to("harbor")
	A["ResourceManager"].set_weather("clear")
	gs.game_minutes = floorf(gs.game_minutes / 1440.0) * 1440.0 + 1440.0 + 360.0
	NetGrid.last_minutes = gs.game_minutes
	await wait(1.0)
	game.player.global_position = DistrictWorld.ORIGIN + Vector3(-1.0, 0.05, -1.5)
	game.player.model.rotation.y = 0.0
	game.camera.snap()
	await wait(1.4)
	_clear_toasts(game)
	await wait(0.2)
	await shot("56_harbor_docks")

func _hour(h: float) -> void:
	var gs = A["GameState"]
	var day_start: float = floor((gs.game_minutes + 360.0) / 1440.0) * 1440.0 - 360.0
	gs.game_minutes = day_start + 1440.0 + h * 60.0

func _street_shot(game, name: String, h: float, weather: String) -> void:
	A["ResourceManager"].set_weather(weather)
	_hour(h)
	game.world.update_cycle(true)
	await wait(1.6)
	_clear_toasts(game)
	await wait(0.2)
	await shot(name)

func _env(game) -> void:
	var gs = A["GameState"]
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()
	for f in ["power_line_repaired", "tower_online", "tower_repaired", "net_connected_maple", "chapter1_complete"]:
		gs.set_flag(f)
	game.ui.close_panels()
	game.player.position = Vector3(-2.0, 0.05, -15.0)
	game.player.model.rotation.y = PI
	game.camera.snap()
	await _street_shot(game, "57_street_sunrise", 6.3, "clear")
	await _street_shot(game, "58_street_midday", 12.5, "clear")
	await _street_shot(game, "59_street_sunset", 19.0, "clear")
	game.player.position = Vector3(-4.0, 0.05, -13.0)
	game.camera.snap()
	await _street_shot(game, "60_street_night_before", 22.5, "clear")
	gs.set_flag("restored_streetlights")
	gs.set_flag("restored_broadcast")
	await _street_shot(game, "61_street_night_restored", 22.5, "clear")
	game.player.position = Vector3(-2.0, 0.05, -15.0)
	game.camera.snap()
	await _street_shot(game, "62_street_fog", 10.0, "fog")
	await _street_shot(game, "63_street_storm_day", 14.0, "storm")
	gs.set_flag("restored_substation")
	gs.set_flag("restored_shelter")
	A["ResourceManager"].set_weather("clear")
	for area in ["substation", "residential"]:
		gs.world["area"] = area
		game._apply_area()
		var site: Vector3 = Restoration.project("substation" if area == "substation" else "shelter")["site"]
		game.player.global_position = DistrictWorld.ORIGIN + site + Vector3(-1.5, 0.05, 4.0)
		game.player.model.rotation.y = PI
		game.camera.snap()
		await _street_shot(game, "64_substation_restored_night" if area == "substation" else "65_shelter_reopened_dusk", 21.5 if area == "substation" else 19.6, "clear")
	gs.world["area"] = "home"
	game._apply_area()
	game.ui.open_panel("restore", {})
	await wait(1.2)
	_clear_toasts(game)
	await shot("66_restoration_screen")

## 0.10: skills and the crew routines screen, partway through a game.
func _auto(game) -> void:
	var gs = A["GameState"]
	var wm = A["WorkshopManager"]
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()
	game.ui.close_panels()
	for npc in ["asha", "tomas", "sam"]:
		NpcManager.recruit(npc)
	gs.add_xp("electronics", 230)
	gs.add_xp("power", 140)
	gs.add_xp("rf", 180)
	gs.add_xp("networking", 120)
	gs.add_xp("exploration", 160)
	gs.add_xp("repair", 70)
	wm.equipment.append("charging_station")
	wm.equipment.append("sorting_bins")
	NetGrid.hub_installed = true
	A["InventoryManager"].add("battery_9v_flat", 3, false)
	A["InventoryManager"].add("circuit_board_scrap", 6, false)
	Automation.assign("charging", "tomas")
	Automation.assign("sorting", "asha")
	Automation.assign("net_watch", "sam")
	A["ResourceManager"].battery_wh = A["ResourceManager"].battery_capacity() * 0.9
	Automation.run_hour(1)
	Automation.run_hour(4)
	await wait(0.5)
	game.ui.open_panel("crew", {})
	await wait(1.2)
	_clear_toasts(game)
	await shot("67_crew_routines")
	game.ui.current_panel.tab = "skills"
	game.ui.current_panel._rebuild()
	await wait(0.6)
	_clear_toasts(game)
	await shot("68_skills")
	game.ui.close_panels()
	game.ui.open_panel("inventory", {"tab": "character"})
	await wait(0.8)
	_clear_toasts(game)
	await shot("69_inventory_skills")

func _story_panel(game, name: String, scroll := 0) -> void:
	game.ui.close_panels()
	game.ui.open_panel("transmission", {})
	await wait(0.6)
	if scroll != 0:
		var sc: ScrollContainer = game.ui.current_panel.body.get_parent()
		sc.scroll_vertical = scroll
		await wait(0.3)
	_clear_toasts(game)
	await shot(name)

func _story(game) -> void:
	var gs = A["GameState"]
	var dm = A["DialogueManager"]
	dm.skip_all()
	dm.reset()
	game.ui.close_panels()
	gs.set_flag("chapter1_complete")
	A["QuestManager"].active.clear()
	A["QuestManager"].progress.clear()
	NetworkManager.links["tower_harbor"] = {"established": true}
	NpcManager.recruit("sam")
	await _story_panel(game, "70_ch2_start")
	Story.begin()
	dm.skip_all()
	dm.reset()
	RfManager.save_recording("carrier", 12.0, 104.3, "home")
	RfManager.save_recording("carrier", 10.0, 104.3, "residential")
	await _story_panel(game, "71_ch2_bursts")
	RfManager.save_recording("carrier", 10.0, 104.3, "hospital")
	dm.skip_all()
	dm.reset()
	Story.set_wheel(0, 7)
	Story.set_wheel(1, 3)
	await _story_panel(game, "72_ch2_cipher", 220)
	Story.set_wheel(2, 1)
	Story.set_wheel(3, 2)
	dm.skip_all()
	dm.reset()
	dm.start("c2_view_mara")
	dm.skip_all()
	gs.world["area"] = "hospital"
	dm.start("c2_view_leila")
	dm.skip_all()
	dm.reset()
	gs.world["area"] = "home"
	NpcManager.take_pending_panel()
	await _story_panel(game, "73_ch2_groups_decision", 2000)
	game.ui.close_panels()
	dm.start("c2_decision")
	var guard := 0
	while dm.is_active() and not dm.current_line().has("choices") and guard < 20:
		guard += 1
		dm.advance()
	await wait(1.5)
	_clear_toasts(game)
	await shot("74_ch2_decision")
	var visA: Array = dm.visible_choices()
	for i in visA.size():
		if String(visA[i]["choice"]["text"]).begins_with("Answer"):
			dm.choose(i)
			break
	guard = 0
	while dm.is_active() and dm.visible_choices().is_empty() and guard < 20:
		guard += 1
		dm.advance()
	var visS: Array = dm.visible_choices()
	for i in visS.size():
		if String(visS[i]["choice"]["text"]).begins_with("Send SYNC"):
			dm.choose(i)
			break
	guard = 0
	while dm.is_active() and guard < 40:
		guard += 1
		dm.advance()
	await wait(2.5)
	_clear_toasts(game)
	await shot("75_ch2_complete")

func _skip_dialogue(game) -> void:
	var dm = A["DialogueManager"]
	dm.skip_all()
	dm.reset()
	NpcManager.take_pending_panel()
	game.ui.close_panels()
	for c in game.ui.find_children("*", "", true, false):
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("chapter_card.gd"):
			c.queue_free()

func _supply(game) -> void:
	var gs = A["GameState"]
	var dm = A["DialogueManager"]
	var inv = A["InventoryManager"]
	await wait(1.0)
	_skip_dialogue(game)
	# Part two: Brownout
	await _story_panel(game, "76_ch2_aftermath", 4000)
	inv.add("li_battery_pack", 1)
	gs.set_flag("c2_backup_given")
	gs.set_flag("c2_nodes_ok")
	await wait(0.3)
	_skip_dialogue(game)
	gs.set_flag("c2_burst5")
	Story.set_wheel5(1, 3)
	await _story_panel(game, "77_ch2_node_five", 4000)
	for i in 4:
		Story.set_wheel5(i, int(Story.KEY5[i]))
	await wait(0.3)
	_skip_dialogue(game)
	gs.set_flag("tower_repaired")
	gs.set_flag("yagi_mounted")
	NetworkManager.set_tower_config("antenna", "yagi")
	NetworkManager.set_tower_config("bearing_deg", 95.0)
	await _story_panel(game, "78_ch2_carrier_east", 6000)
	_skip_dialogue(game)
	while not Story.dawn():
		gs.game_minutes += 60.0
	Story.send_east()
	await wait(0.3)
	dm.skip_all()
	dm.reset()
	dm.start("c2_rivermouth")
	var guard := 0
	while dm.is_active() and guard < 60:
		guard += 1
		if dm.current_line().has("choices") and not dm.visible_choices().is_empty():
			dm.choose(0)
		else:
			dm.advance()
	await wait(2.5)
	_clear_toasts(game)
	await shot("79_ch2_final_card")
	await wait(0.5)
	_skip_dialogue(game)
	await wait(0.4)
	# A searched container with its restock timer
	var live: Dictionary = LootTables.contents("dumpster")
	for k in live.keys().duplicate():
		live.erase(k)
	LootTables.contents("dumpster")
	gs.game_minutes += 150.0
	game.ui.open_panel("container", {"id": "dumpster"})
	await wait(0.6)
	_clear_toasts(game)
	await shot("80_container_restock")
	game.ui.close_panels()
	game.ui.open_panel("settings", {})
	await wait(0.6)
	var sc := game.ui.current_panel.content.get_child(0) as ScrollContainer
	if sc != null:
		sc.scroll_vertical = 2000
		await wait(0.3)
	_clear_toasts(game)
	await shot("81_settings_supply")

## The Harbor call as the phone shows it (touch controls on), line by line,
## including the reply choices.
func _dlg(game) -> void:
	get_tree().root.get_node("Settings").show_touch_controls = true
	var dm = A["DialogueManager"]
	game.ui.open_panel("radio")
	await wait(0.6)
	game.ui.close_panels()
	dm.start("harbor_contact")
	for i in 3:
		await wait(2.5)
		await shot("dlg_harbor_%02d" % i)
		if dm.current == null:
			break
		var line: Dictionary = dm.current_line()
		if line.has("choices") and not line.get("_chosen", false):
			dm.choose(0)
		else:
			game.ui.dialogue._advance()
			game.ui.dialogue._advance()
	dm.skip_all()

## Chapters 3 to 6. SHOTS=saga_places walks the new places, SHOTS=saga_ui
## opens the new screens.
func _saga(game, part: String) -> void:
	var gs = A["GameState"]
	var qm = A["QuestManager"]
	var inv = A["InventoryManager"]
	for m in qm.active.duplicate():
		qm.active.erase(m)
	for f in ["chapter1_complete", "tower_repaired", "tower_online", "chapter2_complete", "c2_part2_done", "chapter3_complete", "c3_started", "c4_started", "c5_started", "rf_located_ghost_uhf", "visited_earth_station", "c3_lna_fitted", "c5_door_open", "c6_passage", "c4_node_two", "c4_node_six", "c4_node_eight", "read_dn_level_b_greyfield", "read_dn_university_telescope", "read_dn_substation_fault"]:
		gs.set_flag(f)
	NpcManager.set_decision("quorum", "relink")
	inv.add_to_storage("hf_transceiver", 1)
	inv.add_to_storage("df_kit", 1)
	A["DialogueManager"].skip_all()
	if part == "saga_places":
		A["ResourceManager"].set_weather("clear")
		for stop in [["earth_station", [Vector3(0, 0.05, 3), Vector3(1, 0.05, -10.5), Vector3(8, 0.05, -12)]], ["level_b", [Vector3(0, 0.05, 3), Vector3(-4, 0.05, 1), Vector3(3, 0.05, -7), Vector3(0, 0.05, -20)]], ["platform", [Vector3(0, 0.05, 4), Vector3(1, 0.05, -8), Vector3(-5, 0.05, -1)]]]:
			if stop[0] == "level_b":
				gs.set_flag("c5_power_on")
			if stop[0] == "platform":
				gs.set_flag("c6_met_halden")
			gs.energy = 100.0
			gs.world["area"] = "home"
			await game.travel_to(stop[0])
			for i in stop[1].size():
				game.player.position = DistrictWorld.ORIGIN + stop[1][i]
				game.camera.snap()
				await wait(0.7)
				await shot("saga_%s_%d" % [stop[0], i])
		gs.world["area"] = "home"
		gs.energy = 100.0
		gs.set_flag("read_dn_university_telescope")
		await game.travel_to("research_lab")
		game.player.position = DistrictWorld.ORIGIN + Vector3(-3.5, 0.05, -18)
		game.camera.snap()
		await wait(0.6)
		await shot("saga_lift")
		return
	game.ui.open_panel("workshop_menu")
	await wait(0.4)
	await shot("saga_menu")
	game.ui.open_panel("lantern")
	await wait(0.4)
	await shot("saga_begin4")
	qm.completed.append("c4_01_table")
	qm.active.append("c4_02_shares")
	game.ui.open_panel("lantern")
	await wait(0.4)
	game.ui.current_panel.body.get_parent().scroll_vertical = 330
	await wait(0.2)
	await shot("saga_council")
	qm.active.erase("c4_02_shares")
	game.ui.open_panel("hf")
	game.ui.current_panel.beam = 200.0
	game.ui.current_panel.dial.set_bearing(200.0)
	game.ui.current_panel._refresh()
	await wait(0.4)
	await shot("saga_hf")
	qm.active.append("c3_04_pass")
	game.ui.open_panel("dish")
	await wait(0.4)
	var dp = game.ui.current_panel
	dp.set_process(false)
	dp.start_pass()
	while dp.t < 34.0:
		dp.plot.target = SatPass.sky(dp.plot.pass_n, dp.t + 0.4)
		if Saga.pass_progress() > 0.6:
			dp.plot.target = dp.plot.target
		dp.step(0.05)
		if not is_instance_valid(dp) or not dp.running:
			break
		if dp.t > 24.0 and dp.t < 24.06:
			await wait(0.3)
			await shot("saga_dish")
			break
	qm.active.erase("c3_04_pass")
	A["DialogueManager"].reset()
	game.ui.open_panel("bus")
	game.ui.current_panel.flip("air")
	game.ui.current_panel.flip("cool")
	await wait(0.4)
	await shot("saga_bus")
	game.ui.open_panel("evidence")
	await wait(0.4)
	await shot("saga_evidence")
	A["ResearchManager"].researched.append_array(["signal_amplification", "digital_comm", "advanced_stations"])
	for b in ["lna_preamp", "hf_transceiver", "lantern_uplink"]:
		game.ui.open_panel("bench")
		await wait(0.2)
		var bench = game.ui.current_panel
		bench._select(b)
		var guard := 0
		while not bench.board.current_step().is_empty() and guard < 60:
			guard += 1
			var st = bench.board.current_step()
			if st["type"] == "place":
				bench.board.try_place(st["slot"], A["Data"].blueprint(b).get_slot(st["slot"])["accepts"])
			else:
				bench.board.add_wire(st["a"], st["b"])
		await wait(0.4)
		await shot("saga_board_" + b)
	game.ui.close_panels()
	for f in ["c6_uplink_fitted", "c6_rollcall", "c6_key", "c6_node_one", "chapter4_complete", "chapter5_complete"]:
		gs.set_flag(f)
	gs.world["area"] = "platform"
	qm.active.append("c6_04_last")
	game.ui.open_panel("lantern")
	await wait(0.3)
	game.ui.current_panel.body.get_parent().scroll_vertical = 330
	await wait(0.2)
	await shot("saga_choice")
	game.ui.close_panels()
	gs.world["area"] = "home"
	gs.set_flag("ending_nine")
	var ep = game.ui.show_epilogue()
	await wait(1.0)
	await shot("saga_epilogue")
	ep.page = ep.pages.size() - 2
	ep._finish()
	await wait(0.3)
	await shot("saga_epilogue_last")
