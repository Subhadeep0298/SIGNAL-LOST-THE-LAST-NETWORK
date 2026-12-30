## Automated test suite + full Chapter 1 playthrough (loaded by run_tests.gd
## once autoloads exist).
extends Node

signal finished(code: int)

var passed := 0
var failed := 0
var A: Dictionary = {}

func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  PASS  ", label)
	else:
		failed += 1
		print("  FAIL  ", label)

func create_timer(t: float) -> SceneTreeTimer:
	return get_tree().create_timer(t)

func run() -> void:
	await get_tree().process_frame
	for n in ["Data", "GameState", "InventoryManager", "ResourceManager", "ResearchManager", "WorkshopManager", "SignalSimulator", "NetworkManager", "QuestManager", "DialogueManager", "SaveManager", "Settings", "EventBus"]:
		A[n] = get_tree().root.get_node(n)
	# ONLY=<suite> runs one suite (quick iteration, or all of them in parallel:
	# see tests/run_all.sh). The older suites have their own branches below.
	var core := {"data": test_data, "circuits": test_circuits, "signal": test_signal, "save": test_save,
		"playthrough": test_playthrough, "polish": test_polish, "survivors": test_survivors,
		"districts": test_districts, "labs": test_labs, "saga": test_saga, "look": test_look}
	var only := OS.get_environment("ONLY")
	if core.has(only):
		print("== ", only)
		await (core[only] as Callable).call()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "net":
		print("== Communication network (v0.8)")
		await test_net()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "dlg":
		await test_dialogue_walk()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "supply":
		print("== Supply respawn and Chapter 2 part two (v0.12)")
		await test_supply()
		await test_story2()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "story":
		print("== Chapter 2: the encrypted transmission (v0.11)")
		await test_story()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "auto":
		print("== Skills and workshop automation (v0.10)")
		await test_auto()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "env":
		print("== Day and night, weather and world restoration (v0.9)")
		await test_env()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	if OS.get_environment("ONLY") == "rf":
		print("== Advanced radio investigation (v0.7)")
		await test_rf()
		print("\nRESULT: %d passed, %d failed" % [passed, failed])
		finished.emit(1 if failed > 0 else 0)
		return
	print("== Data")
	test_data()
	print("== Circuit builder")
	test_circuits()
	print("== Signal simulator")
	test_signal()
	print("== Save system")
	test_save()
	print("== Full Chapter 1 playthrough")
	await test_playthrough()
	print("== Fixes and polish (v0.2)")
	await test_polish()
	print("== Survivors, dialogue and recruitment (v0.4)")
	await test_survivors()
	print("== Districts and travel (v0.5)")
	await test_districts()
	print("== Labs, circuit projects and contracts (v0.6)")
	await test_labs()
	print("== Advanced radio investigation (v0.7)")
	await test_rf()
	print("== Communication network (v0.8)")
	await test_net()
	print("== Day and night, weather and world restoration (v0.9)")
	await test_env()
	print("== Skills and workshop automation (v0.10)")
	await test_auto()
	print("== Chapter 2: the encrypted transmission (v0.11)")
	await test_story()
	print("== Supply respawn and Chapter 2 part two (v0.12)")
	await test_supply()
	await test_story2()
	print("== Every conversation, every branch: no empty boxes (0.12.1)")
	await test_dialogue_walk()
	print("== Chapters 3 to 6, side stories and the four endings (1.0)")
	await test_saga()
	print("== Camera, people and scenery (4.0)")
	await test_look()
	print("\nRESULT: %d passed, %d failed" % [passed, failed])
	finished.emit(1 if failed > 0 else 0)

func test_look() -> void:
	await load("res://tests/look_suite.gd").new().run(self)

func test_saga() -> void:
	await load("res://tests/saga_suite.gd").new().run(self)

func test_data() -> void:
	var d = A["Data"]
	check(d.items.size() >= 35, "items loaded (%d)" % d.items.size())
	check(d.blueprints.size() >= 3, "blueprints loaded (%d)" % d.blueprints.size())
	check(d.missions.size() >= 9, "missions loaded (%d)" % d.missions.size())
	var ch1_ok := true
	for m in ["m01_silence", "m02_dead_air", "m03_parts_run", "m04_receiver", "m05_voices", "m06_height", "m07_first_connection", "s01_supplies", "s02_recordings"]:
		if d.mission(m) == null: ch1_ok = false
	for b in ["led_tester", "fm_receiver", "yagi_antenna"]:
		if d.blueprint(b) == null: ch1_ok = false
	check(ch1_ok, "all Chapter 1 missions and blueprints still exist")
	check(d.techs.size() == 20, "20 technologies loaded")
	check(d.dialogues.size() >= 9, "dialogues loaded")
	# Every mission objective references valid data, every blueprint part exists.
	var ok := true
	for id in d.missions.keys():
		for o in d.mission(id).objectives:
			if o["type"] == "item" and d.item(o["target"]) == null: ok = false
			if o["type"] == "build" and d.blueprint(o["target"]) == null: ok = false
			if o["type"] == "research" and d.tech(o["target"]) == null: ok = false
		for n in d.mission(id).next_missions:
			if d.mission(n) == null: ok = false
	check(ok, "mission references are valid")
	ok = true
	for id in d.blueprints.keys():
		for s in d.blueprint(id).slots:
			if d.item(s["accepts"]) == null: ok = false
		for net in d.blueprint(id).nets:
			for p in net["pins"]:
				var parts = p.split(".")
				if d.blueprint(id).get_slot(parts[0]).is_empty() or not d.blueprint(id).get_slot(parts[0])["pins"].has(parts[1]): ok = false
	check(ok, "blueprint nets reference real pins")
	ok = true
	for id in d.techs.keys():
		for p in d.tech(id).prerequisites:
			if d.tech(p) == null: ok = false
		for k in d.tech(id).cost.keys():
			if d.item(k) == null: ok = false
	check(ok, "tech prerequisites and costs are valid")

func correct_assembly(bp) -> Dictionary:
	var placements := {}
	for s in bp.slots:
		placements[s["id"]] = {"item": s["accepts"], "flipped": false}
	var wires: Array = []
	for net in bp.nets:
		for i in range(1, net["pins"].size()):
			wires.append([net["pins"][i - 1], net["pins"][i]])
	return {"placements": placements, "wires": wires}

func test_circuits() -> void:
	var bp = A["Data"].blueprint("led_tester")
	var asm := correct_assembly(bp)
	var r = CircuitBuilder.evaluate(bp, asm["placements"], asm["wires"])
	check(r["ok"], "correct LED circuit passes")
	var m = CircuitBuilder.measure(bp, asm["placements"], asm["wires"], "D1.a", "B1.-")
	check(m["value"] != null and absf(m["value"] - 2.0) < 0.01, "multimeter reads 2.0 V across LED (%s)" % m["text"])
	var w2: Array = asm["wires"].duplicate()
	w2.pop_back()
	r = CircuitBuilder.evaluate(bp, asm["placements"], w2)
	check(not r["ok"] and r["faults"][0]["kind"] == "open", "missing return wire -> open-circuit diagnosis")
	check(r["symptoms"].size() > 0, "open circuit explains the symptom: %s" % (r["symptoms"][0] if r["symptoms"].size() else ""))
	m = CircuitBuilder.measure(bp, asm["placements"], w2, "D1.a", "B1.-")
	check(m["value"] == null, "multimeter shows OL on a floating node")
	var p2: Dictionary = asm["placements"].duplicate(true)
	p2["D1"]["flipped"] = true
	r = CircuitBuilder.evaluate(bp, p2, asm["wires"])
	var kinds: Array = []
	for f in r["faults"]: kinds.append(f["kind"])
	check(kinds.has("reversed"), "reversed LED detected")
	var w3: Array = asm["wires"].duplicate()
	w3.append(["B1.+", "B1.-"])
	r = CircuitBuilder.evaluate(bp, asm["placements"], w3)
	var short := false
	for f in r["faults"]:
		if f["kind"] == "short" and f["text"].begins_with("SHORT CIRCUIT"): short = true
	check(short, "battery short circuit detected")
	var p3: Dictionary = asm["placements"].duplicate(true)
	p3["R1"]["item"] = "capacitor_ceramic"
	r = CircuitBuilder.evaluate(bp, p3, asm["wires"])
	check(not r["ok"] and r["faults"][0]["kind"] == "wrong_part" and "blocks steady DC" in r["faults"][0]["hint"], "wrong part gets an understandable explanation")
	for id in ["fm_receiver", "yagi_antenna"]:
		var b2 = A["Data"].blueprint(id)
		var a2 := correct_assembly(b2)
		check(CircuitBuilder.evaluate(b2, a2["placements"], a2["wires"])["ok"], "%s correct assembly passes" % id)

func test_signal() -> void:
	var nm = A["NetworkManager"]
	var gs = A["GameState"]
	var rm = A["ResourceManager"]
	var inv = A["InventoryManager"]
	A["SaveManager"].reset_all_for_new_game("Test")
	rm.weather = "clear"
	gs.flags = {"tower_repaired": true, "yagi_mounted": true}
	rm.battery_wh = 1000.0
	rm.main_breaker = true
	rm.circuits["tower"] = true
	var harbor = A["Data"].location("harbor")
	var w = A["SignalSimulator"].link_budget(nm.location_tx(harbor), nm.workshop_rx())
	check(w["snr"] > -5.0 and w["snr"] < 6.0, "Harbor is garbled but present on the rooftop whip (SNR %.1f)" % w["snr"])
	nm.tower_config = {"antenna": "omni", "bearing_deg": 0.0, "power_w": 10.0, "height": 25.0}
	nm._cache.clear()
	var a = nm.analyze_link("harbor")
	check(not a["viable"], "omni at max height and power can't link (SNR %.1f)" % a["snr"])
	var tp: Vector2 = nm.tower_pos()
	var bearing := fposmod(rad_to_deg(atan2(harbor.map_pos.x - tp.x, -(harbor.map_pos.y - tp.y))), 360.0)
	nm.tower_config = {"antenna": "yagi", "bearing_deg": snappedf(bearing, 5.0), "power_w": 6.0, "height": 25.0}
	nm._cache.clear()
	a = nm.analyze_link("harbor")
	check(a["viable"], "aimed Yagi at 25 m, 6 W links (SNR %.1f)" % a["snr"])
	nm.tower_config["bearing_deg"] = fposmod(bearing + 90.0, 360.0)
	nm._cache.clear()
	a = nm.analyze_link("harbor")
	check(not a["viable"], "Yagi aimed 90 degrees off fails (SNR %.1f)" % a["snr"])
	nm.tower_config = {"antenna": "yagi", "bearing_deg": snappedf(bearing, 5.0), "power_w": 10.0, "height": 15.0}
	nm._cache.clear()
	a = nm.analyze_link("harbor")
	check(not a["viable"], "aimed Yagi at only 15 m fails: height matters (SNR %.1f)" % a["snr"])
	var t0 := Time.get_ticks_msec()
	A["SignalSimulator"].coverage_image(nm.tower_tx(), 56)
	var ms := Time.get_ticks_msec() - t0
	check(ms < 400, "coverage map computes fast enough (%d ms)" % ms)

func test_save() -> void:
	var sm = A["SaveManager"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	sm.reset_all_for_new_game("Saver")
	LootTables.init_world_state()
	inv.add("copper_wire", 5, false)
	gs.set_flag("test_flag")
	gs.player_position = Vector3(1.5, 0, -12.0)
	check(sm.save_game("3"), "save to slot 3")
	sm.save_game("3")  # second save creates a backup
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("3"), "load slot 3")
	check(gs.player_name == "Saver" and inv.count("copper_wire") == 5 and gs.has_flag("test_flag"), "state restored (name, inventory, flags)")
	check(gs.player_position.distance_to(Vector3(1.5, 0, -12.0)) < 0.01, "player position restored")
	# Corrupt the main file: must fall back to backup.
	var f := FileAccess.open(sm.slot_path("3"), FileAccess.WRITE)
	f.store_string("{\"game\":\"signal_lost\",\"payload\":\"{}\",\"checksum\":\"bad\"}")
	f.close()
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("3") and gs.player_name == "Saver", "corrupted save recovered from backup")
	check(sm.slot_info("3").get("recovered", false), "slot info reports recovery")
	# Old version migration
	var mig = sm._migrate(1, {"network": {"antenna": "omni", "power_w": 3.0}})
	check(mig["network"].has("tower"), "v1 save payload migrated")
	sm.delete_slot("3")
	check(sm.slot_info("3").is_empty(), "slot deleted")

func step_dialogues() -> void:
	var dm = A["DialogueManager"]
	var guard := 0
	while dm.is_active() and guard < 200:
		dm.skip_all()
		guard += 1
		await get_tree().process_frame

func interact(game, id: String) -> void:
	game.player.current_target = game.world.interactables[id]
	game._interact()
	await get_tree().process_frame
	await get_tree().process_frame

func close_ui(game) -> void:
	game.ui.close_panels()
	await get_tree().process_frame

func take_all(game, id: String) -> void:
	await interact(game, id)
	var p = game.ui.current_panel
	if p and p.has_method("_take_all"):
		p._take_all()
	await close_ui(game)

func build_at_bench(game, bp_id: String) -> bool:
	await interact(game, "electronics_bench")
	var bench = game.ui.current_panel
	if bench == null or not bench.has_method("_select"):
		return false
	bench._select(bp_id)
	var board = bench.board
	board.guided = true
	# Follow the guided steps exactly as a player would.
	var guard := 0
	while not board.current_step().is_empty() and guard < 100:
		var st = board.current_step()
		if st["type"] == "place":
			board.try_place(st["slot"], A["Data"].blueprint(bp_id).get_slot(st["slot"])["accepts"])
		else:
			board.add_wire(st["a"], st["b"])
		guard += 1
	bench._run_test()
	await create_timer(1.3).timeout
	var ok: bool = A["WorkshopManager"].built_count(bp_id) > 0
	await close_ui(game)
	return ok

func test_playthrough() -> void:
	var gs = A["GameState"]
	var qm = A["QuestManager"]
	var rm = A["ResourceManager"]
	var inv = A["InventoryManager"]
	var nm = A["NetworkManager"]
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("2", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	check(game is Game, "game scene started")
	# Chapter card -> intro dialogue
	await create_timer(0.2).timeout
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	check(gs.has_flag("intro_done"), "intro dialogue played")
	check(qm.is_active("m01_silence"), "mission 1 active")
	rm.weather = "clear"
	# M1: power
	await interact(game, "power_station")
	check(game.ui.current_panel != null, "power panel opens")
	rm.set_solar(true)
	rm.set_breaker(true)
	await close_ui(game)
	await step_dialogues()
	check(qm.is_completed("m01_silence") and qm.is_active("m02_dead_air"), "M1 complete -> M2 active")
	# M2: inspect radio, research, build LED tester
	await interact(game, "comm_lab")
	await step_dialogues()
	check(gs.has_flag("radio_inspected"), "old radio inspected")
	await interact(game, "research_station")
	check(gs.has_flag("note_workshop"), "workshop note read")
	var rp = game.ui.current_panel
	rp.selected = "basic_circuits"
	check(A["ResearchManager"].research("basic_circuits"), "research Basic Circuits")
	await close_ui(game)
	check(await build_at_bench(game, "led_tester"), "LED tester built through the guided bench UI")
	await step_dialogues()
	check(qm.is_completed("m02_dead_air") and qm.is_active("m03_parts_run"), "M2 complete -> M3 active")
	# M3: research receivers (needs 2 copper wire: storage has 2), scavenge
	check(A["ResearchManager"].research("radio_receivers"), "research Radio Receivers")
	await take_all(game, "bench_drawer")
	check(inv.total_count("toolkit") == 1, "toolkit found")
	inv.store_all_materials()
	game.player.position = Vector3(-8, 0.05, -19)
	await take_all(game, "van")
	await take_all(game, "store_shelf")
	await take_all(game, "store_counter")
	check(gs.has_flag("note_store"), "store note found")
	check(inv.slots_used() <= inv.capacity(), "backpack respects capacity (%d/%d)" % [inv.slots_used(), inv.capacity()])
	inv.store_all_materials()
	await interact(game, "car")
	var cp = game.ui.current_panel
	if cp and cp.has_method("_take_all"): cp._take_all()
	await close_ui(game)
	check(gs.has_flag("car_salvaged") and inv.total_count("transistor_npn") >= 1, "car radio salvaged with toolkit")
	await step_dialogues()
	check(qm.is_completed("m03_parts_run"), "M3 complete (all parts)")
	# M4: build receiver, install, find carrier
	game.player.position = Vector3(0, 0.05, -2)
	inv.store_all_materials()
	check(await build_at_bench(game, "fm_receiver"), "FM receiver built (13 wires, guided)")
	await interact(game, "comm_lab")
	var radio = game.ui.current_panel
	check(radio != null and radio.has_method("_build"), "radio panel opens")
	A["WorkshopManager"].install("receiver", "fm_receiver")
	radio._build()
	check(gs.has_flag("installed_receiver"), "receiver installed")
	radio._tune(104.3)
	await create_timer(3.6).timeout
	check(gs.has_flag("heard_carrier"), "mystery carrier discovered by listening")
	await close_ui(game)
	await step_dialogues()
	check(qm.is_completed("m04_receiver"), "M4 complete")
	# M5: find harbor voice
	await interact(game, "comm_lab")
	radio = game.ui.current_panel
	radio._tune(98.6)
	await create_timer(3.6).timeout
	await close_ui(game)
	check(gs.has_flag("heard_harbor"), "Harbor voice discovered (garbled)")
	await step_dialogues()
	check(qm.is_completed("m05_voices") and qm.is_active("m06_height"), "M5 complete -> M6 active")
	# M6: repair tower (fuse from van + copper)
	await take_all(game, "tower_cabinet")
	check(gs.has_flag("note_tower"), "tower log found")
	await interact(game, "tower")
	check(gs.has_flag("tower_repaired"), "tower junction box repaired")
	rm.set_circuit("tower", true)
	await get_tree().process_frame
	check(gs.has_flag("tower_online"), "tower online after enabling circuit")
	await step_dialogues()
	check(qm.is_completed("m06_height"), "M6 complete")
	# M7: antenna theory -> yagi -> mount -> link -> call
	await take_all(game, "dumpster")
	inv.store_all_materials()
	check(A["ResearchManager"].research("antenna_theory"), "research Antenna Theory")
	check(await build_at_bench(game, "yagi_antenna"), "Yagi built")
	await interact(game, "tower")
	check(gs.has_flag("yagi_mounted") and nm.tower_config["antenna"] == "yagi", "Yagi mounted on tower")
	await interact(game, "network_console")
	var net = game.ui.current_panel
	check(net != null and net.can_configure, "network console opens with configuration rights")
	var r = nm.establish_link("harbor")
	check(not r["ok"], "link refused while badly aimed: %s" % r.get("reason", ""))
	var tp: Vector2 = nm.tower_pos()
	var h: Vector2 = A["Data"].location("harbor").map_pos
	nm.set_tower_config("bearing_deg", snappedf(fposmod(rad_to_deg(atan2(h.x - tp.x, -(h.y - tp.y))), 360.0), 5.0))
	nm.set_tower_config("power_w", 8.0)
	rm.weather = "clear"
	r = nm.establish_link("harbor")
	check(r["ok"], "link established after aiming the Yagi")
	await close_ui(game)
	await interact(game, "comm_lab")
	radio = game.ui.current_panel
	check(radio.call_btn != null and radio.call_btn.visible, "Call Harbor button available")
	radio._call()
	await get_tree().process_frame
	await step_dialogues()
	check(gs.has_flag("dlg_harbor_contact") and gs.has_flag("chapter1_complete"), "Harbor contact dialogue -> chapter complete")
	check(qm.is_completed("m07_first_connection"), "M7 complete: Chapter 1 finished end to end")
	check(gs.journal.size() >= 6, "journal holds notes, recordings and clues (%d)" % gs.journal.size())
	# Panels all open without errors
	for p in ["inventory", "missions", "storage", "power", "research", "wardrobe", "settings", "pause", "workshop_menu", "save_slots"]:
		game.ui.open_panel(p, {"mode": "save"} if p == "save_slots" else {})
		await get_tree().process_frame
		check(game.ui.current_panel != null, "panel '%s' opens" % p)
	await close_ui(game)
	# Save, reload, verify
	check(A["SaveManager"].save_game("2"), "end-of-chapter save")
	main.load_slot("2")
	await get_tree().process_frame
	await get_tree().process_frame
	check(gs.has_flag("chapter1_complete") and nm.link_established("harbor") and nm.yagi_mounted(), "reloaded save keeps chapter, link and tower")
	A["SaveManager"].delete_slot("2")
	A["SaveManager"].delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame

func test_polish() -> void:
	var gs = A["GameState"]
	var qm = A["QuestManager"]
	var inv = A["InventoryManager"]
	var wm = A["WorkshopManager"]
	var d = A["Data"]
	var sm = A["SaveManager"]
	# Building checks extra materials too (the Yagi was free without mechanical parts).
	sm.reset_all_for_new_game("Tester")
	var yagi = d.blueprint("yagi_antenna")
	var parts: Dictionary = CircuitBuilder.parts_used(yagi)
	for k in parts.keys():
		inv.add_to_storage(k, int(parts[k]))
	check(not wm.complete_build(yagi, parts), "Yagi build refused without its mechanical parts")
	check(wm.built_count("yagi_antenna") == 0 and inv.storage_count(parts.keys()[0]) == int(parts[parts.keys()[0]]), "refused build consumes nothing")
	inv.add_to_storage("mechanical_parts", 2)
	check(wm.complete_build(yagi, parts) and inv.total_count("mechanical_parts") == 1, "Yagi build consumes exactly one mechanical part")
	# Missions started by a completion are evaluated straight away.
	sm.reset_all_for_new_game("Tester")
	A["ResearchManager"].researched.append("radio_receivers")
	for it in ["telescopic_antenna", "capacitor_variable", "diode_germanium"]:
		inv.add_to_storage(it, 1)
	gs.set_flag("car_salvaged")
	wm.devices_built["fm_receiver"] = 1
	A["DialogueManager"].reset()
	qm.start("m03_parts_run", false)
	await step_dialogues()
	check(qm.is_completed("m03_parts_run") and int(qm.progress.get("m04_receiver", 0)) >= 1, "next mission's finished objectives are picked up immediately")
	# Discard protection knows what the story still needs.
	sm.reset_all_for_new_game("Tester")
	check(inv.needed_for("fuse_10a") != "", "fuse is protected before the tower repair (%s)" % inv.needed_for("fuse_10a"))
	check(inv.needed_for("canned_food") == "", "food is not flagged as a story item")
	# Pause really pauses the world; settings opened from it return to it.
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	var cards := [0]
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c.done.connect(func(): cards[0] += 1)
			c._finish()
			c._finish()
	await create_timer(0.8).timeout
	check(cards[0] == 1, "chapter card finishes once on a double tap")
	await step_dialogues()
	check(not game.ui.is_blocking(), "nothing blocks after the intro")
	game.ui.open_panel("pause")
	await get_tree().process_frame
	check(get_tree().paused, "pause menu pauses the game")
	var minutes: float = gs.game_minutes
	var food: float = gs.food
	await create_timer(0.5).timeout
	check(is_equal_approx(gs.game_minutes, minutes) and is_equal_approx(gs.food, food), "clock and survival stop while paused")
	game.ui.current_panel.action.emit("settings")
	await get_tree().process_frame
	check(get_tree().paused and game.ui.current_panel.get_meta("panel_name", "") == "settings", "settings from pause keep the game paused")
	game.ui.current_panel.close_panel()
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.ui.current_panel != null and game.ui.current_panel.get_meta("panel_name", "") == "pause", "closing settings returns to the pause menu")
	game.ui.current_panel.close_panel()
	await get_tree().process_frame
	check(not get_tree().paused, "closing the pause menu resumes the game")
	await create_timer(0.3).timeout
	check(gs.game_minutes > minutes, "clock runs again after resuming")
	# Objective compass tracks the quest marker.
	await create_timer(0.7).timeout
	check(game.ui.hud.compass._target != null, "objective compass found the quest marker")
	# Low food warning appears once.
	gs.food = 20.0
	game.ui.hud._check_low_stats()
	game.ui.hud._check_low_stats()
	var warns := 0
	for t in game.ui.hud.toast_box.get_children():
		if String(t.get_meta("text", "")).begins_with("You're getting hungry"):
			warns += 1
	check(warns == 1, "hunger warning shown once")
	# Premium visuals: procedural surfaces, wet streets, post effects by quality.
	var w = game.world
	var asphalt: StandardMaterial3D = w._mats["asphalt"]
	check(w._dressed.size() >= 10 and asphalt.albedo_texture != null and asphalt.uv1_triplanar, "surfaces get procedural textures")
	var dry: float = asphalt.roughness
	w._set_wet(1.0)
	check(asphalt.roughness < dry or dry <= 0.32, "rain makes the street glossy")
	w._set_wet(0.0)
	check(is_equal_approx(asphalt.roughness, asphalt.get_meta("base_rough")), "the street dries back to matte")
	var q0 = A["Settings"].graphics_quality
	A["Settings"].graphics_quality = 0
	A["Settings"].changed.emit()
	check(not game.post_fx.visible and not asphalt.normal_enabled, "Low quality turns off post effects and surface detail")
	A["Settings"].graphics_quality = 2
	A["Settings"].changed.emit()
	check(game.post_fx.visible and asphalt.normal_enabled, "High quality turns them on")
	A["Settings"].graphics_quality = q0
	A["Settings"].changed.emit()
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- v0.4 survivors

## Talks to a survivor and plays the conversation, picking choices whose text
## contains the next entry of `picks` (else the first open choice).
func talk_through(id: String, picks: Array = []) -> String:
	var dm = A["DialogueManager"]
	dm.reset()
	var dlg: String = NpcManager.dialogue_for(id)
	NpcManager.talk(id)
	var guard := 0
	while dm.is_active() and guard < 300:
		guard += 1
		var line: Dictionary = dm.current_line()
		if line.has("choices") and not line.get("_chosen", false):
			var vis: Array = dm.visible_choices(line)
			var pick := -1
			if not picks.is_empty():
				for i in vis.size():
					if not vis[i]["locked"] and String(vis[i]["choice"]["text"]).contains(String(picks[0])):
						pick = i
						break
				if pick >= 0:
					picks.pop_front()
			if pick < 0:
				for i in vis.size():
					if not vis[i]["locked"] and (String(vis[i]["choice"].get("goto", "")) == "" or vis[i]["choice"].get("end", false)):
						pick = i
						break
			if pick < 0:
				for i in vis.size():
					if not vis[i]["locked"]:
						pick = i
						break
			if pick < 0:
				dm._finish()
			else:
				dm.choose(pick)
		else:
			dm.advance()
	return dlg

func find_choice(text: String) -> Dictionary:
	for v in A["DialogueManager"].visible_choices():
		if String(v["choice"]["text"]).contains(text):
			return v
	return {}

func test_survivors() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var qm = A["QuestManager"]
	var sm = A["SaveManager"]
	var dm = A["DialogueManager"]
	# ---- data integrity
	var ids: Array = NpcManager.survivors()
	check(ids.size() >= 5, "survivors loaded (%d)" % ids.size())
	var ok := true
	var hubs_ok := true
	var cats := {}
	for id in ids:
		var c: CharacterData = d.character(id)
		cats[c.category] = true
		if c.personality == "" or c.background == "" or c.skills.is_empty() or c.look.is_empty(): ok = false
		for t in c.talks:
			var dl: DialogueData = d.dialogue(String(t["dialogue"]))
			if dl == null:
				ok = false
				continue
			var labels := {}
			for l in dl.lines:
				if l.has("label"): labels[String(l["label"])] = true
			for l in dl.lines:
				if l.has("goto") and not labels.has(String(l["goto"])): ok = false
				for ch in l.get("choices", []):
					if ch.has("goto") and not labels.has(String(ch["goto"])): ok = false
					if String(l.get("label", "")) == "hub" and not ch.has("goto") and not ch.get("end", false): hubs_ok = false
		for k in c.likes:
			if d.item(k) == null: ok = false
		for k in c.stock.keys():
			if d.item(k) == null: ok = false
		if c.recruitable and not NpcManager.PERKS.has(c.perk): ok = false
	check(ok, "every survivor has a profile, valid dialogues, labels, items and perks")
	check(hubs_ok, "every hub choice leads somewhere (no dead ends)")
	check(cats.size() >= 5, "survivors cover several categories (%d)" % cats.size())
	for m in ["s03_ravi_ledger", "s04_bill_battery", "s05_tomas_tools"]:
		check(d.mission(m) != null and d.character(d.mission(m).giver) != null, "side mission %s has a survivor giver" % m)
	# ---- conditions
	sm.reset_all_for_new_game("Tester")
	check(not Cond.check({"no_such_key": 1}), "unknown condition keys fail closed")
	inv.add("copper_wire", 3, false)
	check(Cond.check({"items": {"copper_wire": 3}}) and not Cond.check({"items": {"copper_wire": 3, "fuse_10a": 1}}), "multi-item condition")
	check(Cond.describe({"items": {"fuse_10a": 1}}).contains("Fuse"), "locked reasons name the missing item")
	# ---- presence
	check(NpcManager.area_of("ravi") == "street" and NpcManager.area_of("bill") == "street", "Ravi and Bill are on the street from the start")
	check(NpcManager.area_of("tomas") == "" and NpcManager.area_of("asha") == "" and NpcManager.area_of("sam") == "", "other survivors arrive later")
	gs.set_flag("workshop_powered")
	check(NpcManager.area_of("tomas") == "street", "Tomas arrives once the workshop has power")
	# ---- first meeting, then the hub
	var first := talk_through("ravi", ["note on the till"])
	check(first == "ravi_intro" and NpcManager.is_met("ravi") and gs.has_flag("met_ravi"), "first talk plays the introduction")
	var noted := false
	for e in gs.journal:
		if String(e.get("id", "")) == "people_ravi": noted = true
	check(noted, "introduction adds a journal note")
	check(int(gs.trust.get("ravi", 0)) >= 6, "a warm answer raises trust (%d)" % int(gs.trust.get("ravi", 0)))
	check(NpcManager.dialogue_for("ravi") == "ravi_talk", "later talks open the conversation hub")
	# ---- branching hub: trade opens the trade screen afterwards
	NpcManager.take_pending_panel()
	talk_through("ravi", ["Let's trade"])
	var pend: Dictionary = NpcManager.take_pending_panel()
	check(pend.get("panel", "") == "trade" and pend.get("arg", "") == "ravi", "choosing to trade opens Ravi's trade screen")
	# ---- side mission through dialogue
	talk_through("ravi", ["Need any help", "Three chips"])
	check(qm.is_active("s03_ravi_ledger"), "Ravi's job starts from a dialogue choice")
	inv.add("semiconductor_salvage", 3, false)
	qm.evaluate()
	talk_through("ravi", ["chips you wanted"])
	check(qm.is_completed("s03_ravi_ledger") and inv.total_count("semiconductor_salvage") == 0, "handing in the chips completes the job")
	check(inv.total_count("rf_connector") >= 2, "the job pays its reward")
	# ---- a story decision is remembered and closes the question
	gs.set_flag("heard_carrier")
	talk_through("ravi", ["message or a weapon", "A message"])
	check(NpcManager.decisions.get("signal_view", "") == "message" and gs.has_flag("decision_signal_view_message"), "player decision recorded")
	dm.reset()
	dm.start("ravi_talk")
	var guard := 0
	while dm.is_active() and not dm.current_line().has("choices") and guard < 20:
		dm.advance()
		guard += 1
	check(find_choice("message or a weapon").is_empty(), "an answered question is not asked again")
	dm.reset()
	# ---- Bill's battery
	talk_through("bill", ["heard from her"])
	check(qm.is_active("s04_bill_battery"), "Bill asks for a battery")
	inv.add("battery_9v", 1, false)
	check(NpcManager.dialogue_for("bill") == "bill_battery_done", "carrying a battery changes Bill's conversation")
	var fa: int = inv.total_count("first_aid")
	talk_through("bill")
	check(qm.is_completed("s04_bill_battery") and gs.has_flag("bill_radio_working") and inv.total_count("first_aid") == fa + 1, "Bill's radio works and he gives a first aid kit")
	# ---- locked choices and recruiting Tomas
	talk_through("tomas", ["Sorry about your garage"])
	check(qm.is_active("s05_tomas_tools"), "Tomas asks for tools")
	dm.reset()
	dm.start("tomas_talk")
	guard = 0
	while dm.is_active() and not dm.current_line().has("choices") and guard < 20:
		dm.advance()
		guard += 1
	var join: Dictionary = find_choice("Come and work")
	check(not join.is_empty() and join["locked"] and String(join["why"]) != "", "recruit choice shows locked with a reason (%s)" % join.get("why", ""))
	dm.choose(int(dm.visible_choices().find(join)))
	check(not NpcManager.is_recruited("tomas"), "a locked choice does nothing")
	dm.reset()
	inv.add("mechanical_parts", 3, false)
	inv.add("copper_wire", 2, false)
	talk_through("tomas", ["parts and the wire"])
	check(qm.is_completed("s05_tomas_tools"), "Tomas's tools job completes")
	check(int(gs.trust.get("tomas", 0)) >= 25 and NpcManager.can_recruit("tomas"), "Tomas trusts you enough to join")
	talk_through("tomas", ["Come and work"])
	check(NpcManager.is_recruited("tomas") and NpcManager.area_of("tomas") == "workshop", "Tomas joins and moves to the workshop")
	# ---- Tomas fixes the street line: real power
	inv.add("fuse_10a", 1, false)
	inv.add("copper_wire", 3, false)
	var rm = A["ResourceManager"]
	var before: float = NpcManager.street_feed_watts()
	talk_through("tomas", ["Fix the fallen power line"])
	check(gs.has_flag("power_line_repaired") and before == 0.0 and NpcManager.street_feed_watts() == 45.0, "the repaired line feeds 45 W into the workshop")
	rm.battery_wh = 10.0
	rm.main_breaker = false
	rm._power_tick(60.0)
	check(rm.battery_wh > 10.0, "street feed charges the battery with nothing else running")
	# ---- Asha: recruit conditions and specialist work
	check(NpcManager.area_of("asha") == "", "Asha isn't here before the LED tester")
	A["WorkshopManager"].devices_built["led_tester"] = 1
	check(NpcManager.area_of("asha") == "street", "Asha arrives after the first build")
	talk_through("asha", ["An engineer"])
	gs.change_trust("asha", 40)
	check(not NpcManager.can_recruit("asha"), "Asha needs semiconductor research before joining")
	A["ResearchManager"].researched.append("semiconductor_tech")
	check(NpcManager.can_recruit("asha"), "research unlocks recruiting Asha")
	var xp_before: float = NpcManager.build_xp_mult()
	talk_through("asha", ["Join me"])
	check(NpcManager.is_recruited("asha") and xp_before == 1.0 and NpcManager.build_xp_mult() > 1.0, "Asha boosts build experience")
	inv.add("circuit_board_scrap", 2, false)
	talk_through("asha", ["Strip some scrap"])
	check(inv.total_count("circuit_board_scrap") == 0, "Asha salvages scrap boards into parts")
	# ---- Sam: better reception
	check(NpcManager.area_of("sam") == "", "Sam arrives after Chapter 1")
	gs.set_flag("chapter1_complete")
	talk_through("sam", ["Welcome"])
	gs.change_trust("sam", 10)
	var rx: float = A["NetworkManager"].comm_skill_bonus()
	talk_through("sam", ["Join the station"])
	check(NpcManager.is_recruited("sam") and A["NetworkManager"].comm_skill_bonus() > rx, "Sam improves receiver sensitivity")
	# ---- trading
	var st: Dictionary = NpcManager.trader_state("ravi")
	check(not st["stock"].is_empty(), "Ravi has stock to trade")
	var credit := int(st["credit"])
	inv.add("canned_food", 1, false)
	check(NpcManager.sell("ravi", "canned_food") and int(NpcManager.trader_state("ravi")["credit"]) > credit, "selling earns credit")
	var low := NpcManager.buy_price("ravi", "copper_wire")
	gs.trust["ravi"] = 0
	var high := NpcManager.buy_price("ravi", "copper_wire")
	check(high >= low, "trusted traders charge less (%d vs %d)" % [low, high])
	NpcManager.trader_state("ravi")["credit"] = 0
	check(not NpcManager.buy("ravi", "copper_wire"), "can't buy without credit")
	NpcManager.trader_state("ravi")["credit"] = 50
	var cw: int = inv.count("copper_wire")
	check(NpcManager.buy("ravi", "copper_wire") and inv.count("copper_wire") == cw + 1, "buying takes credit and gives the item")
	# ---- gifts, once a day
	inv.add("energy_bar", 2, false)
	var t0 := int(gs.trust.get("bill", 0))
	check(NpcManager.gift("bill", "energy_bar") == 8 and int(gs.trust["bill"]) == t0 + 8, "a liked gift raises trust")
	check(NpcManager.gift("bill", "energy_bar") == 0, "only one gift per survivor per day")
	# ---- saves: round trip and older saves
	check(sm.save_game("3"), "save with survivors")
	sm.reset_all_for_new_game("Other")
	check(NpcManager.recruited.is_empty() and NpcManager.met.is_empty(), "new game clears survivors")
	check(sm.load_game("3"), "load save with survivors")
	check(NpcManager.is_recruited("tomas") and NpcManager.is_recruited("asha") and NpcManager.is_met("ravi"), "recruits and meetings restored")
	check(NpcManager.decisions.get("signal_view", "") == "message" and int(NpcManager.trader_state("ravi")["credit"]) >= 0, "decisions and trade restored")
	var mig: Dictionary = sm._migrate(2, {"game": {}, "quests": {}})
	check(mig.has("npcs"), "v2 saves gain an empty survivor section")
	NpcManager.load_save_data({})
	check(NpcManager.recruited.is_empty() and NpcManager.area_of("ravi") == "street", "an old save loads with nobody recruited")
	sm.delete_slot("3")
	# ---- in the world: survivors stand there, talk, trade, People tab
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	check(game.world.npcs.has("ravi") and game.world.npcs.has("bill") and not game.world.npcs.has("tomas"), "street shows Ravi and Bill only at the start")
	check(game.world.interactables.has("npc_ravi"), "survivors are interactable")
	gs.set_flag("workshop_powered")
	await get_tree().process_frame
	check(game.world.npcs.has("tomas"), "Tomas appears in the street when power comes on")
	await step_dialogues()
	await close_ui(game)
	await interact(game, "npc_ravi")
	check(dm.is_active() and dm.current.id == "ravi_intro", "walking up to Ravi starts his introduction")
	await step_dialogues()
	dm.reset()
	dm.start("ravi_talk")
	guard = 0
	while dm.is_active() and not dm.current_line().has("choices") and guard < 20:
		dm.advance()
		guard += 1
	dm.choose(int(dm.visible_choices().find(find_choice("Let's trade"))))
	await get_tree().process_frame
	await step_dialogues()
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.ui.current_panel != null and game.ui.current_panel.get_meta("panel_name", "") == "trade", "the trade screen opens after the conversation")
	await close_ui(game)
	game.ui.open_panel("inventory", {"tab": "people"})
	await get_tree().process_frame
	var inv_p = game.ui.current_panel
	check(inv_p != null and inv_p.tabs.get_child(inv_p.tabs.current_tab).name == "People" and inv_p.people_list.get_child_count() >= 1, "People tab lists survivors you've met")
	await close_ui(game)
	NpcManager.recruit("tomas")
	await get_tree().process_frame
	check(game.world.npcs.has("tomas") and game.world.npcs["tomas"].position.z > -6.0, "a recruit moves into the workshop")
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame


func test_districts() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var qm = A["QuestManager"]
	var sm = A["SaveManager"]
	var dm = A["DialogueManager"]
	# ---- data integrity
	check(d.districts.size() == 14, "fourteen districts loaded (%d)" % d.districts.size())
	var ok := true
	var items_ok := true
	var themes := {}
	var positions := {}
	for id in d.districts.keys():
		var x: DistrictData = d.district(id)
		themes[x.theme] = true
		positions[str(x.map_pos)] = true
		if x.display_name == "" or x.description == "" or x.containers.size() < 2 or x.notes.is_empty() or x.cache.is_empty(): ok = false
		if not Rect2(Vector2.ZERO, CityMap.SIZE).has_point(x.map_pos): ok = false
		if not x.unlock_if.is_empty() and x.locked_hint == "": ok = false
		var all_items: Array = []
		for c in x.containers:
			all_items.append_array((c["items"] as Dictionary).keys())
		all_items.append_array((x.cache["items"] as Dictionary).keys())
		for it in all_items:
			if d.item(it) == null:
				items_ok = false
				print("    missing item ", it, " in ", id)
	check(ok, "every district has a name, description, containers, notes, a stash and a lock hint")
	check(items_ok, "every district item exists")
	check(themes.size() == 14 and positions.size() == 14, "fourteen distinct themes and map positions")
	for id in ["leila", "noor", "elena"]:
		var c: CharacterData = d.character(id)
		check(c != null and c.is_survivor() and d.district(c.home) != null and c.recruitable, "%s lives in a district and can join" % id)
	check(d.mission("s06_leila") != null and d.mission("s07_telescope") != null, "district side missions exist")
	# ---- travel rules from a fresh game
	sm.reset_all_for_new_game("Traveller")
	check(Travel.area() == "home" and not Travel.in_district(), "a new game starts at home")
	check(Travel.unlocked("residential") and Travel.unlocked("electronics_market"), "two districts are open from the start")
	check(not Travel.unlocked("industrial") and not Travel.unlocked("underground") and not Travel.unlocked("comm_tower"), "the rest are locked")
	check(Travel.blocker("industrial") == d.district("industrial").locked_hint, "a locked district explains how to open it")
	var mins := Travel.minutes_to("residential")
	var en := Travel.energy_to("residential")
	check(mins >= Travel.MIN_MINUTES and en > 0.0, "a trip costs time and energy (%d min, %d energy)" % [int(mins), int(en)])
	check(Travel.minutes_to("research_lab") > Travel.minutes_to("electronics_market"), "farther districts take longer")
	gs.energy = 100.0
	var t0: float = gs.game_minutes
	check(Travel.go("residential") and Travel.area() == "residential", "travelling changes where you are")
	check(gs.game_minutes >= t0 + mins - 0.1 and gs.energy <= 100.0 - en + 0.01, "time passes and energy drops on the way")
	check(gs.has_flag("visited_residential") and gs.journal.any(func(e): return e["id"] == "place_residential"), "first visit is logged in the journal")
	check(Travel.blocker("residential") != "", "you can't travel to where you already are")
	var kitchen := LootTables.contents("d_residential_kitchen")
	check(int(kitchen.get("canned_food", 0)) == 3 and gs.world["containers"].has("d_residential_kitchen"), "district containers fill on first look and are saved")
	check(LootTables.container_def("dc_residential")["name"] == "Loose floorboard" and LootTables.is_container("dc_residential"), "the hidden stash is a container")
	check(not LootTables.is_container("d_nowhere_x"), "unknown container ids are rejected")
	check(Travel.note_def("dn_residential_fridge")["title"].begins_with("Note"), "district notes can be looked up")
	gs.energy = 1.0
	check(Travel.blocker("electronics_market") != "" and not Travel.go("electronics_market"), "too tired to walk: the trip is refused")
	gs.energy = 100.0
	# Unlocks follow the story.
	Travel.newly_unlocked()
	gs.set_flag("workshop_powered")
	check(Travel.unlocked("industrial") and Travel.newly_unlocked() == ["industrial"], "powering the workshop opens the industrial estate, once")
	check(Travel.newly_unlocked().is_empty(), "no repeat unlock notices")
	inv.add("keycard_bunker", 1, false)
	check(Travel.unlocked("underground"), "the keycard opens the bunker")
	gs.set_flag("visited_underground")
	inv.remove("keycard_bunker", 1)
	check(Travel.unlocked("underground"), "once inside, the bunker stays open")
	gs.set_flag("chapter1_complete")
	check(Travel.unlocked("comm_tower") and Travel.unlocked("settlement") and Travel.unlocked("university"), "finishing Chapter 1 opens the ridge relay, the camp and the university")
	# Scout perk makes walking cheaper.
	var e_before := Travel.energy_to("settlement")
	NpcManager.recruited.append("noor")
	check(Travel.energy_to("settlement") < e_before, "Noor makes travel cheaper")
	NpcManager.recruited.erase("noor")
	# ---- saves: area survives, old saves stay at home
	check(sm.save_game("3"), "save while away in a district")
	sm.reset_all_for_new_game("Other")
	check(Travel.area() == "home", "new game clears the area")
	check(sm.load_game("3") and Travel.area() == "residential" and int(LootTables.contents("d_residential_kitchen").get("canned_food", 0)) == 3, "loading puts you back in the district with its loot state")
	gs.world.erase("area")
	check(Travel.area() == "home", "saves from before districts load at home")
	sm.delete_slot("3")
	# ---- survivors and missions in districts
	sm.reset_all_for_new_game("Traveller")
	gs.set_flag("bill_radio_working")
	gs.set_flag("dlg_bill_intro")
	gs.set_flag("promised_bill")
	qm.start("s06_leila", false)
	check(NpcManager.area_of("leila") == "hospital" and NpcManager.present_in("hospital") == ["leila"], "Leila is at the hospital")
	talk_through("leila", ["Your father"])
	check(gs.has_flag("met_leila") and int(gs.trust.get("leila", 0)) >= 20, "finding Leila: she learns her father is alive")
	check(NpcManager.dialogue_for("bill") == "bill_leila", "Bill has news waiting")
	talk_through("bill")
	check(gs.has_flag("told_bill_leila") and qm.is_completed("s06_leila"), "telling Bill completes Bill's Daughter")
	inv.add("medical_supplies", 1, false)
	talk_through("leila", ["medical supplies"])
	check(int(gs.trust.get("leila", 0)) >= 30 and NpcManager.can_recruit("leila"), "Leila will join once she trusts you")
	talk_through("leila", ["Come and work"])
	check(NpcManager.is_recruited("leila") and NpcManager.has_perk("field_medic"), "Leila joins and brings field medicine")
	gs.set_flag("met_asha")
	talk_through("noor")
	check(qm.is_active("s07_telescope"), "Noor asks you to read the telescope log")
	gs.set_flag("read_dn_university_telescope")
	talk_through("noor", ["The log says"])
	check(qm.is_completed("s07_telescope") and Travel.unlocked("research_lab"), "telling Noor completes The Dish on the Roof and points to the annex")
	gs.change_trust("noor", 5)
	talk_through("noor", ["Explore with me"])
	check(NpcManager.has_perk("scout"), "Noor joins as a scout")
	gs.set_flag("chapter1_complete")
	talk_through("elena", ["Mara says"])
	var t_el := int(gs.trust.get("elena", 0))
	dm.reset()
	NpcManager.talk("elena")
	var guard := 0
	while dm.is_active() and not dm.current_line().has("choices") and guard < 20:
		dm.advance()
		guard += 1
	check(not find_choice("fix the railway radio").is_empty() and find_choice("fix the railway radio")["locked"], "fixing the camp radio shows what parts it needs")
	dm.reset()
	inv.add("relay", 2, false)
	inv.add("speaker", 1, false)
	inv.add("copper_wire", 2, false)
	talk_through("elena", ["fix the railway radio"])
	check(gs.has_flag("railyard_radio_fixed") and int(gs.trust["elena"]) >= t_el + 25 and inv.count("relay") == 0, "the railway radio is fixed with your parts")
	talk_through("elena", ["Join me"])
	check(NpcManager.is_recruited("elena") and NpcManager.has_perk("organizer"), "Elena joins as organiser")
	# ---- in the world: travel, search, read, come home, reload
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	await close_ui(game)
	check(game.world.interactables.has("route_board"), "the street has a city route map")
	await interact(game, "route_board")
	var tp = game.ui.current_panel
	check(tp != null and tp.get_meta("panel_name", "") == "travel" and tp.list.get_child_count() == 14, "the route map opens the travel screen with every district")
	await close_ui(game)
	gs.energy = 100.0
	await game.travel_to("residential")
	check(game.district != null and game.district.data.id == "residential" and Travel.area() == "residential", "travelling builds the district")
	check(game.player.global_position.z < -900.0 and game.player.is_outside() and not game.world.get_node("Street").visible, "you arrive in the district and home is hidden")
	check(game.world.interactables.has("d_residential_kitchen") and game.world.interactables.has("district_exit") and game.world.interactables.has("dc_residential"), "district containers, stash and exit are usable")
	var bag0 := int(inv.count("canned_food"))
	await take_all(game, "d_residential_kitchen")
	check(inv.count("canned_food") >= bag0 + 3 and gs.has_flag("searched_d_residential_kitchen"), "searching a district container fills the backpack")
	await interact(game, "dn_residential_fridge")
	check(dm.is_active() and gs.has_flag("read_dn_residential_fridge") and gs.journal.any(func(e): return e["id"] == "dn_residential_fridge"), "reading a district note shows it and keeps it in the journal")
	await step_dialogues()
	await close_ui(game)
	await interact(game, "dc_residential")
	check(gs.has_flag("searched_dc_residential") and game.ui.current_panel != null, "the hidden stash can be found")
	await close_ui(game)
	check(Travel.progress("residential")["searched"] == 1 and Travel.progress("residential")["cache"], "district progress is tracked")
	await interact(game, "district_exit")
	check(game.ui.current_panel != null and game.ui.current_panel.get_meta("panel_name", "") == "travel", "the exit sign opens the travel map")
	await close_ui(game)
	# Save and reload while away.
	check(sm.save_game("3"), "save in a district")
	sm.load_game("3")
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.district != null and game.district.data.id == "residential" and game.player.global_position.z < -900.0, "loading in a district rebuilds it")
	# The HUD's workshop button walks you home.
	await game._return_to_workshop()
	await create_timer(1.6).timeout
	check(game.district == null and Travel.area() == "home" and game.world.get_node("Street").visible, "returning home drops the district")
	check(game.player.global_position.distance_to(Game.ROUTE_SPAWN) < 1.5, "you arrive back at the bus stop")
	check(not game.world.interactables.has("d_residential_kitchen"), "district interactables are cleaned up")
	# A survivor in a district, and the substation hazard.
	gs.set_flag("bill_radio_working")
	gs.energy = 100.0
	await game.travel_to("hospital")
	check(game.district.npcs.has("leila") and game.world.interactables.has("npc_leila"), "Leila stands in the hospital car park")
	gs.set_flag("tower_online")
	gs.energy = 100.0
	await game.travel_to("substation")
	check(game.district.data.id == "substation" and not game.district.npcs.has("leila"), "travel swaps one district for another")
	gs.health = 100.0
	game.player.global_position = DistrictWorld.ORIGIN + Vector3(-5, 0.05, -11.6)
	game.player.controls_enabled = false
	await create_timer(0.5).timeout
	check(gs.health < 100.0, "live transformers hurt up close")
	game.player.controls_enabled = true
	gs.health = 0.0
	await create_timer(3.2).timeout
	check(Travel.area() == "home" and game.district == null and game.player.position.z > -6.0, "passing out in a district wakes you at home")
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------ Milestone 3

func _give_cost(cost: Dictionary) -> void:
	for k in cost.keys():
		InventoryManager.add(String(k), int(cost[k]), false)

func _pick_labels(p: LabProjectData, labels: Dictionary) -> Dictionary:
	var picks := {}
	for c in p.choices:
		var want := String(labels.get(String(c["id"]), ""))
		for i in (c["options"] as Array).size():
			if LabRunner.option_label(c, i) == want:
				picks[String(c["id"])] = i
	return picks

## Every option of a design is tried; exactly the listed ones may pass.
func _calibrated(p: LabProjectData, passing: Array) -> bool:
	if p.choices.size() == 1:
		var c: Dictionary = p.choices[0]
		for i in (c["options"] as Array).size():
			var lab := LabRunner.option_label(c, i)
			var r := LabRunner.evaluate(p, {String(c["id"]): i}, [])
			if bool(r["pass"]) != passing.has(lab):
				print("    ", p.id, " option ", lab, " pass=", r["pass"])
				return false
		return true
	# Two choices (the relay driver): test the full grid.
	var a: Dictionary = p.choices[0]
	var b: Dictionary = p.choices[1]
	for i in (a["options"] as Array).size():
		for j in (b["options"] as Array).size():
			var lab := LabRunner.option_label(a, i) + "+" + LabRunner.option_label(b, j)
			var r := LabRunner.evaluate(p, {String(a["id"]): i, String(b["id"]): j}, [])
			if bool(r["pass"]) != passing.has(lab):
				print("    ", p.id, " option ", lab, " pass=", r["pass"])
				return false
	return true

func test_labs() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var rm = A["ResourceManager"]
	var wm = A["WorkshopManager"]
	var sm = A["SaveManager"]
	var nm = A["NetworkManager"]
	var cm = get_tree().root.get_node("ContractManager")
	# ---- solver
	var s := CircuitSolver.new([{"id": "V", "type": "V", "n": ["a", "0"], "value": 10.0}, {"id": "R1", "type": "R", "n": ["a", "b"], "value": 1000.0}, {"id": "R2", "type": "R", "n": ["b", "0"], "value": 1000.0}])
	var r := s.op()
	check(r["ok"] and absf(float(r["v"]["b"]) - 5.0) < 0.001, "solver: a divider gives half the voltage")
	s = CircuitSolver.new([{"id": "V", "type": "V", "n": ["a", "0"], "value": 5.0}, {"id": "R", "type": "R", "n": ["a", "k"], "value": 1000.0}, {"id": "D", "type": "D", "n": ["k", "0"]}])
	r = s.op()
	check(r["ok"] and float(r["v"]["k"]) > 0.55 and float(r["v"]["k"]) < 0.8, "solver: a diode drops about 0.65 V (%.2f)" % float(r["v"]["k"]))
	s = CircuitSolver.new([{"id": "V", "type": "V", "n": ["a", "0"], "value": 12.0}, {"id": "R", "type": "R", "n": ["a", "z"], "value": 470.0}, {"id": "Z", "type": "Z", "n": ["0", "z"], "vz": 5.1}])
	r = s.op()
	check(r["ok"] and absf(float(r["v"]["z"]) - 5.1) < 0.2, "solver: a zener holds its voltage (%.2f)" % float(r["v"]["z"]))
	s = CircuitSolver.new([{"id": "V", "type": "V", "n": ["vcc", "0"], "value": 12.0}, {"id": "VI", "type": "V", "n": ["in", "0"], "value": 3.3},
		{"id": "U", "type": "OA", "n": ["in", "out", "out"], "vcc": "vcc", "vee": "0"}, {"id": "RL", "type": "R", "n": ["out", "0"], "value": 10000.0}])
	r = s.op()
	check(r["ok"] and absf(float(r["v"].get("out", 0.0)) - 3.3) < 0.05, "solver: an op-amp follower converges and follows its input")
	s = CircuitSolver.new([{"id": "V", "type": "V", "n": ["a", "0"], "value": 10.0}, {"id": "R", "type": "R", "n": ["a", "c"], "value": 1000.0}, {"id": "C", "type": "C", "n": ["c", "0"], "value": 0.001}])
	r = s.transient(1.0, 0.005)
	var vc: PackedFloat64Array = r["v"]["c"]
	var at_tau := float(vc[vc.size() - 1]) if vc.size() > 0 else 0.0
	check(r["ok"] and absf(at_tau - 6.32) < 0.25, "solver: an RC circuit reaches 63%% after one time constant (%.2f V)" % at_tau)
	check(not CircuitTopology.validate([{"id": "R", "type": "R", "n": ["a", "b"], "value": 10.0}])["ok"], "topology: a circuit with no source or ground is rejected before simulating")
	# ---- data
	check(d.lab_projects.size() == 10 and d.contracts.size() == 18, "10 lab projects and 18 contract templates load")
	var data_ok := true
	for id in d.lab_projects.keys():
		var p: LabProjectData = d.lab_projects[id]
		var ids := {}
		var nodes := {"0": true}
		for e in p.netlist:
			ids[String(e["id"])] = true
			for n in e.get("n", []):
				nodes[String(n)] = true
			if String(e.get("item", "")) != "" and d.item(String(e["item"])) == null: data_ok = false
		for pid in p.layout.get("parts", {}).keys():
			if not ids.has(pid): data_ok = false
		for n in p.layout.get("nodes", {}).keys():
			if not nodes.has(n): data_ok = false
		for it in p.parts.keys():
			if d.item(String(it)) == null: data_ok = false
		if p.reward_item != "" and d.item(p.reward_item) == null: data_ok = false
		if Labs.room(p.lab).is_empty() or p.tests.is_empty() or p.brief == "" or p.lesson == "": data_ok = false
		for e in p.needs:
			if Labs.equipment(String(e)).is_empty(): data_ok = false
		if not data_ok:
			print("    bad project ", id)
			break
	check(data_ok, "every project's parts, nodes, items and instruments exist")
	var c_ok := true
	for id in d.contracts.keys():
		var t: ContractData = d.contracts[id]
		if t.title == "" or t.description == "" or t.levels.is_empty() or d.character(t.client) == null: c_ok = false
		for lv in t.levels:
			if (lv.get("objectives", []) as Array).is_empty() or (lv.get("rewards", {}) as Dictionary).is_empty(): c_ok = false
			for it in lv.get("rewards", {}).get("items", {}).keys():
				if d.item(String(it)) == null: c_ok = false
			for o in lv.get("objectives", []):
				if not String(o["type"]) in ["lab", "deliver", "build", "visit", "research", "link", "equip", "net_node", "net_pair", "net_count"]: c_ok = false
				if String(o["type"]) == "net_node" and not NetSites.SITES.has(String(o["node"])): c_ok = false
				if String(o["type"]) == "net_pair" and not (NetSites.SITES.has(String(o["a"])) and NetSites.SITES.has(String(o["b"]))): c_ok = false
				if String(o["type"]) == "lab" and d.lab_projects.get(String(o["project"])) == null: c_ok = false
				if String(o["type"]) == "deliver" and d.item(String(o["item"])) == null: c_ok = false
				if String(o["type"]) == "equip" and Labs.equipment(String(o["equipment"])).is_empty(): c_ok = false
		if not c_ok:
			print("    bad contract ", id)
			break
	check(c_ok, "every contract has a client, objectives of a known kind and real rewards")
	# ---- calibration: only sensible designs pass
	var lp: Dictionary = d.lab_projects
	check(_calibrated(lp["reg_supply"], ["100 Ω", "150 Ω", "220 Ω"]), "regulated supply: 100 to 220 Ω pass; smaller burns, larger collapses")
	check(_calibrated(lp["rc_timer"], ["33 kΩ"]), "delay timer: only 33 kΩ lands between 0.8 and 1.5 s")
	check(_calibrated(lp["mains_supply"], ["470 µF", "1000 µF"]), "mains supply: too little capacitance drops out, too much overloads the diodes")
	check(_calibrated(lp["charger"], ["8.2 Ω", "10 Ω"]), "charger: 8.2 or 10 Ω; 4.7 Ω cooks the resistor")
	check(_calibrated(lp["solar_controller"], ["8.2 V"]), "solar controller: only the 8.2 V zener cuts off at the right battery voltage")
	check(_calibrated(lp["rf_amp_bias"], ["100 Ω"]), "RF amplifier: only 100 Ω biases it correctly")
	check(_calibrated(lp["emergency_tx"], ["2.2 Ω"]), "emergency transmitter: 2.2 Ω; lower values burn the MOSFET")
	check(_calibrated(lp["repeater_relay"], ["1 kΩ+1N4007 flyback diode"]), "repeater relay: needs enough base current and the flyback diode")
	for rid in ["amp_repair", "receiver_repair"]:
		var p: LabProjectData = lp[rid]
		var healthy: bool = LabRunner.evaluate(p, {}, [])["pass"]
		var all_fail := true
		var readings := {}
		for f in p.faults:
			if LabRunner.evaluate(p, {}, [f])["pass"]:
				all_fail = false
			readings[str(LabRunner.measure(p, {}, [f])["v"])] = true
		check(healthy and all_fail and readings.size() == p.faults.size(), "%s: healthy board passes, every fault fails with its own readings" % rid)
	# ---- rooms and instruments
	sm.reset_all_for_new_game("Engineer")
	rm.main_breaker = true
	rm.battery_wh = rm.battery_capacity()
	check(cm.board_unlocked() == false and not wm.labs_unlocked(), "labs and contracts are locked in a new game")
	_give_cost(Labs.room("electronics")["cost"])
	check(wm.lab_blocker("electronics") != "" and not wm.build_lab("electronics"), "a room can't be built before the workshop has power")
	gs.set_flag("workshop_powered")
	check(wm.labs_unlocked() and cm.board_unlocked(), "power opens the annex and the contract board")
	check(wm.build_lab("electronics") and wm.has_lab("electronics") and inv.total_count("copper_wire") == 0, "building a room uses its materials")
	check(wm.lab_blocker("rf") != "", "the RF lab waits for radio research")
	check(wm.equipment_blocker("oscilloscope") != "", "instruments need their parts")
	rm.set_circuit("labs", false)
	var load0: float = rm.load_watts()
	rm.set_circuit("labs", true)
	check(rm.load_watts() >= load0 + 19.9 and wm.labs_powered(), "the labs circuit draws power")
	var cap0: float = rm.battery_capacity()
	var sol0: float = rm.solar_watts() if rm.has_method("solar_watts") else 0.0
	gs.set_flag("workshop_powered")
	_give_cost(Labs.room("battery")["cost"])
	wm.build_lab("battery")
	for e in ["battery_tester", "pack_assembly", "solar_array", "energy_monitor", "charging_station"]:
		_give_cost(Labs.equipment(e)["cost"])
		wm.install_equipment(e)
	check(absf(rm.battery_capacity() - cap0 * 1.1) < 0.5, "battery tester adds 10%% capacity")
	if rm.has_method("solar_watts") and sol0 > 0.0:
		check(absf(rm.solar_watts() - sol0 * 1.4) < 0.5, "the extra solar array adds 40%% solar power")
	_give_cost({"li_ion_cell": 4, "copper_wire": 1})
	check(wm.assemble_pack() == "" and wm.install_pack() == "" and wm.packs == 1, "a Li-ion pack is built and installed")
	check(absf(rm.battery_capacity() - cap0 * 1.25 * 1.1) < 0.5, "each pack adds 25%% battery capacity")
	inv.add("battery_9v_flat", 1, false)
	rm.battery_wh = rm.battery_capacity()
	var wh0: float = rm.battery_wh
	check(wm.charge_flat_battery() == "" and inv.total_count("battery_9v") >= 1 and rm.battery_wh <= wh0 - 19.9, "the charging station recharges a flat 9 V battery from the bank")
	# Energy monitor sheds lights and labs on a low battery and restores them.
	rm.set_circuit("lights", true)
	rm.battery_wh = rm.battery_capacity() * 0.08
	wm.energy_monitor_tick()
	check(wm.shed and not rm.circuit_on("lights") and not rm.circuit_on("labs"), "energy monitor switches off lights and labs below 12%")
	rm.battery_wh = rm.battery_capacity() * 0.5
	wm.energy_monitor_tick()
	check(not wm.shed and rm.circuit_on("lights") and rm.circuit_on("labs"), "and back on once the battery recovers")
	# RF instruments change the radio numbers.
	A["ResearchManager"].researched.append("radio_receivers")
	_give_cost(Labs.room("rf")["cost"])
	check(wm.build_lab("rf"), "the RF lab can be built after radio research")
	var nf0: float = nm.comm_skill_bonus()
	var g0 := float(nm.tower_antenna()["gain_dbi"])
	check(nm.max_tx_w() == 10.0, "the tower transmitter is limited to 10 W at first")
	for e in ["rx_test", "network_analyzer", "rf_amp_bench", "rf_generator"]:
		_give_cost(Labs.equipment(e)["cost"])
		wm.install_equipment(e)
	check(absf(nm.comm_skill_bonus() - nf0 - 1.0) < 0.01, "receiver test station improves reception by 1 dB")
	check(nm.max_tx_w() == 20.0, "RF amplifier assembly allows 20 W")
	_give_cost(Labs.equipment("spectrum_analyzer")["cost"])
	check(wm.install_equipment("spectrum_analyzer") and absf(nm.comm_skill_bonus() - nf0 - 1.5) < 0.01, "the spectrum analyzer adds another 0.5 dB")
	check(Labs.EQUIPMENT.size() == 20 and Labs.equipment_in("electronics").size() == 5, "five instruments in each of the four rooms")
	if String(nm.tower_config["antenna"]) != "telescopic":
		check(absf(float(nm.tower_antenna()["gain_dbi"]) - g0 - 1.0) < 0.01, "network analyzer tunes the tower antenna (+1 dB)")
	else:
		check(absf(float(nm.tower_antenna()["gain_dbi"]) - g0) < 0.01, "the analyzer doesn't help the telescopic whip")
	# ---- projects
	var reg: LabProjectData = lp["reg_supply"]
	rm.battery_wh = rm.battery_capacity()
	rm.set_circuit("labs", true)
	check(wm.project_blocker(reg) == "", "the regulated supply project is ready")
	inv.add("resistor_220", 2, false)
	var n220: int = inv.total_count("resistor_220")
	var res: Dictionary = wm.test_design(reg, _pick_labels(reg, {"R1": "47 Ω"}))
	check(not res["pass"] and res["burnt"].has("R1") and inv.total_count("resistor_220") == n220 - 1, "a bad design burns R1 and you lose the resistor")
	_give_cost(Labs.equipment("prog_psu")["cost"])
	wm.install_equipment("prog_psu")
	n220 = inv.total_count("resistor_220")
	res = wm.test_design(reg, _pick_labels(reg, {"R1": "47 Ω"}))
	check(not res["pass"] and inv.total_count("resistor_220") == n220, "with the programmable supply nothing is lost")
	# A contract that wants this project, taken before finishing it.
	cm.refresh_offers(true)
	var all_valid := true
	for o in cm.offers:
		if not cm.level_valid(cm.template(String(o["id"])), int(o["level"])):
			all_valid = false
	check(all_valid and cm.offers.size() <= cm.MAX_OFFERS, "every offered contract can actually be completed (%d offers)" % cm.offers.size())
	cm.offers = [{"id": "regulated_supply", "level": 0}]
	check(cm.accept("regulated_supply") and cm.is_active("regulated_supply"), "a contract can be accepted")
	var c: Dictionary = cm.get_active("regulated_supply")
	check(not cm.ready_to_turn_in(c), "it isn't done yet")
	_give_cost(Labs.equipment("pcb_assembly")["cost"])
	wm.install_equipment("pcb_assembly")
	_give_cost(reg.parts)
	var xp0: int = gs.skill_xp("engineering")
	res = wm.test_design(reg, _pick_labels(reg, {"R1": "150 Ω"}))
	check(res["pass"] and wm.project_done("reg_supply") == 1 and gs.has_flag("lab_done_reg_supply"), "the right resistor passes every test")
	check(gs.skill_xp("engineering") > xp0 and inv.total_count("psu_module") == 1, "finishing gives XP, and the PCB station keeps the module")
	c = cm.get_active("regulated_supply")
	check(cm.objective_done(c, 0) and cm.ready_to_turn_in(c), "the contract objective ticks off")
	check(cm.challenge_status(c) == "failed", "the no-overheating bonus is lost after a burnt part")
	var zen0: int = inv.total_count("zener_diode")
	var got: Dictionary = cm.turn_in("regulated_supply")
	check(not got.is_empty() and not got["bonus"] and inv.total_count("zener_diode") > zen0 and not cm.is_active("regulated_supply"), "handing in pays the reward")
	# Repair job: a wrong part doesn't fix it, the right one does.
	var amp: LabProjectData = lp["amp_repair"]
	var fault: Dictionary = wm.current_faults(amp)[0]
	var wrong := "RC" if String(fault["id"]) != "RC" else "R2"
	for it in ["resistor_10k", "resistor_220", "transistor_npn"]:
		inv.add(it, 3, false)
	var rep: Dictionary = wm.replace_part(amp, wrong)
	check(rep["ok"] and not rep["fixed"] and (wm.project_state("amp_repair")["swapped"] as Array).has(wrong), "replacing a healthy part doesn't fix the amplifier")
	rep = wm.replace_part(amp, String(fault["id"]))
	check(rep["ok"] and rep["fixed"] and inv.total_count("audio_amp_board") == 1, "replacing the faulty part fixes it and you keep the board")
	check(int(wm.project_state("amp_repair")["fault"]) == -1, "a new fault is drawn for the next job")
	# Assembly line makes more modules.
	_give_cost(Labs.room("manufacturing")["cost"])
	gs.chapter = 2
	check(wm.build_lab("manufacturing"), "the manufacturing room opens in Chapter 2")
	for e in ["assembly_line", "sorting_bins", "pcb_production", "auto_storage", "mfg_contracts"]:
		_give_cost(Labs.equipment(e)["cost"])
		wm.install_equipment(e)
	_give_cost(reg.parts)
	check(wm.make_another(reg) == "" and inv.total_count("psu_module") == 2, "the assembly line builds another supply")
	inv.add("circuit_board_scrap", 2, false)
	check(wm.sort_scrap().size() == 3, "sorting two scrap boards yields three parts")
	_give_cost({"copper_wire": 2, "circuit_board_scrap": 1})
	check(wm.etch_pcb() == "" and inv.total_count("pcb_blank") >= 1, "PCB production etches a blank board")
	cm.refresh_offers(true)
	check(cm.max_level() >= 0 and cm.offers.size() > 0, "offers keep coming (%d)" % cm.offers.size())
	# Max three at once.
	cm.active = []
	cm.offers = [{"id": "repair_radio", "level": 0}, {"id": "battery_charger", "level": 0}, {"id": "regulated_supply", "level": 0}, {"id": "electrical_fault", "level": 0}]
	for o in cm.offers.duplicate():
		cm.accept(String(o["id"]))
	check(cm.active.size() == cm.MAX_ACTIVE, "no more than three contracts at once")
	cm.abandon(String(cm.active[0]["id"]))
	check(cm.active.size() == cm.MAX_ACTIVE - 1, "a contract can be dropped")
	# ---- saves
	check(sm.save_game("3"), "save with labs and contracts")
	var keep_eq: Array = wm.equipment.duplicate()
	var keep_active: int = cm.active.size()
	sm.reset_all_for_new_game("Other")
	check(wm.labs.is_empty() and cm.active.is_empty(), "a new game clears labs and contracts")
	check(sm.load_game("3") and wm.equipment == keep_eq and wm.packs == 1 and cm.active.size() == keep_active and wm.project_done("reg_supply") == 1, "labs, instruments, packs, projects and contracts survive a save and load")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(sm.slot_path("3")))
	var pl = JSON.parse_string(String(doc["payload"]))
	pl.erase("contracts")
	for k in ["labs", "equipment", "projects", "packs", "shed", "shed_prev"]:
		pl["workshop"].erase(k)
	doc["payload"] = JSON.stringify(pl)
	doc["checksum"] = String(doc["payload"]).sha256_text()
	var w := FileAccess.open(sm.slot_path("3"), FileAccess.WRITE)
	w.store_string(JSON.stringify(doc))
	w.close()
	check(sm.load_game("3") and wm.labs.is_empty() and cm.active.is_empty() and wm.packs == 0 and wm.has_method("labs_unlocked"), "a save from before the labs still loads, with empty labs")
	sm.delete_slot("3")
	# ---- in the world: hatch, annex, screens
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for ch in game.ui.root.get_children():
		if ch is ChapterCard:
			ch._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	await close_ui(game)
	check(game.world.interactables.has("labs_hatch") and game.world.interactables.has("contract_board"), "the workshop has a lab hatch and a contract board")
	await interact(game, "labs_hatch")
	check(not game.in_labs() and game.labs_world == null, "the hatch stays shut without power")
	gs.set_flag("workshop_powered")
	await step_dialogues()
	await close_ui(game)
	await interact(game, "contract_board")
	check(game.ui.current_panel != null and game.ui.current_panel.get_meta("panel_name", "") == "contracts", "the contract board opens the contract screen")
	await close_ui(game)
	await interact(game, "labs_hatch")
	await create_timer(1.0).timeout
	check(game.in_labs() and game.labs_world != null and game.player.global_position.x > 900.0 and not game.world.get_node("Workshop").visible, "the hatch leads down into the lab annex")
	check(not game.player.is_outside(), "the annex counts as indoors")
	check(game.world.interactables.has("lab_room_electronics") and game.world.interactables.has("labs_exit"), "the annex has its rooms and the ladder")
	_give_cost(Labs.room("electronics")["cost"])
	await interact(game, "lab_room_electronics")
	var lpanel = game.ui.current_panel
	check(lpanel != null and lpanel.get_meta("panel_name", "") == "labs" and lpanel.tab == "rooms", "an empty room opens the build screen")
	wm.build_lab("electronics")
	await get_tree().process_frame
	await close_ui(game)
	check(game.world.interactables.has("lab_room_electronics") and is_instance_valid(game.world.interactables["lab_room_electronics"]), "the room's bench appears once it's built")
	await interact(game, "lab_room_electronics")
	lpanel = game.ui.current_panel
	check(lpanel != null and lpanel.tab == "projects" and lpanel.view != null and lpanel.view.project != null, "the bench opens its projects with a live schematic")
	rm.main_breaker = true
	rm.battery_wh = rm.battery_capacity()
	rm.set_circuit("labs", true)
	lpanel._on_probe("out")
	check(lpanel.view.readings.has("out"), "tapping a node shows its voltage")
	await close_ui(game)
	check(sm.save_game("3"), "save in the annex")
	sm.load_game("3")
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.in_labs() and game.labs_world != null and game.labs_world.visible and game.player.global_position.x > 900.0, "loading in the annex puts you back down there")
	await interact(game, "labs_exit")
	await create_timer(1.0).timeout
	check(not game.in_labs() and game.world.get_node("Workshop").visible and game.player.global_position.distance_to(World.LAB_HATCH) < 2.0, "the ladder brings you back up by the hatch")
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame


# ======================================================================
# v0.7 advanced radio: filters, interference, recordings, direction finding
# ======================================================================

func _aim(id: String) -> void:
	var s := RfSources.source(id)
	var rx := RfManager.scanner_rx()
	RfManager.set_bearing(RfManager.apparent_bearing(id, Travel.area(), rx["pos"], s["pos"]))

func _bearing_from(id: String, area: String) -> Dictionary:
	GameState.world["area"] = area
	var s := RfSources.source(id)
	RfManager.set_band(String(s["band"]))
	RfManager.set_freq(float(s["freq"]))
	_aim(id)
	return RfManager.take_bearing()

func test_rf() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var qm = A["QuestManager"]
	var sm = A["SaveManager"]
	var nm = A["NetworkManager"]
	sm.reset_all_for_new_game("Ham")
	# ---- data
	check(d.item("df_kit") != null, "the field scanner item exists")
	var ok := true
	for id in RfSources.hunts():
		var s := RfSources.source(id)
		var site: Vector3 = s["site"]
		if d.district(String(s["district"])) == null or absf(site.x) > DistrictWorld.HALF_W - 2.0 or site.z < DistrictWorld.NORTH + 2.0 or site.z > DistrictWorld.SOUTH - 2.0:
			ok = false
		for it in s["reward"].get("items", {}).keys():
			if d.item(it) == null:
				ok = false
	for m in ["s08_hunt_voice", "s09_hunt_hash", "s10_hunt_bursts"]:
		if d.mission(m) == null or d.mission(m).giver != "sam":
			ok = false
	for id in RfSources.SOURCES.keys():
		var s := RfSources.source(id)
		if RfSources.band_of(float(s["freq"])) != String(s["band"]) or not RfSources.MODES.has(String(s["mode"])):
			ok = false
	check(ok, "every source sits in its band, every hunt has a district, a site inside it and real rewards, and Sam gives the three hunts")
	# ---- filter maths
	check(is_equal_approx(RfManager.overlap_fraction(433.92, 12500.0, 433.92, 10000.0), 1.0), "a 10 kHz signal fits a 12.5 kHz filter")
	check(absf(RfManager.overlap_fraction(433.92, 12500.0, 433.93, 10000.0) - 0.125) < 0.001, "a neighbour 10 kHz away leaks 1/8 into the narrow filter")
	check(RfManager.overlap_fraction(433.915, 12500.0, 433.93, 10000.0) == 0.0, "tuning 5 kHz off keeps the neighbour out completely")
	check(absf(RfManager.overlap_fraction(145.0, 25000.0, 145.0, 8000000.0) - 25000.0 / 8000000.0) < 1e-6, "a narrow filter takes a thin slice of a wide noise source")
	check(absf(RfManager.db_sum([-100.0, -100.0]) + 96.99) < 0.02, "two equal powers add up to 3 dB more")
	# ---- FM keeps the Chapter 1 receiver exactly
	var lab := RfManager.lab_rx()
	var sig: Dictionary = {}
	for x in nm.radio_signals():
		if x["id"] == "harbor":
			sig = x
	var r := RfManager.reception(lab, 98.6, "fm")
	check(not r.is_empty() and r["id"] == "harbor" and absf(float(r["eff"]) - float(sig["snr"])) < 0.01, "FM in the scanner matches the Chapter 1 radio (%.2f vs %.2f dB)" % [float(r.get("eff", 0.0)), float(sig.get("snr", 0.0))])
	r = RfManager.reception(lab, 98.7, "fm")
	check((float(sig["snr"]) - 6.0 < -6.0 and r.is_empty()) or (not r.is_empty() and absf(float(r["eff"]) - (float(sig["snr"]) - 6.0)) < 0.01), "detuning by 0.1 MHz still costs 6 dB on FM (%s, snr %.1f)" % [str(r.get("eff", "none")), float(sig["snr"])])
	check(RfManager.reception(lab, 104.3, "fm").get("no_bearing", false), "the carrier shows up on the scanner too")
	# ---- other transmitters
	check(not RfManager.is_on("harbor_marine") and not RfManager.is_on("fm_voice"), "transmitters stay off until their story turns them on")
	gs.set_flag("heard_harbor")
	check(RfManager.is_on("harbor_marine") and RfManager.is_on("weather_beacon") and RfManager.is_on("key_fob"), "Harbor's marine set, the weather beacon and the stuck key fob are on the air")
	# ---- recording and identification
	GameState.world["area"] = "comm_tower"
	RfManager.set_band("uhf")
	RfManager.set_filter("narrow")
	RfManager.set_freq(432.4)
	_aim("weather_beacon")
	var rx := RfManager.scanner_rx()
	r = RfManager.reception(rx, 432.4)
	check(not r.is_empty() and r["id"] == "weather_beacon" and float(r["eff"]) > 20.0, "the weather beacon is loud at the comm tower (%.1f dB)" % float(r.get("eff", -99.0)))
	check(RfManager.start_recording(r), "start recording a clear signal")
	var st := ""
	for i in 20:
		st = RfManager.record_step(r, 0.25, "comm_tower")
		if st == "saved":
			break
	check(st == "saved" and RfManager.recordings.has("weather_beacon"), "a 4 second recording is saved")
	var res := RfManager.identify("weather_beacon")
	check(res["ok"] and gs.has_flag("rf_id_weather_beacon") and RfManager.identified.has("weather_beacon"), "a clean recording identifies the beacon")
	RfManager.save_recording("harbor_marine", 3.0, 156.8, "home")
	res = RfManager.identify("harbor_marine")
	check(not res["ok"] and not RfManager.identified.has("harbor_marine"), "a noisy voice recording can't be identified (needs 8 dB)")
	RfManager.start_recording(r)
	check(RfManager.record_step({}, 0.25) == "lost" and RfManager.recording_id() == "", "losing the signal drops the recording")
	RfManager.recordings["carrier"] = {"quality": 30.0, "area": "home", "day": 9, "freq": 104.3}
	res = RfManager.identify("carrier")
	check(not res["ok"] and gs.has_flag("rf_carrier_analysed") and String(res["text"]).contains("7 3 1 2"), "the carrier follows no known station format")
	# ---- direction finding
	var tb := RfManager.true_bearing(RfManager.scanner_rx("comm_tower")["pos"], RfSources.source("weather_beacon")["pos"])
	var sw: Array = RfManager.sweep(RfManager.scanner_rx("university"), 432.4, 10.0)
	var best := 0
	for i in sw.size():
		if float(sw[i]) > float(sw[best]):
			best = i
	var true_u := RfManager.true_bearing(RfManager.scanner_rx("university")["pos"], RfSources.source("weather_beacon")["pos"])
	var diff := absf(fposmod(best * 10.0 - true_u + 180.0, 360.0) - 180.0)
	check(sw.size() == 36 and diff <= 12.0, "a sweep peaks towards the transmitter (%d° vs %d°)" % [best * 10, int(true_u)])
	RfManager.set_bearing(fposmod(true_u + 180.0, 360.0))
	var back := RfManager.reception(RfManager.scanner_rx("university"), 432.4)
	RfManager.set_bearing(true_u)
	var front := RfManager.reception(RfManager.scanner_rx("university"), 432.4)
	check(not front.is_empty() and (back.is_empty() or float(front["eff"]) - float(back["eff"]) >= 15.0), "pointing the Yagi away costs a lot of signal")
	# ---- triangulation maths
	var target := Vector2(1000, 800)
	var p1 := Vector2(400, 1500)
	var p2 := Vector2(1600, 1400)
	var est := RfManager.triangulate([{"pos": p1, "bearing": RfManager.true_bearing(p1, target)}, {"pos": p2, "bearing": RfManager.true_bearing(p2, target)}])
	check(est["ok"] and (est["pos"] as Vector2).distance_to(target) < 1.0, "two exact bearings cross at the transmitter")
	est = RfManager.triangulate([{"pos": p1, "bearing": 45.0}, {"pos": p1 + Vector2(100, 100), "bearing": 47.0}])
	check(not est["ok"] and est["reason"] == "parallel", "nearly parallel bearings give no fix")
	est = RfManager.triangulate([{"pos": p1, "bearing": RfManager.true_bearing(p1, target) + 180.0}, {"pos": p2, "bearing": RfManager.true_bearing(p2, target) + 180.0}])
	check(not est["ok"] and est["reason"] == "behind", "bearings pointing away from each other give no fix")
	# ---- Sam hands out the hunts
	gs.set_flag("chapter1_complete")
	check(NpcManager.area_of("sam") != "", "Sam is around after Chapter 1")
	talk_through("sam", ["Welcome"])
	talk_through("sam", ["Anything odd"])
	check(inv.total_count("df_kit") == 1 and RfManager.has_scanner() and qm.is_active("s08_hunt_voice"), "Sam lends you his field scanner and starts the voice hunt")
	# ---- hunt 1: the voice on 106.7
	check(RfManager.is_on("fm_voice"), "the voice is on the air during the hunt")
	var heard := false
	for x in nm.radio_signals():
		if x["id"] == "fm_voice":
			heard = true
	check(heard, "the Chapter 1 radio hears the voice too")
	GameState.world["area"] = "home"
	RfManager.set_band("fm")
	RfManager.set_freq(106.7)
	_aim("fm_voice")
	r = RfManager.reception(RfManager.scanner_rx(), 106.7)
	RfManager.note_reception(r)
	check(gs.has_flag("rf_tuned_fm_voice") and qm.progress.get("s08_hunt_voice", 0) >= 1, "tuning in ticks the first objective")
	RfManager.save_recording("fm_voice", float(r["eff"]), 106.7, "home")
	check(RfManager.identify("fm_voice")["ok"] and gs.has_flag("rf_id_fm_voice"), "the voice is identified from a home recording")
	res = _bearing_from("fm_voice", "residential")
	check(not res["ok"] and RfManager.bearings.get("fm_voice", []).is_empty(), "inside the transmitter's own district the scanner overloads")
	res = _bearing_from("fm_voice", "home")
	check(res["ok"] and gs.has_flag("rf_bearing1_fm_voice") and not RfManager.located("fm_voice"), "one bearing isn't enough")
	res = _bearing_from("fm_voice", "home")
	check(RfManager.bearings["fm_voice"].size() == 1, "a second bearing from the same place replaces the first")
	res = _bearing_from("fm_voice", "electronics_market")
	check(res["ok"] and gs.has_flag("rf_bearing2_fm_voice") and RfManager.located("fm_voice"), "two bearings from different districts locate the voice")
	est = RfManager.estimate("fm_voice")
	check(est["ok"] and (est["pos"] as Vector2).distance_to(RfSources.source("fm_voice")["pos"]) < RfManager.LOCATE_TOLERANCE_M, "the estimate lands near the real transmitter (%d m off)" % int((est["pos"] as Vector2).distance_to(RfSources.source("fm_voice")["pos"])))
	check(RfManager.sites_in("residential") == ["fm_voice"], "the located transmitter appears in its district")
	var before: int = inv.total_count("rf_connector")
	res = RfManager.investigate("fm_voice")
	check(res["ok"] and gs.has_flag("rf_found_fm_voice") and inv.total_count("rf_connector") >= before + 2 and qm.is_completed("s08_hunt_voice"), "investigating finds Mina's transmitter, gives the parts and finishes the hunt")
	check(not RfManager.is_on("fm_voice"), "the voice goes off the air once you've switched it off")
	# ---- hunt 2: wideband hash
	talk_through("sam", ["I found the voice"])
	check(qm.is_active("s09_hunt_hash") and RfManager.is_on("vhf_hash"), "Sam sends you after the hash next")
	gs.set_flag("railyard_radio_fixed")
	GameState.world["area"] = "home"
	RfManager.set_band("vhf")
	RfManager.set_filter("standard")
	RfManager.set_freq(147.2)
	_aim("vhf_hash")
	r = RfManager.reception(RfManager.scanner_rx(), 147.2)
	check(not r.is_empty() and r["id"] == "vhf_hash", "the hash fills empty channels across the band (%s)" % str(r.get("id", "nothing")))
	RfManager.set_freq(145.0)
	_aim("vhf_hash")
	r = RfManager.reception(RfManager.scanner_rx(), 145.0)
	RfManager.note_reception(r)
	RfManager.save_recording("vhf_hash", float(r.get("eff", 0.0)), 145.0, "home")
	RfManager.identify("vhf_hash")
	_bearing_from("vhf_hash", "home")
	_bearing_from("vhf_hash", "hospital")
	check(gs.has_flag("rf_id_vhf_hash") and RfManager.located("vhf_hash"), "the hash is identified and located from home and the hospital")
	RfManager.investigate("vhf_hash")
	check(qm.is_completed("s09_hunt_hash") and not RfManager.is_on("vhf_hash"), "opening the isolator ends the hash")
	GameState.world["area"] = "home"
	check(RfManager.reception(RfManager.scanner_rx(), 147.2).is_empty(), "with the hash gone the empty channels are quiet")
	RfManager.set_freq(145.5)
	RfManager.set_bearing(RfManager.true_bearing(RfManager.scanner_rx()["pos"], RfSources.source("railyard_net")["pos"]))
	r = RfManager.reception(RfManager.scanner_rx(), 145.5)
	check(not r.is_empty() and r["id"] == "railyard_net" and float(r["eff"]) > 6.0, "with the hash gone the railway net comes through (%.1f dB)" % float(r.get("eff", -99.0)))
	# ---- hunt 3: bursts beside a key fob
	talk_through("sam", ["The hash is gone"])
	check(not qm.is_active("s10_hunt_bursts"), "the third hunt waits until you know about the research annex")
	gs.set_flag("read_dn_university_telescope")
	talk_through("sam", ["The hash is gone"])
	check(qm.is_active("s10_hunt_bursts") and RfManager.is_on("uhf_bursts"), "Sam points you at the data bursts")
	GameState.world["area"] = "home"
	RfManager.set_band("uhf")
	RfManager.set_filter("standard")
	RfManager.set_freq(433.92)
	_aim("uhf_bursts")
	r = RfManager.reception(RfManager.scanner_rx(), 433.92)
	check(r.is_empty() or r["id"] != "uhf_bursts" or float(r["eff"]) < 8.0, "in the standard filter the key fob spoils the bursts")
	RfManager.set_filter("narrow")
	RfManager.set_freq(433.915)
	r = RfManager.reception(RfManager.scanner_rx(), 433.915)
	RfManager.note_reception(r)
	check(not r.is_empty() and r["id"] == "uhf_bursts" and float(r["eff"]) >= 10.0 and gs.has_flag("rf_clean_uhf_bursts"), "narrow filter, 5 kHz off: a clean copy (%.1f dB)" % float(r.get("eff", -99.0)))
	RfManager.save_recording("uhf_bursts", float(r["eff"]), 433.915, "home")
	check(RfManager.identify("uhf_bursts")["ok"], "the bursts are identified as telemetry")
	_bearing_from("uhf_bursts", "university")
	_bearing_from("uhf_bursts", "hospital")
	check(RfManager.located("uhf_bursts"), "the bursts are located from the university and the hospital")
	# ---- save, load and old saves
	RfManager.set_filter("wide")
	check(sm.save_game("3"), "save with radio progress")
	sm.reset_all_for_new_game("Other")
	check(RfManager.recordings.is_empty() and RfManager.bearings.is_empty(), "a new game clears recordings and bearings")
	check(sm.load_game("3"), "load it back")
	check(RfManager.recordings.has("uhf_bursts") and RfManager.identified.has("uhf_bursts") and RfManager.bearings.get("uhf_bursts", []).size() == 2 and RfManager.filter_id() == "wide" and RfManager.band() == "uhf", "recordings, identifications, bearings and settings survive a reload")
	RfManager.load_save_data({})
	check(RfManager.band() == "fm" and RfManager.recordings.is_empty(), "an old save without radio data starts with a fresh scanner")
	RfManager.load_save_data({"settings": {"band": "nonsense", "filter": "x", "span": 9, "freq": {"vhf": 150.0}}, "identified": ["bogus"]})
	check(RfManager.band() == "fm" and RfManager.filter_id() == "standard" and int(RfManager.settings["span"]) <= 2 and is_equal_approx(float(RfManager.settings["freq"]["vhf"]), 150.0) and RfManager.identified.is_empty(), "damaged radio save data falls back safely")
	sm.load_game("3")
	# ---- in the world
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.load_slot("3")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c._finish()
	await create_timer(0.6).timeout
	await step_dialogues()
	await close_ui(game)
	if not RfManager.located("uhf_bursts"):
		sm.load_game("3")
		await get_tree().process_frame
	game.ui.open_panel("workshop_menu")
	await get_tree().process_frame
	var wm_panel = game.ui.current_panel
	var has_btn := false
	for b in wm_panel.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Field scanner") and not (b as Button).disabled:
			has_btn = true
	check(has_btn, "the workshop menu has a field scanner button")
	game.ui.open_panel("scanner")
	await get_tree().process_frame
	await create_timer(0.4).timeout
	var sp = game.ui.current_panel
	check(sp != null and sp.get_meta("panel_name", "") == "scanner" and sp.spectrum != null and sp.freq_label.text.contains("MHz"), "the field scanner opens with a live spectrum")
	sp.tab = "df"
	sp._build_tab()
	await get_tree().process_frame
	check(sp.dial != null and sp.dial.size.x > 100.0, "the direction finder dial fits on screen")
	sp._sweep()
	check(sp.dial.sweep.size() == 36, "the dial shows a sweep")
	await close_ui(game)
	game.ui.open_panel("scanner", {"lab": true})
	await get_tree().process_frame
	sp = game.ui.current_panel
	var df_btn_disabled := false
	for b in sp.tab_row.get_children():
		if (b as Button).text == "Direction finder":
			df_btn_disabled = (b as Button).disabled
	check(sp.lab_mode and df_btn_disabled, "on the workshop antenna the direction finder is off")
	await close_ui(game)
	GameState.world["area"] = "home"
	inv.add("canned_food", 3, false)
	gs.energy = 100.0
	await game.travel_to("research_lab")
	await create_timer(0.3).timeout
	check(game.district != null and game.world.interactables.has("rf_site_uhf_bursts"), "the located telemetry box is there in the research lab")
	var near := true
	var site_it = game.world.interactables["rf_site_uhf_bursts"]
	for id in game.district.interactables.keys():
		if id != "rf_site_uhf_bursts" and game.district.interactables[id].position.distance_to(site_it.position) < 2.5:
			near = false
	check(near, "the site doesn't crowd any other interactable")
	await interact(game, "rf_site_uhf_bursts")
	check(gs.has_flag("rf_found_uhf_bursts") and gs.has_flag("telemetry_numbers") and qm.is_completed("s10_hunt_bursts"), "investigating the box finishes the third hunt")
	await step_dialogues()
	check(RfManager.is_on("uhf_bursts"), "the telemetry station keeps sending after you leave it")
	game.ui.open_panel("travel")
	await get_tree().process_frame
	await create_timer(0.2).timeout
	check(game.ui.current_panel != null, "the city map draws with bearings on it")
	await close_ui(game)
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame

# ------------------------------------------------------------ Milestone 5

const NET_UNLOCK_FLAGS := ["workshop_powered", "bill_radio_working", "met_asha", "read_dn_university_telescope", "tower_online", "chapter1_complete", "visited_underground", "tower_repaired"]

func _net_world_ready() -> void:
	var gs = A["GameState"]
	var rm = A["ResourceManager"]
	for f in NET_UNLOCK_FLAGS:
		gs.set_flag(f)
	rm.weather = "clear"
	rm.battery_wh = 1000.0
	rm.main_breaker = true
	rm.circuits["tower"] = true
	NetGrid._invalidate(true)

func _net_build(id: String) -> bool:
	var inv = A["InventoryManager"]
	var cost: Dictionary = NetGrid.build_cost(id)
	for it in cost.keys():
		inv.add(String(it), int(cost[it]), false)
	var d := String(NetSites.site(id)["district"])
	GameState.world["area"] = "home" if d == "home" else d
	var ok := bool(NetGrid.build(id)["ok"])
	GameState.world["area"] = "home"
	return ok

func _net_at(id: String) -> void:
	var d := String(NetSites.site(id)["district"])
	GameState.world["area"] = "home" if d == "home" else d

func test_net() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var sm = A["SaveManager"]
	var rm = A["ResourceManager"]
	sm.reset_all_for_new_game("Net")
	# ---- data
	var ok := true
	for id in NetSites.ORDER:
		var s := NetSites.site(id)
		if s.is_empty() or NetSites.kind_def(id).is_empty():
			ok = false
			continue
		if id != "hub":
			var site: Vector3 = s["site"]
			if d.district(String(s["district"])) == null or absf(site.x) > DistrictWorld.HALF_W - 2.0 or site.z < DistrictWorld.NORTH + 2.0 or site.z > DistrictWorld.SOUTH - 2.0:
				ok = false
		for it in NetGrid.build_cost(id).keys():
			if d.item(String(it)) == null:
				ok = false
		for it in s.get("supply", {}).keys():
			if d.item(String(it)) == null:
				ok = false
		if NetSites.is_settlement(id) and int(s.get("users", 0)) <= 0:
			ok = false
	for f in NetSites.FAULTS.keys():
		for it in NetSites.FAULTS[f]["part"].keys():
			if d.item(String(it)) == null:
				ok = false
	for it in NetSites.SERVICE_COST.keys():
		if d.item(String(it)) == null:
			ok = false
	check(ok and NetSites.ORDER.size() == NetSites.SITES.size(), "every node site has a real district, a place inside it, real parts and supplies")
	check(NetSites.capacity_for(40.0) > NetSites.capacity_for(20.0) and NetSites.capacity_for(20.0) > NetSites.capacity_for(11.0) and NetSites.capacity_for(5.0) == 0, "a cleaner link carries more voice channels, a bad one carries none")
	var hd = d.district("harbor")
	check(hd != null and hd.theme == "harbor" and String(hd.unlock_if.get("flag", "")) == "net_regional" and hd.containers.size() >= 3 and hd.notes.size() >= 1, "the Harbor docks exist and open with a regional network")
	var net_contracts := 0
	for cid in ["net_hospital", "net_railyard", "net_emergency", "net_regional", "net_research"]:
		var t = d.contracts.get(cid)
		if t != null and t.kind == "network" and d.character(t.client) != null:
			net_contracts += 1
	check(net_contracts == 5, "five communication contracts exist with real clients")
	# ---- locked before the tower
	check(not NetGrid.site_unlocked("hub") and not NetGrid.build("hub")["ok"] and NetGrid.hub_draw_w() == 0.0, "nothing can be built before the tower is repaired, and the hub draws nothing")
	var load_before: float = rm.load_watts()
	_net_world_ready()
	check(NetGrid.site_unlocked("hub") and not NetGrid.site_unlocked("market"), "the repaired tower opens the hub; other sites wait for it")
	GameState.world["area"] = "electronics_market"
	check(not NetGrid.can_build("hub")["ok"] and String(NetGrid.can_build("hub")["reason"]).contains("workshop"), "the hub is installed at the workshop, not in the market")
	GameState.world["area"] = "home"
	check(_net_build("hub") and NetGrid.hub_installed and gs.has_flag("net_hub_installed") and NetGrid.online("hub"), "the backbone radio goes in at the workshop and comes online")
	check(NetGrid.hub_draw_w() > 0.0 and rm.load_watts() > load_before - 0.01, "the hub adds its draw to the tower circuit")
	check(NetGrid.site_unlocked("market") and NetGrid.site_unlocked("ridge"), "with the hub in, sites in unlocked districts open")
	GameState.world["area"] = "home"
	check(not NetGrid.can_build("market")["ok"], "a node has to be built on site")
	# ---- build everything
	var built := 0
	for id in NetSites.ORDER:
		if id != "hub" and _net_build(id):
			built += 1
	check(built == NetSites.ORDER.size() - 1, "every node can be built on site with its parts (%d)" % built)
	var all_conn := true
	for sid in NetSites.settlements():
		if not NetGrid.connected(sid) or NetGrid.service(sid) < 0.99:
			all_conn = false
	check(all_conn, "with planned channels every settlement is connected with full service")
	check(NetGrid.route("research").size() >= 3 and NetGrid.route("research")[0] == "research" and NetGrid.route("research")[-1] == "hub", "far sites route through relays back to the hub (%s)" % str(NetGrid.route("research")))
	var through_ridge := 0
	for sid in NetSites.settlements():
		if NetGrid.route(sid).has("ridge"):
			through_ridge += 1
	check(through_ridge >= 3, "the ridge relay carries a big part of the city (%d settlements)" % through_ridge)
	var cong_ok := true
	for id in NetSites.ORDER:
		if id != "hub" and NetGrid.connected(id) and NetGrid.congested(id) != (NetGrid.hop_load(id) > NetGrid.hop_capacity(id)):
			cong_ok = false
	check(cong_ok and NetGrid.hop_load("ridge") > 0, "hop loads add up and congestion matches load against capacity")
	# Knock out two paths: everything squeezes through what's left.
	NetGrid.nodes["market"]["fault"] = "fuse"
	NetGrid.nodes["bunker"]["fault"] = "fuse"
	NetGrid._status_changed()
	var any_cong := false
	var svc_low := false
	for id in NetSites.ORDER:
		if NetGrid.congested(id):
			any_cong = true
	for sid in NetSites.settlements():
		if NetGrid.connected(sid) and NetGrid.service(sid) < 0.99:
			svc_low = true
	check(any_cong and svc_low, "with two nodes down the remaining hop overloads and service drops")
	NetGrid.nodes["market"]["fault"] = ""
	NetGrid.nodes["bunker"]["fault"] = ""
	NetGrid._status_changed()
	# ---- channel planning and hidden nodes
	var saved_ch := {}
	for id in NetGrid.nodes.keys():
		saved_ch[id] = NetGrid.channel(id)
		NetGrid.nodes[id]["channel"] = 1
	NetGrid.hub_channel = 1
	NetGrid._status_changed()
	var n_one := NetGrid.connected_settlements().size()
	var svc_one := 0.0
	for sid in NetSites.settlements():
		svc_one += NetGrid.service(sid) if NetGrid.connected(sid) else 0.0
	svc_one /= float(NetSites.settlements().size())
	var some_interf := false
	for id in NetSites.ORDER:
		for x in NetSites.ORDER:
			if id != x and String(NetGrid.hop(id, x).get("interferer", "")) != "":
				some_interf = true
	check(svc_one < 0.75 and some_interf, "everything on one channel: hidden transmitters wreck the links (%d connected, %d%% average service)" % [n_one, int(svc_one * 100.0)])
	for id in saved_ch.keys():
		NetGrid.nodes[id]["channel"] = saved_ch[id]
	NetGrid._status_changed()
	check(NetGrid.connected_settlements().size() == NetSites.settlements().size(), "putting the planned channels back restores every link")
	var h: Dictionary = NetGrid.hop("market", "hub")
	check(h.has("sinr") and float(h["sinr"]) <= float(h["snr"]) + 0.01, "interference can only lower a link below its noise-only quality")
	var snr_norm := float(NetGrid.hop("ridge", "university")["snr"])
	check(NetGrid.can_configure("ridge") and NetGrid.set_power("ridge", "low") and NetGrid.power_level("ridge") == "low", "a connected node can be turned down from the workshop")
	var snr_low := float(NetGrid.hop("ridge", "university")["snr"])
	var draw_low: float = NetGrid.draw_w("ridge")
	NetGrid.set_power("ridge", "normal")
	check(absf(snr_norm - snr_low - 10.0) < 0.1 and draw_low < NetGrid.draw_w("ridge"), "low power costs the ridge 10 dB on its links but saves battery")
	check(NetGrid.connected_settlements().size() == NetSites.settlements().size(), "back on normal power every settlement is still connected")
	check(not NetGrid.set_channel("ridge", 7) and not NetGrid.set_power("ridge", "max"), "only real channels and power levels are accepted")
	# ---- power over a night
	var rid := "substation"
	NetGrid.nodes[rid]["battery_wh"] = NetGrid.battery_capacity(rid)
	NetGrid.set_power(rid, "high")
	gs.game_minutes = 13.5 * 60.0 + 3.0 * 1440.0  # 19:30 on a later day
	NetGrid.last_minutes = gs.game_minutes
	NetGrid.last_day = gs.day()
	gs.game_minutes += 10.5 * 60.0
	NetGrid.simulate()
	check(bool(NetGrid.node_state(rid)["down"]) and not NetGrid.online(rid), "a solar repeater on high power runs out of battery before dawn")
	gs.game_minutes += 7.0 * 60.0
	NetGrid.simulate()
	check(not bool(NetGrid.node_state(rid)["down"]) and NetGrid.online(rid), "the morning sun charges it back on the air")
	NetGrid.set_power(rid, "normal")
	NetGrid.nodes[rid]["battery_wh"] = NetGrid.battery_capacity(rid)
	var t_night: float = gs.game_minutes - fmod(gs.game_minutes + 360.0, 1440.0) + 1440.0 + 13.5 * 60.0 - 360.0
	gs.game_minutes = t_night
	NetGrid.last_minutes = t_night
	gs.game_minutes += 10.5 * 60.0
	NetGrid.simulate()
	check(NetGrid.online(rid) and NetGrid.battery_percent(rid) > 10.0, "on normal power the same repeater lasts the night (%d%% left)" % int(NetGrid.battery_percent(rid)))
	var cap0: float = NetGrid.solar_capacity_w(rid)
	inv.add("solar_cell", 1, false)
	_net_at(rid)
	check(NetGrid.upgrade(rid, "solar")["ok"] and NetGrid.solar_capacity_w(rid) > cap0, "an extra solar cell raises the panel output")
	inv.add("li_battery_pack", 1, false)
	var b0: float = NetGrid.battery_capacity(rid)
	check(NetGrid.upgrade(rid, "battery")["ok"] and NetGrid.battery_capacity(rid) > b0, "a battery pack adds storage")
	GameState.world["area"] = "home"
	check(not NetGrid.upgrade("maple", "solar")["ok"], "a settlement on its own power takes no solar upgrade")
	# ---- wear, faults, service and repair
	var fid := "market"
	NetGrid.nodes[fid]["condition"] = 0.5
	NetGrid.last_minutes = gs.game_minutes
	gs.game_minutes += 120.0
	NetGrid.simulate()
	check(NetGrid.fault(fid) != "" and not NetGrid.fault_known(fid) and String(NetGrid.status(fid)["state"]) == "fault", "a worn-out node breaks down and nobody knows why yet")
	check(not NetGrid.connected("maple") or NetGrid.route("maple").find("market") < 0, "traffic stops using the broken node")
	var r_away: Dictionary = NetGrid.repair(fid)
	check(not r_away["ok"] and String(r_away["reason"]).begins_with("Go to"), "repairs have to be done on site")
	_net_at(fid)
	NetGrid.inspect(fid)
	check(NetGrid.fault_known(fid), "inspecting the node on site shows the fault")
	for it in NetGrid.repair_cost(fid).keys():
		inv.add(String(it), int(NetGrid.repair_cost(fid)[it]), false)
	check(NetGrid.repair(fid)["ok"] and NetGrid.fault(fid) == "" and NetGrid.condition(fid) >= 60.0 and NetGrid.online(fid), "the right part fixes it")
	for it in NetSites.SERVICE_COST.keys():
		inv.add(String(it), int(NetSites.SERVICE_COST[it]), false)
	NetGrid.nodes[fid]["condition"] = 50.0
	check(NetGrid.service_node(fid)["ok"] and NetGrid.condition(fid) == 100.0, "a service visit brings the condition back to 100%")
	GameState.world["area"] = "home"
	# Wear is faster in storms and on the exposed ridge.
	NetGrid.nodes["market"]["condition"] = 100.0
	NetGrid.nodes["ridge"]["condition"] = 100.0
	rm.weather = "storm"
	NetGrid.last_minutes = gs.game_minutes
	gs.game_minutes += 600.0
	NetGrid.simulate()
	var wear_m: float = 100.0 - NetGrid.condition("market")
	var wear_r: float = 100.0 - NetGrid.condition("ridge")
	rm.weather = "clear"
	NetGrid.nodes["market"]["condition"] = 100.0
	NetGrid.last_minutes = gs.game_minutes
	gs.game_minutes += 600.0
	NetGrid.simulate()
	var wear_c: float = 100.0 - NetGrid.condition("market")
	check(wear_m > wear_c * 2.5 and wear_r > wear_m * 1.4, "storms wear nodes faster, and the exposed ridge fastest (%.1f / %.1f / %.1f)" % [wear_c, wear_m, wear_r])
	# Sam spots faults at once, Tomas halves the wear and service costs.
	if not NpcManager.recruited.has("sam"):
		NpcManager.recruited.append("sam")
	NetGrid.nodes["maple"]["condition"] = 0.2
	NetGrid.last_minutes = gs.game_minutes
	gs.game_minutes += 120.0
	NetGrid.simulate()
	check(NpcManager.has_perk("channel_monitor") and NetGrid.fault("maple") != "" and NetGrid.fault_known("maple"), "with Sam on the team a new fault is known straight away")
	_net_at("maple")
	for it in NetGrid.repair_cost("maple").keys():
		inv.add(String(it), int(NetGrid.repair_cost("maple")[it]), false)
	NetGrid.repair("maple")
	GameState.world["area"] = "home"
	NetGrid.nodes["maple"]["condition"] = 100.0
	# ---- daily supplies and story
	for sid in NetSites.settlements():
		NetGrid.nodes[sid]["condition"] = 100.0
		NetGrid.nodes[sid]["fault"] = ""
	NetGrid._status_changed()
	var water0: int = inv.total_count("water_bottle")
	NetGrid.last_day = gs.day()
	NetGrid.last_minutes = gs.game_minutes
	gs.game_minutes += 1440.0
	NetGrid.simulate()
	check(inv.total_count("water_bottle") > water0, "connected settlements send supplies once a day (%d to %d water)" % [water0, inv.total_count("water_bottle")])
	check(gs.has_flag("net_connected_maple") and gs.has_flag("net_connected_hospital") and gs.has_flag("net_carrier_everywhere") and gs.has_flag("net_research_linked"), "connections are remembered and the story notes them")
	check(gs.has_flag("net_regional") and Travel.unlocked("harbor"), "a regional network opens the Harbor docks on the city map")
	# ---- contracts
	var cm = ContractManager
	check(cm.objective_possible({"type": "net_node", "node": "hospital"}) and not cm.objective_possible({"type": "net_node", "node": "nowhere"}) and cm.objective_possible({"type": "net_count", "n": 4}) and not cm.objective_possible({"type": "net_count", "n": 40}), "network objectives are checked for sense")
	check(cm._state_done({"type": "net_node", "node": "hospital"}) and cm._state_done({"type": "net_pair", "a": "university", "b": "research"}) and cm._state_done({"type": "net_count", "n": 4}), "a working network fulfils the objectives")
	check(cm.describe_objective({"type": "net_pair", "a": "bunker", "b": "hospital"}).contains("St. Agnes") and cm.describe_objective({"type": "net_count", "n": 4}).contains("now"), "objectives read in plain words")
	cm.active = [{"id": "net_railyard", "level": 0, "day": gs.day(), "done": [false], "base": {}, "challenge_ok": true}]
	check(cm.ready_to_turn_in(cm.active[0]), "with the Railyard on the network the contract can be handed in")
	var food0: int = inv.total_count("canned_food")
	check(not cm.turn_in("net_railyard").is_empty() and inv.total_count("canned_food") >= food0 + 3, "handing it in pays out")
	NetGrid.nodes["railyard"]["fault"] = "fuse"
	NetGrid._status_changed()
	check(not cm._state_done({"type": "net_node", "node": "railyard"}), "a broken node no longer counts")
	NetGrid.nodes["railyard"]["fault"] = ""
	NetGrid._status_changed()
	# ---- save and load
	var snap: Dictionary = NetGrid.get_save_data().duplicate(true)
	check(sm.save_game("3"), "save with a network")
	sm.reset_all_for_new_game("Other")
	check(not NetGrid.hub_installed and NetGrid.nodes.is_empty(), "a new game has no network")
	check(sm.load_game("3"), "load it back")
	check(NetGrid.hub_installed and NetGrid.nodes.size() == snap["nodes"].size() and NetGrid.channel("ridge") == int(snap["nodes"]["ridge"]["channel"]) and NetGrid.solar_capacity_w("substation") > NetSites.KINDS["repeater"]["solar_w"], "nodes, channels and upgrades survive a reload")
	check(NetGrid.connected_settlements().size() == NetSites.settlements().size(), "the network works again after loading")
	NetGrid.load_save_data({})
	check(not NetGrid.hub_installed and NetGrid.nodes.is_empty() and NetGrid.hub_draw_w() == 0.0, "an old save without network data starts with none")
	NetGrid.load_save_data({"hub": true, "hub_channel": 9, "hub_power": "huge", "nodes": {"market": {"condition": 500, "fault": "gremlins", "battery_wh": 99999, "channel": -3, "power": "x", "solar_up": 50}, "atlantis": {}, "maple": "junk"}, "warned": "x"})
	check(NetGrid.hub_channel == 3 and NetGrid.hub_power == "normal" and NetGrid.nodes.size() == 1 and NetGrid.condition("market") == 100.0 and NetGrid.fault("market") == "fuse" and NetGrid.channel("market") == 1 and NetGrid.battery_wh("market") <= NetGrid.battery_capacity("market") and int(NetGrid.node_state("market")["solar_up"]) == NetSites.MAX_UPGRADES, "damaged network data is cleaned up on load")
	sm.load_game("3")
	# ---- in the world
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.load_slot("3")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c._finish()
	await create_timer(0.6).timeout
	await step_dialogues()
	await close_ui(game)
	game.ui.open_panel("workshop_menu")
	await get_tree().process_frame
	var has_net_btn := false
	for b in game.ui.current_panel.find_children("*", "Button", true, false):
		if (b as Button).text.contains("Network operations"):
			has_net_btn = true
	check(has_net_btn, "the workshop menu has a Network operations button")
	await close_ui(game)
	game.ui.open_panel("netops", {"node": "ridge"})
	await get_tree().process_frame
	await create_timer(0.3).timeout
	var np = game.ui.current_panel
	check(np != null and np.get_meta("panel_name", "") == "netops", "the network operations screen opens")
	var small := 0
	for b in np.find_children("*", "Button", true, false):
		if (b as Button).visible and (b as Button).size.y < 44.0:
			small += 1
	check(small == 0, "every button on the network screen is big enough to tap (%d too small)" % small)
	await close_ui(game)
	var crowd_fail: Array = []
	var phys_fail: Array = []
	for id in NetSites.ORDER:
		if id == "hub":
			continue
		GameState.world["area"] = "home"
		gs.energy = 100.0
		inv.add("canned_food", 2, false)
		await game.travel_to(String(NetSites.site(id)["district"]))
		await create_timer(0.25).timeout
		var key: String = "net_node_" + id
		if game.district == null or not game.world.interactables.has(key):
			crowd_fail.append(id + "(missing)")
			continue
		var it = game.world.interactables[key]
		for other in game.district.interactables.keys():
			if other != key and game.district.interactables[other].position.distance_to(it.position) < 2.5:
				crowd_fail.append("%s~%s" % [id, other])
		var site: Vector3 = NetSites.site(id)["site"]
		var q := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 1.2
		q.shape = sph
		q.transform = Transform3D(Basis(), DistrictWorld.ORIGIN + site + Vector3(0, 1.6, 0))
		var hits: Array = game.get_world_3d().direct_space_state.intersect_shape(q, 8)
		for hres in hits:
			var col = hres["collider"]
			var mine := false
			var pn: Node = col
			while pn != null:
				if pn.name == "NetSite":
					mine = true
					break
				pn = pn.get_parent()
			if not mine and not (col is CharacterBody3D):
				phys_fail.append("%s:%s" % [id, String(col.name)])
		if id == "ridge":
			await interact(game, key)
			var rp = game.ui.current_panel
			check(rp != null and rp.get_meta("panel_name", "") == "netops", "walking up to a node opens its screen")
			await close_ui(game)
	check(crowd_fail.is_empty(), "every node stands in its district without crowding other things %s" % str(crowd_fail))
	check(phys_fail.is_empty(), "no node mast overlaps scenery %s" % str(phys_fail))
	GameState.world["area"] = "home"
	gs.energy = 100.0
	await game.travel_to("harbor")
	await create_timer(0.3).timeout
	check(game.district != null and game.district.data.id == "harbor" and game.world.interactables.has("d_harbor_harbormaster"), "the Harbor docks can be visited")
	await close_ui(game)
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame

# ---------------------------------------------------------------- v0.9

## Sets the clock to an hour of the current day.
func _set_hour(gs, h: float) -> void:
	var day_start: float = floor((gs.game_minutes + 360.0) / 1440.0) * 1440.0 - 360.0
	gs.game_minutes = day_start + h * 60.0

func test_env() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var sm = A["SaveManager"]
	var rm = A["ResourceManager"]
	sm.reset_all_for_new_game("Env")
	# ---- weather data
	var ok := true
	for w in rm.WEATHER.keys():
		for k in ["solar", "rain", "loss_db", "noise_db", "fog", "wind", "label"]:
			if not rm.WEATHER[w].has(k):
				ok = false
		if not rm.WEATHER_NEXT.has(w) or not NetSites.WEATHER_DECAY.has(w):
			ok = false
		for nx in rm.WEATHER_NEXT.get(w, []):
			if not rm.WEATHER.has(nx):
				ok = false
	check(ok and rm.WEATHER.size() == 5 and rm.WEATHER.has("fog") and rm.WEATHER.has("wind"), "five kinds of weather (clear, rain, storm, fog, wind), each fully described")
	var reach := {"rain": true}
	for i in 6:
		for w in reach.keys():
			for nx in rm.WEATHER_NEXT[w]:
				reach[nx] = true
	check(reach.size() == rm.WEATHER.size(), "every kind of weather can actually come round")
	var keep := [rm.WEATHER["clear"]["solar"], rm.WEATHER["rain"]["loss_db"], rm.WEATHER["storm"]["noise_db"], rm.WEATHER["rain"]["rain"]]
	check(keep == [1.0, 1.5, 3.0, 0.6], "the original weather keeps its old effect on solar, signal loss and noise")
	# ---- weather effects
	rm.set_weather("clear")
	var m_clear: float = Travel.minutes_to("residential")
	var e_clear: float = Travel.energy_to("residential")
	rm.set_weather("fog")
	check(Travel.minutes_to("residential") > m_clear and Travel.energy_to("residential") == e_clear, "fog makes walking slower but not more tiring (%d to %d min)" % [int(m_clear), int(Travel.minutes_to("residential"))])
	check(rm.solar_watts() <= 240.0 * 0.6 + 1.0 and rm.mast_work_blocker() == "", "fog cuts solar but you can still climb masts")
	rm.set_weather("wind")
	check(rm.mast_work_blocker() != "" and Travel.minutes_to("residential") == m_clear, "a gale keeps you off the masts but doesn't slow walking")
	rm.set_weather("storm")
	check(rm.mast_work_blocker() != "", "so does a storm")
	rm.set_weather("rain")
	check(rm.mast_work_blocker() == "", "rain alone doesn't stop mast work")
	# Wind and network masts.
	NetGrid.hub_installed = true
	gs.world["area"] = String(NetSites.site("market")["district"])
	for it in NetGrid.build_cost("market").keys():
		inv.add(String(it), int(NetGrid.build_cost("market")[it]) + 1, false)
	rm.set_weather("wind")
	var cb: Dictionary = NetGrid.can_build("market")
	check(not cb["ok"] and String(cb["reason"]).contains("windy"), "you can't put up a repeater mast in a gale")
	rm.set_weather("clear")
	check(NetGrid.can_build("market")["ok"] and NetGrid.build("market")["ok"], "once the wind drops it goes up")
	rm.set_weather("wind")
	inv.add("solar_cell", 1, false)
	check(not NetGrid.upgrade("market", "solar")["ok"], "nor fit a panel up the mast in a gale")
	NetGrid.nodes["market"]["fault"] = "antenna"
	NetGrid.nodes["market"]["fault_known"] = true
	for it in NetGrid.repair_cost("market").keys():
		inv.add(String(it), 2, false)
	check(not NetGrid.repair("market")["ok"], "nor fix a broken antenna up there")
	rm.set_weather("clear")
	check(NetGrid.repair("market")["ok"], "the antenna gets fixed in calm weather")
	var water_fog := false
	var water_clear := false
	var ant_wind := false
	for hr in 120:
		if NetGrid._pick_fault("market", hr, "fog") == "water":
			water_fog = true
		if NetGrid._pick_fault("market", hr, "clear") == "water":
			water_clear = true
		if NetGrid._pick_fault("market", hr, "wind") == "antenna":
			ant_wind = true
	check(water_fog and not water_clear and ant_wind, "damp fog lets water into boxes, wind damages antennas")
	NetGrid.reset_new_game()
	gs.world["area"] = "home"
	# ---- day and night
	check(World.phase_at(2.0) == "night" and World.phase_at(6.3) == "sunrise" and World.phase_at(12.0) == "day" and World.phase_at(19.0) == "sunset" and World.phase_at(23.0) == "night", "the day has night, sunrise, daytime and sunset")
	var night: Dictionary = World.sky_look(1.0)
	check(absf(float(night["light_e"]) - 0.32) < 0.001 and absf(float(night["amb_e"]) - 0.5) < 0.001 and (night["fog"] as Color).is_equal_approx(Color(0.16, 0.22, 0.32)), "night looks exactly as the game always did")
	var noon: Dictionary = World.sky_look(12.5)
	check(float(noon["light_e"]) > 1.0 and float(noon["pitch"]) < -55.0 and World.day_amount(12.0) == 1.0 and World.day_amount(0.0) == 0.0, "midday is bright with the sun high")
	check(float(World.sky_look(6.0)["yaw"]) < -60.0 and float(World.sky_look(19.25)["yaw"]) > 60.0, "the sun rises in the east and sets in the west")
	var max_jump := 0.0
	var prev: Dictionary = World.sky_look(0.0)
	for i in range(1, 241):
		var cur: Dictionary = World.sky_look(i * 0.1)
		max_jump = maxf(max_jump, absf(float(cur["light_e"]) - float(prev["light_e"])))
		prev = cur
	check(max_jump < 0.12, "light changes smoothly through the day (largest step %.3f)" % max_jump)
	_set_hour(gs, 22.0)
	check(rm.is_night(), "22:00 counts as night")
	var e_night: float = Travel.energy_to("residential")
	_set_hour(gs, 12.0)
	check(not rm.is_night() and e_night > Travel.energy_to("residential"), "walking in the dark costs more energy (%d against %d)" % [int(e_night), int(Travel.energy_to("residential"))])
	# ---- restoration data
	ok = Restoration.ORDER.size() == Restoration.PROJECTS.size()
	for id in Restoration.ORDER:
		var p: Dictionary = Restoration.project(id)
		var area := String(p.get("area", ""))
		if area != "home" and d.district(area) == null:
			ok = false
		for it in p["cost"].keys():
			if d.item(String(it)) == null:
				ok = false
		if area != "home":
			var site: Vector3 = p["site"]
			if absf(site.x) > DistrictWorld.HALF_W - 3.0 or site.z < DistrictWorld.NORTH + 2.0 or site.z > DistrictWorld.SOUTH - 2.0:
				ok = false
		for k in ["name", "about", "benefit", "done_text", "requires_text"]:
			if String(p.get(k, "")) == "":
				ok = false
	check(ok, "every restoration project has a real place, real parts and plain descriptions")
	# ---- street lights
	check(Restoration.blocker("streetlights") == Restoration.project("streetlights")["requires_text"], "the street lights wait for the power line")
	gs.set_flag("power_line_repaired")
	inv.bag.clear()
	inv.storage.clear()
	check(Restoration.blocker("streetlights") == "Missing parts.", "then for parts")
	for it in Restoration.project("streetlights")["cost"].keys():
		inv.add(String(it), int(Restoration.project("streetlights")["cost"][it]), false)
	check(Restoration.restore("streetlights")["ok"] and gs.has_flag("restored_streetlights") and inv.total_count("relay") == 0, "you restore them with the parts")
	check(not Restoration.restore("streetlights")["ok"], "a project can't be done twice")
	_set_hour(gs, 22.0)
	check(Travel.energy_to("residential") == e_clear, "with the lamps working, night walks cost no extra")
	_set_hour(gs, 12.0)
	# ---- substation
	check(NpcManager.street_feed_watts() == 45.0 and RfManager.is_on("substation_corona"), "before the substation: 45 W street feed and arcing insulators")
	for it in Restoration.project("substation")["cost"].keys():
		inv.add(String(it), int(Restoration.project("substation")["cost"][it]), false)
	check(Restoration.blocker("substation").contains("Eastside"), "the substation job has to be done at the substation")
	gs.world["area"] = "substation"
	check(Restoration.restore("substation")["ok"], "restore the feeder on site")
	check(NpcManager.street_feed_watts() == 90.0 and not RfManager.is_on("substation_corona"), "the street feed doubles and the hiss stops")
	gs.world["area"] = "home"
	# ---- community radio
	for it in Restoration.project("broadcast")["cost"].keys():
		inv.add(String(it), int(Restoration.project("broadcast")["cost"][it]), false)
	check(not Restoration.available("broadcast") and not RfManager.is_on("community_fm"), "no station before the tower is on the air")
	gs.set_flag("tower_online")
	check(Restoration.restore("broadcast")["ok"] and RfManager.is_on("community_fm") and not RfManager.entry("community_fm").is_empty(), "your own station goes on the air")
	var fm_ok := true
	for e in RfManager.on_air():
		if e["band"] == "fm" and e["id"] != "community_fm" and absf(float(e["freq"]) - 97.9) < 0.5:
			fm_ok = false
	check(fm_ok and RfManager.transcript("community_fm") != "", "it has its own clear frequency and something to say")
	# ---- shelter
	for it in Restoration.project("shelter")["cost"].keys():
		inv.add(String(it), int(Restoration.project("shelter")["cost"][it]), false)
	gs.world["area"] = "residential"
	check(not Restoration.available("shelter") and Restoration.blocker("shelter").contains("network"), "the shelter waits for Maple Row to be on your network")
	gs.set_flag("net_connected_maple")
	check(Restoration.restore("shelter")["ok"] and Restoration.pantry_ready(), "the shelter reopens with a pantry")
	var bars: int = inv.total_count("energy_bar")
	var water: int = inv.total_count("water_bottle")
	check(Restoration.claim_pantry() and inv.total_count("energy_bar") == bars + 1 and inv.total_count("water_bottle") == water + 1, "the pantry shares food and water")
	check(not Restoration.claim_pantry(), "once a day")
	gs.game_minutes += 1440.0
	check(Restoration.pantry_ready() and Restoration.claim_pantry(), "and again the next day")
	gs.world["area"] = "home"
	check(Restoration.done_count() == 4 and gs.has_flag("city_restoration_complete"), "all four done marks the city as restored")
	# ---- saves
	rm.set_weather("fog")
	check(sm.save_game("3"), "save with restorations and fog")
	sm.reset_all_for_new_game("Other")
	check(Restoration.done_count() == 0 and NpcManager.street_feed_watts() == 0.0, "a new game has nothing restored")
	check(sm.load_game("3") and Restoration.done_count() == 4 and rm.weather == "fog" and NpcManager.street_feed_watts() == 90.0, "restorations and fog survive a reload")
	rm.load_save_data({"weather": "blizzard"})
	check(rm.weather == "rain", "unknown weather in a save falls back to rain")
	# An older save: no restoration flags at all.
	sm.reset_all_for_new_game("Old")
	gs.set_flag("power_line_repaired")
	check(NpcManager.street_feed_watts() == 45.0 and Restoration.done_count() == 0 and not RfManager.is_on("community_fm"), "a save from before restoration plays exactly as before")
	# ---- in the world
	sm.load_game("3")
	rm.set_weather("clear")
	_set_hour(gs, 22.0)
	gs.flags.erase("restored_streetlights")
	gs.flags.erase("restored_broadcast")
	check(sm.save_game("3"), "save a night-time street before the lamps")
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.load_slot("3")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c._finish()
	await create_timer(0.6).timeout
	await step_dialogues()
	await close_ui(game)
	var w = game.world
	rm.set_weather("clear")
	w.update_cycle(true)
	check(w.lamps_lit() == 5, "before restoration two street lamps are dead (%d lit)" % w.lamps_lit())
	check(absf(w.moon.light_energy - 0.32) < 0.01 and absf(w.env.ambient_light_energy - 0.5) < 0.01, "the street at night is lit as it always was")
	check(not w.get_node("Street/OnAirSign").visible, "no ON AIR sign yet")
	check(w.interactables.has("restore_streetlights"), "the lamps' control box is on the first pole")
	await interact(game, "restore_streetlights")
	var rp = game.ui.current_panel
	check(rp != null and rp.get_meta("panel_name", "") == "restore", "the control box opens the restoration screen")
	var small := 0
	for b in rp.find_children("*", "Button", true, false):
		if (b as Button).visible and (b as Button).size.y < 44.0:
			small += 1
	check(small == 0, "every button on the restoration screen is big enough to tap (%d too small)" % small)
	await close_ui(game)
	gs.set_flag("restored_streetlights")
	gs.set_flag("restored_broadcast")
	await get_tree().process_frame
	check(w.lamps_lit() == 7 and w.get_node("Street/OnAirSign").visible, "restored: all seven lamps burn and the ON AIR sign is lit")
	_set_hour(gs, 12.0)
	w.update_cycle(true)
	check(w.lamps_lit() == 0 and w.moon.light_energy > 0.9 and w.env.ambient_light_energy > 0.7, "at midday the sun is up and the lamps switch themselves off")
	var pushes0: int = w.sky_pushes
	for i in 20:
		gs.game_minutes += 5.0
		w.update_cycle()
	check(w.sky_pushes == pushes0, "the sky isn't re-baked while nothing changes (cheap on phones)")
	_set_hour(gs, 6.2)
	pushes0 = w.sky_pushes
	for i in 20:
		gs.game_minutes += 3.0
		w.update_cycle()
	check(w.sky_pushes > pushes0 and w.sky_pushes - pushes0 <= 20, "at sunrise it re-bakes only as the colours move (%d times)" % (w.sky_pushes - pushes0))
	_set_hour(gs, 12.0)
	rm.set_weather("clear")
	var fog_clear: float = w.env.fog_density
	var sun_clear: float = w.moon.light_energy
	rm.set_weather("fog")
	check(w.env.fog_density > fog_clear * 2.0, "fog thickens the air")
	rm.set_weather("storm")
	check(w.moon.light_energy < sun_clear * 0.7 and w.rain.emitting, "a storm darkens the day and brings rain")
	rm.set_weather("clear")
	gs.world["in_labs"] = true
	game._apply_area()
	await get_tree().process_frame
	check(w.underground and absf(w.moon.light_energy - 0.32) < 0.01, "underground it stays as dark as ever, even at noon")
	gs.world["in_labs"] = false
	game._apply_area()
	await get_tree().process_frame
	check(not w.underground and w.moon.light_energy > 0.9, "back outside it's daytime again")
	# Districts.
	var crowd_fail: Array = []
	var phys_fail: Array = []
	for rid in ["substation", "shelter"]:
		var area := String(Restoration.project(rid)["area"])
		gs.world["area"] = area
		game._apply_area()
		await create_timer(0.25).timeout
		var key: String = "restore_" + rid
		if game.district == null or not game.world.interactables.has(key):
			crowd_fail.append(rid + "(missing)")
			continue
		var it = game.world.interactables[key]
		for other in game.district.interactables.keys():
			if other != key and game.district.interactables[other].position.distance_to(it.position) < 2.5:
				crowd_fail.append("%s~%s" % [rid, other])
		var site: Vector3 = Restoration.project(rid)["site"]
		var probes: Array = [Vector3(0, 1.6, 0)]
		if rid == "shelter":
			probes += [Vector3(1.8, 1.6, -1.4), Vector3(3.2, 1.6, -1.4)]
		for probe in probes:
			var q := PhysicsShapeQueryParameters3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 1.0
			q.shape = sph
			q.transform = Transform3D(Basis(), DistrictWorld.ORIGIN + site + probe)
			for hres in game.get_world_3d().direct_space_state.intersect_shape(q, 8):
				var col = hres["collider"]
				var mine := false
				var pn: Node = col
				while pn != null:
					if pn.name == "Restoration":
						mine = true
						break
					pn = pn.get_parent()
				if not mine and not (col is CharacterBody3D):
					phys_fail.append("%s:%s" % [rid, String(col.name)])
		var lights: int = game.district.get_node("Restoration").find_children("*", "OmniLight3D", true, false).size()
		check(lights > 0, "the restored %s is lit up in the world" % rid)
	check(crowd_fail.is_empty(), "restoration sites don't crowd other things %s" % str(crowd_fail))
	check(phys_fail.is_empty(), "restoration buildings don't overlap scenery %s" % str(phys_fail))
	# The shelter door: the pantry first, then the screen.
	gs.world["shelter_pantry_day"] = 0
	var bars2: int = inv.total_count("energy_bar")
	await interact(game, "restore_shelter")
	check(inv.total_count("energy_bar") == bars2 + 1 and game.ui.current_panel == null, "at the shelter door you collect the day's share")
	await interact(game, "restore_shelter")
	check(game.ui.current_panel != null and game.ui.current_panel.get_meta("panel_name", "") == "restore", "after that the door shows the restoration screen")
	await close_ui(game)
	gs.world["area"] = "home"
	game._apply_area()
	await get_tree().process_frame
	game.ui.open_panel("workshop_menu")
	await get_tree().process_frame
	var has_btn := false
	for b in game.ui.current_panel.find_children("*", "Button", true, false):
		if (b as Button).text.contains("City restoration"):
			has_btn = true
	check(has_btn, "the workshop menu has a City restoration button")
	await close_ui(game)
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame

# ======================================================================
# v0.10 skills, abilities and workshop automation
# ======================================================================

func _angle_gap(a: float, b: float) -> float:
	return absf(fposmod(a - b + 180.0, 360.0) - 180.0)

func test_auto() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var sm = A["SaveManager"]
	var rm = A["ResourceManager"]
	var wm = A["WorkshopManager"]
	sm.reset_all_for_new_game("Auto")
	# ---- skill data
	var ids := {}
	var ok := Skills.ORDER.size() == 6
	for sk in Skills.ORDER:
		if not gs.skills.has(sk) or not Skills.CATS.has(sk):
			ok = false
		var ab: Dictionary = Skills.CATS[sk]["abilities"]
		if not ab.has(2) or not ab.has(3):
			ok = false
		for lv in ab.keys():
			ids[String(ab[lv]["id"])] = true
	check(ok and ids.size() == 12, "six skill categories, each unlocking two different abilities (%d abilities)" % ids.size())
	check(Skills.ORDER == ["electronics", "rf", "power", "networking", "exploration", "repair"], "electronics, RF, power, networking, exploration, repair")
	var none := true
	for a in Skills.abilities():
		if Skills.has(String(a["id"])):
			none = false
	check(none and gs.skill_level("electronics") == 1, "a new game starts at level 1 with nothing unlocked")
	# ---- old names still work
	gs.add_xp("engineering", 50)
	gs.add_xp("communication", 30)
	check(int(gs.skills["electronics"]) == 50 and int(gs.skills["rf"]) == 30, "XP given under the old names goes to electronics and RF")
	gs.add_xp("power", 40)
	gs.add_xp("repair", 20)
	gs.add_xp("networking", 75)
	check(gs.skill_xp("engineering") == 110 and gs.skill_level("engineering") == 2, "the old engineering level is electronics + power + repair")
	check(gs.skill_xp("communication") == 105 and gs.skill_level("communication") == 2, "the old communication level is RF + networking")
	# ---- migration keeps every total
	var old := {"engineering": 257, "exploration": 40, "communication": 133}
	var mg: Dictionary = Skills.migrate(old)
	check(int(mg["electronics"]) + int(mg["power"]) + int(mg["repair"]) == 257 and int(mg["rf"]) + int(mg["networking"]) == 133 and int(mg["exploration"]) == 40, "splitting old XP keeps every total")
	check(int(mg["electronics"]) >= int(mg["power"]) and int(mg["rf"]) > int(mg["networking"]), "most of it goes to electronics and RF")
	# An old save: three skills in the file.
	sm.reset_all_for_new_game("Old")
	check(sm.save_game("3"), "save a game to turn into an old one")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(sm.slot_path("3")))
	var pl = JSON.parse_string(String(doc["payload"]))
	pl["game"]["skills"] = old
	for k in ["crew", "auto_hour", "auto_log", "auto_stats"]:
		pl["workshop"].erase(k)
	doc["payload"] = JSON.stringify(pl)
	doc["checksum"] = String(doc["payload"]).sha256_text()
	var f := FileAccess.open(sm.slot_path("3"), FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("3"), "a save from before 0.10 still loads")
	check(gs.skill_xp("engineering") == 257 and gs.skill_xp("communication") == 133 and gs.skill_xp("exploration") == 40, "its old skill totals come through unchanged")
	check(gs.skill_level("engineering") == 3 and gs.skill_level("communication") == 2 and inv.capacity() == inv.BASE_CAPACITY, "so do the levels that contracts, receivers and the backpack use")
	check(ContractManager.max_level() == 2, "contract levels are the same as before")
	check(wm.crew.is_empty() and wm.auto_log.is_empty(), "nobody is on a routine in an old save")
	# ---- abilities
	sm.reset_all_for_new_game("Abilities")
	check(not wm.can_sort(), "without the sorting bins you can't sort scrap")
	gs.add_xp("electronics", 200)
	check(Skills.has("auto_sort") and Skills.has("hand_sort") and wm.can_sort(), "Electronics 3: you can sort scrap by hand")
	inv.add("circuit_board_scrap", 2, false)
	check(wm.sort_scrap().size() == 3 and inv.total_count("circuit_board_scrap") == 0, "sorting by hand gives 3 parts for 2 scrap boards")
	rm.set_weather("fog")
	var slow: float = Travel.minutes_to("residential")
	rm.set_weather("clear")
	var fast: float = Travel.minutes_to("residential")
	gs.add_xp("exploration", 100)
	rm.set_weather("fog")
	check(slow > fast and Travel.minutes_to("residential") == fast, "Exploration 2: fog no longer slows you down")
	rm.set_weather("clear")
	check(not Skills.has("cache_sense"), "hidden stashes aren't marked yet")
	# Field repair and remote bypass.
	NetGrid.hub_installed = true
	gs.world["area"] = String(NetSites.site("market")["district"])
	for it in NetGrid.build_cost("market").keys():
		inv.add(String(it), int(NetGrid.build_cost("market")[it]) + 1, false)
	check(NetGrid.build("market")["ok"], "a repeater goes up for the repair tests")
	NetGrid.nodes["market"]["fault"] = "fuse"
	NetGrid.nodes["market"]["fault_known"] = true
	while inv.total_count("fuse_10a") > 0:
		inv.consume("fuse_10a", 1)
	while inv.total_count("mechanical_parts") > 0:
		inv.consume("mechanical_parts", 1)
	inv.add("mechanical_parts", 2, false)
	check(not NetGrid.repair("market")["ok"], "without a fuse the blown fuse can't be fixed yet")
	gs.add_xp("repair", 100)
	check(NetGrid.repair_cost("market") == NetGrid.FIELD_FIX_COST and NetGrid.repair("market")["ok"] and NetGrid.fault("market") == "" and inv.total_count("mechanical_parts") == 0, "Repair 2: a field fix with 2 mechanical parts")
	NetGrid.nodes["market"]["fault"] = "antenna"
	inv.add("mechanical_parts", 2, false)
	check(NetGrid.repair_cost("market") != NetGrid.FIELD_FIX_COST, "but not for an antenna knocked out of line")
	NetGrid.nodes["market"]["fault"] = "board"
	NetGrid.nodes["market"]["fault_known"] = true
	gs.world["area"] = "home"
	check(not NetGrid.remote_reset("market")["ok"], "a burnt relay driver needs a visit at first")
	gs.add_xp("networking", 200)
	check(NetGrid.remote_reset("market")["ok"] and NetGrid.fault("market") == "" and NetGrid.condition("market") >= NetGrid.RESET_CONDITION, "Networking 3: switch it to the spare driver from the workshop")
	NetGrid.nodes["market"]["fault"] = "board"
	check(not NetGrid.remote_reset("market")["ok"], "only once a day per node")
	NetGrid.nodes["market"]["fault"] = "fuse"
	NetGrid.nodes["market"]["reset_day"] = -1
	check(not NetGrid.remote_reset("market")["ok"], "and only for a burnt relay driver")
	NetGrid.nodes["market"]["fault"] = ""
	# RF: peak finder and close-in direction finding.
	QuestManager.start("s08_hunt_voice", false)
	inv.add("df_kit", 1, false)
	check(RfManager.is_on("fm_voice"), "a hunt transmitter is on the air")
	gs.world["area"] = "home"
	RfManager.set_band("fm")
	RfManager.set_freq(106.7)
	var rx := RfManager.scanner_rx()
	var pk: float = RfManager.peak_bearing(rx, 106.7)
	var app: float = RfManager.apparent_bearing("fm_voice", "home", rx["pos"], RfSources.source("fm_voice")["pos"])
	check(pk >= 0.0 and _angle_gap(pk, app) <= 6.0, "the peak finder points within a few degrees of the signal (%d° vs %d°)" % [int(pk), int(app)])
	check(not Skills.has("rf_peak"), "but the scanner only uses it from RF level 2")
	var res: Dictionary = _bearing_from("fm_voice", "residential")
	check(not res["ok"] and not RfManager.located("fm_voice"), "inside its own district the scanner still overloads at first")
	gs.add_xp("rf", 200)
	res = _bearing_from("fm_voice", "residential")
	check(res["ok"] and RfManager.located("fm_voice") and RfManager.sites_in("residential") == ["fm_voice"], "RF 3: walk the signal down to its building in one go")
	# ---- automation data
	ok = Automation.ORDER.size() == 5
	for id in Automation.ORDER:
		var t := Automation.task(String(id))
		if Skills.ability(String(t["ability"])).is_empty():
			ok = false
		for npc in t["crew"]:
			var c: CharacterData = d.character(String(npc))
			if c == null or not c.recruitable:
				ok = false
	check(ok, "five routines (charging, sorting, power, network, maintenance), each tied to an ability and to real recruits")
	sm.reset_all_for_new_game("Crew")
	check(Automation.unlocked_count() == 0 and Automation.blocker("charging").contains("Power systems level 2"), "routines start locked and say which skill they need")
	gs.add_xp("power", 100)
	check(Automation.blocker("charging").contains("charging station"), "then which equipment")
	wm.equipment.append("charging_station")
	check(Automation.unlocked("charging"), "with both, charging is unlocked")
	check(Automation.assign("charging", "asha") != "" and not Automation.active("charging"), "only someone who has joined you can be put on it")
	NpcManager.recruit("asha")
	NpcManager.recruit("tomas")
	check(Automation.assign("charging", "noor") != "", "and only someone suited to the job")
	check(Automation._name("leila") == "Leila" and Automation._name("asha") == "Asha", "people are called by their first names")
	check(Automation.assign("charging", "asha") == "" and Automation.active("charging") and wm.crew["charging"] == "asha", "Asha takes on battery charging")
	# Charging.
	rm.battery_wh = rm.battery_capacity() * 0.8
	rm.main_breaker = true
	inv.add("battery_9v_flat", 3, false)
	var wh0: float = rm.battery_wh
	var good0: int = inv.storage_count("battery_9v")
	check(Automation.run_hour(1) and inv.storage_count("battery_9v") == good0 + 1 and inv.total_count("battery_9v_flat") == 2 and absf(wh0 - rm.battery_wh - Automation.CHARGE_WH) < 0.01, "each hour one flat battery is charged into storage from the bank")
	check(wm.auto_log.size() > 0 and String(wm.auto_log[-1]["text"]).contains("Asha"), "the log says who did it")
	rm.battery_wh = rm.battery_capacity() * 0.4
	check(not Automation.run_hour(2) and inv.total_count("battery_9v_flat") == 2, "she leaves the bank alone below half charge")
	# Catching up after time passes, capped.
	rm.battery_wh = rm.battery_capacity()
	wm.auto_hour = Automation.hour_index() - 2
	Automation.tick()
	check(inv.total_count("battery_9v_flat") == 0 and wm.auto_hour == Automation.hour_index(), "hours that passed while you were busy are caught up")
	wm.auto_hour = Automation.hour_index() - 500
	inv.add("battery_9v_flat", 40, false)
	rm.battery_wh = rm.battery_capacity()
	var flat0: int = inv.total_count("battery_9v_flat")
	Automation.tick()
	check(flat0 - inv.total_count("battery_9v_flat") <= Automation.MAX_CATCHUP_HOURS, "a long sleep catches up at most a day")
	# Sorting, and one person one job.
	gs.add_xp("electronics", 100)
	wm.equipment.append("sorting_bins")
	check(Automation.assign("sorting", "asha") == "" and not Automation.active("charging") and Automation.active("sorting"), "moving Asha to sorting takes her off charging")
	inv.add("circuit_board_scrap", 4, false)
	var stored0: int = 0
	for k in Labs.SORT_YIELD.keys():
		stored0 += inv.storage_count(String(k))
	var xp_e: int = gs.skill_xp("electronics")
	check(not Automation.run_hour(1) and inv.total_count("circuit_board_scrap") == 4, "sorting runs every four hours, not every hour")
	Automation.run_hour(4)
	var stored1: int = 0
	for k in Labs.SORT_YIELD.keys():
		stored1 += inv.storage_count(String(k))
	check(inv.total_count("circuit_board_scrap") == 2 and stored1 == stored0 + 3, "a batch of scrap is sorted into storage")
	check(gs.skill_xp("electronics") == xp_e, "routines don't level up your own skills")
	# Power watch.
	check(Automation.shed_thresholds().is_empty(), "with no monitor and nobody watching, nothing sheds loads")
	gs.add_xp("power", 100)
	check(Automation.assign("power_watch", "tomas") == "" and Automation.shed_thresholds() == [Automation.WATCH_SHED_PCT, Automation.WATCH_RESTORE_PCT], "Tomas watches the power, without any energy monitor")
	rm.circuits["lights"] = true
	rm.circuits["labs"] = true
	rm.circuits["comms"] = true
	rm.battery_wh = rm.battery_capacity() * 0.25
	wm.energy_monitor_tick()
	check(wm.shed and not rm.circuits["lights"] and not rm.circuits["labs"] and rm.circuits["comms"], "below 30% lights and labs go off, the radio stays on")
	rm.battery_wh = rm.battery_capacity() * 0.55
	wm.energy_monitor_tick()
	check(not wm.shed and rm.circuits["lights"] and rm.circuits["labs"], "above 50% they come back")
	check(Automation.forecast_text().contains("%"), "a running battery forecast: " + Automation.forecast_text())
	# Network watch.
	NetGrid.hub_installed = true
	gs.world["area"] = String(NetSites.site("market")["district"])
	for it in NetGrid.build_cost("market").keys():
		inv.add(String(it), int(NetGrid.build_cost("market")[it]) + 1, false)
	NetGrid.build("market")
	gs.world["area"] = "home"
	gs.add_xp("networking", 100)
	NpcManager.recruit("noor")
	check(Automation.assign("net_watch", "noor") == "" and Automation.active("net_watch"), "Noor monitors the network")
	NetGrid.nodes["market"]["condition"] = 0.0
	NetGrid._step(55.0, 10.0)
	check(NetGrid.fault("market") != "" and NetGrid.fault_known("market"), "a fault is known the moment it happens")
	check(String(wm.auto_log[-1]["text"]).contains("Needs"), "and the log names the part it needs")
	# Maintenance.
	NetGrid.nodes["market"]["fault"] = ""
	NetGrid.nodes["market"]["condition"] = 50.0
	gs.add_xp("repair", 200)
	check(Automation.assign("maintenance", "tomas") == "" and not Automation.active("power_watch"), "Tomas moves to maintenance")
	check(Automation.most_worn() == "market", "the most worn node is next in line")
	while inv.total_count("mechanical_parts") > 0:
		inv.consume("mechanical_parts", 1)
	for k in NetGrid.service_cost().keys():
		while inv.total_count(String(k)) > 0:
			inv.consume(String(k), 1)
	Automation.run_hour(3)
	check(NetGrid.condition("market") == 50.0 and String(wm.auto_log[-1]["text"]).contains("no service parts"), "without parts he can only report it")
	for k in NetGrid.service_cost().keys():
		inv.add_to_storage(String(k), int(NetGrid.service_cost()[k]))
	check(not Automation.run_hour(5) and NetGrid.condition("market") == 50.0, "maintenance happens once a day, in the morning")
	check(Automation.run_hour(27) and NetGrid.condition("market") == 100.0 and int(wm.auto_stats.get("maintenance", 0)) == 1, "at 09:00 the node is serviced from storage")
	# ---- saves
	var crew0: Dictionary = wm.crew.duplicate()
	var log0: int = wm.auto_log.size()
	check(sm.save_game("3"), "save with a crew on routines")
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("3") and wm.crew == crew0 and wm.auto_log.size() == log0 and int(wm.auto_stats.get("maintenance", 0)) == 1, "who is on what, the log and the counts survive a reload")
	check(gs.skill_level("repair") == 3 and Skills.has("auto_maint"), "and so do the six skills")
	sm.delete_slot("3")
	# ---- in the world
	sm.reset_all_for_new_game("World")
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for ch in game.ui.root.get_children():
		if ch is ChapterCard:
			ch._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	await close_ui(game)
	game.ui.open_panel("workshop_menu")
	await get_tree().process_frame
	var crew_btn: Button = null
	for b in game.ui.current_panel.find_children("*", "Button", true, false):
		if (b as Button).text == "Crew and skills":
			crew_btn = b
	check(crew_btn != null, "the workshop menu has a Crew and skills button")
	crew_btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var cp = game.ui.current_panel
	check(cp != null and cp.get_meta("panel_name", "") == "crew", "it opens the crew screen")
	var small := 0
	for b in cp.find_children("*", "Button", true, false):
		if (b as Button).visible and (b as Button).size.y < 44.0:
			small += 1
	check(small == 0, "every button there is big enough to tap (%d too small)" % small)
	var texts := ""
	for l in cp.find_children("*", "Label", true, false):
		texts += (l as Label).text + "\n"
	check(texts.contains("Battery charging") and texts.contains("Locked") and texts.contains("Power systems level 2"), "routines show what unlocks them")
	cp.tab = "skills"
	cp._rebuild()
	await get_tree().process_frame
	texts = ""
	for l in cp.find_children("*", "Label", true, false):
		texts += (l as Label).text + "\n"
	check(texts.contains("RF engineering") and texts.contains("Repair and maintenance") and texts.contains("Level 2: Field repair"), "the skills tab lists all six with what each level unlocks")
	await close_ui(game)
	game.ui.open_panel("inventory")
	await get_tree().process_frame
	texts = ""
	for l in game.ui.current_panel.find_children("*", "Label", true, false):
		texts += (l as Label).text + "\n"
	check(texts.contains("Networking  Lv 1") and texts.contains("Power systems  Lv 1"), "the inventory screen shows the six skills")
	await close_ui(game)
	# Eye for hiding places.
	var dist := ""
	for id in d.districts.keys():
		if not d.district(id).cache.is_empty():
			dist = String(id)
			break
	gs.world["area"] = dist
	game._apply_area()
	await get_tree().process_frame
	await get_tree().process_frame
	var cid := Travel.cache_id(dist)
	var it = game.district.interactables[cid]
	check(not it.marker.visible, "a district's stash isn't marked at first")
	gs.add_xp("exploration", 200)
	await get_tree().process_frame
	check(it.marker.visible, "Exploration 3: the stash is marked as soon as you level up")
	gs.world["area"] = "home"
	game._apply_area()
	await get_tree().process_frame
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame

# ======================================================================
# Chapter 2: the encrypted transmission (v0.11, Milestone 8)
# ======================================================================

## Runs a dialogue by id, picking choices whose text contains each entry of
## `picks` in turn (otherwise the first choice that ends or goes nowhere).
func _drive(id: String, picks: Array = []) -> void:
	var dm = A["DialogueManager"]
	dm.reset()
	dm.start(id)
	var guard := 0
	while dm.is_active() and guard < 300:
		guard += 1
		var line: Dictionary = dm.current_line()
		if line.has("choices") and not line.get("_chosen", false):
			var vis: Array = dm.visible_choices(line)
			var pick := -1
			if not picks.is_empty():
				for i in vis.size():
					if not vis[i]["locked"] and String(vis[i]["choice"]["text"]).contains(String(picks[0])):
						pick = i
						break
				if pick >= 0:
					picks.pop_front()
			if pick < 0:
				for i in vis.size():
					if not vis[i]["locked"] and (String(vis[i]["choice"].get("goto", "")) == "" or vis[i]["choice"].get("end", false)):
						pick = i
						break
			if pick < 0:
				dm._finish()
			else:
				dm.choose(pick)
		else:
			dm.advance()

func _quiet() -> void:
	A["DialogueManager"].skip_all()
	A["DialogueManager"].reset()

func _panel_lines() -> int:
	var p = load("res://scripts/ui/transmission_panel.gd").new()
	get_tree().root.add_child(p)
	await get_tree().process_frame
	var n: int = p.body.get_child_count()
	p.queue_free()
	await get_tree().process_frame
	return n

func _has_journal(id: String) -> bool:
	for e in A["GameState"].journal:
		if String(e["id"]) == id:
			return true
	return false

func test_story() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var sm = A["SaveManager"]
	var qm = A["QuestManager"]
	var rm = A["ResourceManager"]
	sm.reset_all_for_new_game("Story")
	# ---- data, and Chapter 1 left alone
	var ok := true
	for id in Story.MISSIONS:
		var m = d.mission(id)
		if m == null or m.chapter != 2 or m.is_side or m.objectives.is_empty():
			ok = false
	check(ok, "four Chapter 2 missions exist, marked chapter 2")
	ok = d.character("warden") != null
	for dl in ["c2_intro", "c2_echoes_done", "c2_plaintext", "c2_view_mara", "c2_view_elena", "c2_view_leila", "c2_view_warden", "c2_decision"]:
		if d.dialogue(dl) == null:
			ok = false
	check(ok, "every Chapter 2 dialogue and the civil defence officer exist")
	var ch1_ok := true
	for id in ["m01_silence", "m02_dead_air", "m03_parts_run", "m04_receiver", "m05_voices", "m06_height", "m07_first_connection"]:
		var m = d.mission(id)
		if m == null or m.chapter != 1:
			ch1_ok = false
	var m7 = d.mission("m07_first_connection")
	var hc = d.dialogue("harbor_contact")
	check(ch1_ok and m7.next_missions.is_empty() and m7.objectives.size() == 5 and String(hc.lines[-2].get("flag", "")) == "chapter1_complete", "Chapter 1 missions and the Harbor ending are unchanged and don't chain into Chapter 2")
	check(Story.PLAINTEXT.to_upper() == Story.PLAINTEXT and Story.KEY == [7, 3, 1, 2], "the message is plain capitals and the key is the carrier's four numbers")
	# ---- gate
	check(not Story.available() and not Story.begin() and not qm.is_active("c2_01_echoes"), "Chapter 2 stays closed until Chapter 1 is complete")
	check(not Story.try_key([7, 3, 1, 2]) and not gs.has_flag("c2_decrypted"), "the key does nothing before the bursts are logged")
	gs.set_flag("chapter1_complete")
	check(Story.available() and Story.free_roam_text().contains("Chapter 2"), "after Chapter 1 the free roam line points to the optional Chapter 2")
	check(inv.total_count("df_kit") == 0, "a player who never met Sam has no field scanner")
	check(Story.begin() and qm.is_active("c2_01_echoes") and gs.chapter == 2 and inv.total_count("df_kit") == 1, "beginning Chapter 2 starts the first mission, moves to chapter 2 and hands over the field scanner")
	_quiet()
	check(not Story.available() and not Story.begin(), "it can only be begun once")
	var t = d.tech("power_electronics")
	check(t != null and t.chapter_lock <= gs.chapter, "chapter 2 research (power electronics and the like) opens up")
	check(await _panel_lines() >= 2, "the transmission screen shows status and the burst log")
	# ---- bursts
	RfManager.save_recording("carrier", 12.0, 104.3, "home")
	check(gs.has_flag("c2_burst_home") and gs.has_flag("c2_bursts_1") and Story.burst_count() == 1, "recording 104.3 logs the burst in that district")
	RfManager.save_recording("carrier", 14.0, 104.3, "home")
	RfManager.save_recording("fm_voice", 14.0, 106.7, "residential")
	check(Story.burst_count() == 1 and not gs.has_flag("c2_bursts_2"), "the same district twice, or another signal, doesn't count")
	RfManager.save_recording("carrier", 10.0, 104.3, "residential")
	check(gs.has_flag("c2_bursts_2") and qm.is_active("c2_01_echoes"), "a second district counts")
	RfManager.save_recording("carrier", 10.0, 104.3, "hospital")
	check(qm.is_completed("c2_01_echoes") and qm.is_active("c2_02_key"), "three districts complete Echoes in the Carrier and start The Key")
	_quiet()
	# ---- cipher
	var ct := Story.ciphertext()
	check(ct != Story.PLAINTEXT and ct.length() == Story.PLAINTEXT.length() and Story.decrypt(ct, Story.KEY) == Story.PLAINTEXT, "the bursts are the message shifted by the key, and the key undoes it")
	var punct_ok := true
	for i in ct.length():
		var c := Story.PLAINTEXT.unicode_at(i)
		if (c < 65 or c > 90) and ct.unicode_at(i) != c:
			punct_ok = false
	check(punct_ok, "spaces and full stops stay where they are")
	var one := Story.decrypt(ct, [7, 0, 0, 0])
	var right := 0
	var k := 0
	var first_ok := true
	for i in ct.length():
		var c := Story.PLAINTEXT.unicode_at(i)
		if c >= 65 and c <= 90:
			if k % 4 == 0 and one.unicode_at(i) != c:
				first_ok = false
			if one.unicode_at(i) == c:
				right += 1
			k += 1
	check(first_ok and right < k, "one right wheel fixes every fourth letter, so progress shows as you go")
	Story.set_wheel(0, 7)
	Story.set_wheel(1, 3)
	Story.set_wheel(2, 1)
	check(not Story.decrypted() and Story.wheels() == [7, 3, 1, 0], "three right wheels aren't enough")
	Story.set_wheel(3, 11)
	check(Story.wheels()[3] == 1 and not Story.decrypted(), "wheels wrap round 0 to 9")
	Story.set_wheel(3, 2)
	check(Story.decrypted() and qm.is_completed("c2_02_key") and qm.is_active("c2_03_voices") and _has_journal("c2_plaintext"), "7 3 1 2 decrypts it, notes it in the journal and starts Two Answers")
	check(Story.preview() == Story.PLAINTEXT, "the preview reads the whole message")
	_quiet()
	# ---- survivor groups
	check(not Story.reach("mara")["ok"], "Harbor can't be called without the radio link")
	NetworkManager.links["tower_harbor"] = {"established": true}
	check(Story.reach("mara")["ok"] and Story.can_talk("mara"), "with the Harbor link Mara can be called")
	gs.world["area"] = "home"
	check(not Story.reach("leila")["ok"] and String(Story.reach("leila")["how"]).contains("St. Agnes"), "St. Agnes is out of reach from home without a network node, and the screen says what would help")
	gs.world["area"] = "hospital"
	check(Story.reach("leila")["ok"] and String(Story.reach("leila")["how"]) == "In person", "travelling to the hospital lets you talk in person")
	gs.world["area"] = "home"
	check(not Story.can_decide() and not qm.is_active("c2_04_quorum"), "no decision before hearing both sides")
	var trust0 := int(gs.trust.get("mara", 0))
	_drive("c2_view_mara", ["You should know all of it"])
	check(gs.has_flag("c2_heard_relink") and Story.heard("mara") and String(NpcManager.decisions.get("harbor_told", "")) == "all" and int(gs.trust.get("mara", 0)) > trust0, "Mara wants the city relinked; telling her everything is remembered")
	check(qm.is_active("c2_03_voices") and not gs.has_flag("c2_heard_island"), "one side alone isn't enough")
	gs.world["area"] = "underground"
	check(Story.talk("warden"), "the civil defence desk can be visited")
	_drive("c2_view_warden")
	gs.world["area"] = "home"
	check(gs.has_flag("c2_heard_island") and qm.is_completed("c2_03_voices") and qm.is_active("c2_04_quorum") and _has_journal("c2_drill"), "the civil defence desk fears it; hearing both sides starts Quorum")
	check(Story.can_decide() and await _panel_lines() >= 5, "the decision opens, and the screen shows every section")
	# ---- save in the middle of Chapter 2
	check(sm.save_game("7"), "save during Chapter 2")
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("7"), "load it back")
	check(qm.is_active("c2_04_quorum") and gs.chapter == 2 and Story.decrypted() and Story.wheels() == [7, 3, 1, 2] and String(NpcManager.decisions.get("harbor_told", "")) == "all" and Story.burst_count() >= 3, "the mission, chapter, decrypted message, wheels, choices and burst log come back")
	_quiet()
	# ---- the decision
	_drive("c2_decision")
	check(Story.decision() == "" and qm.is_active("c2_04_quorum") and not Story.complete(), "'Not yet' leaves the decision open")
	_drive("c2_decision", ["Answer the sync", "Go back."])
	check(Story.decision() == "" and not Story.complete(), "the confirmation step lets you go back")
	_net_world_ready()
	gs.world["area"] = "home"
	_net_build("hub")
	_net_build("market")
	var cond0: float = NetGrid.condition("market")
	var feed0: float = NpcManager.street_feed_watts()
	var leila0 := int(gs.trust.get("leila", 0))
	_drive("c2_decision", ["Answer the sync", "Send SYNC."])
	check(Story.relinked() and Story.part1_complete() and not Story.complete() and qm.is_completed("c2_04_quorum") and gs.has_flag("decision_quorum_relink") and qm.is_active("c2_05_brownout"), "answering the sync relinks the city, closes part one and opens Brownout")
	check(absf(NetGrid.condition("market") - (cond0 - Story.SURGE_DAMAGE)) < 0.01, "with the substation still damaged every node takes the full surge (%.0f%% to %.0f%%)" % [cond0, NetGrid.condition("market")])
	check(absf(NpcManager.street_feed_watts() - feed0 - Story.RELINK_FEED_W) < 0.01, "the workshop gets %d W more from the city line" % int(Story.RELINK_FEED_W))
	check(int(gs.trust.get("leila", 0)) < leila0 and _has_journal("c2_outcome"), "St. Agnes trusts you less, and the journal records the outcome")
	check(not Story.choose("island")["ok"] and Story.relinked(), "the decision can only be made once")
	check(Story.free_roam_text().contains("part two") and Story.wear_mult() == 1.0, "free roam now points to part two")
	check(await _panel_lines() >= 1, "the screen shows the outcome")
	sm.save_game("7")
	sm.reset_all_for_new_game("Other")
	sm.load_game("7")
	check(Story.relinked() and Story.part1_complete() and qm.is_active("c2_05_brownout") and Story.feed_bonus_w() == Story.RELINK_FEED_W and gs.has_flag("c2_card_shown") == false, "the outcome survives a reload")
	_quiet()
	# ---- relink with the substation restored
	sm.reset_all_for_new_game("Prepared")
	gs.set_flag("chapter1_complete")
	gs.set_flag("restored_substation")
	_net_world_ready()
	_net_build("hub")
	_net_build("market")
	var c1: float = NetGrid.condition("market")
	var res: Dictionary = Story.choose("relink")
	check(res["ok"] and int(res["nodes_hit"]) == 1 and absf(NetGrid.condition("market") - (c1 - Story.SURGE_DAMAGE_PREPARED)) < 0.01, "a restored substation absorbs most of the surge")
	# ---- holding the city islanded
	sm.reset_all_for_new_game("Island")
	gs.set_flag("chapter1_complete")
	_net_world_ready()
	_net_build("hub")
	_net_build("market")
	rm.weather = "clear"
	var gm: float = gs.game_minutes
	NetGrid.nodes["market"]["condition"] = 100.0
	NetGrid._step(gm, 60.0)
	var drop_a: float = 100.0 - NetGrid.condition("market")
	var aid0: int = inv.total_count("first_aid")
	var elena0 := int(gs.trust.get("elena", 0))
	res = Story.choose("island")
	check(res["ok"] and Story.islanded() and inv.total_count("first_aid") == aid0 + 2 and inv.total_count("antibiotics") >= 1, "sending HOLD brings supplies from St. Agnes and the civil defence desk")
	NetGrid.nodes["market"]["condition"] = 100.0
	NetGrid._step(gm, 60.0)
	var drop_b: float = 100.0 - NetGrid.condition("market")
	check(drop_a > 0.0 and absf(drop_b - drop_a * Story.ISLAND_WEAR) < 0.001, "with the guard quiet the nodes wear more slowly (%.2f vs %.2f per hour)" % [drop_b, drop_a])
	check(Story.feed_bonus_w() == 0.0 and int(gs.trust.get("elena", 0)) < elena0 and NetGrid.condition("market") > 50.0, "no city power and a cooler Railyard, but no surge either")
	# ---- the network logs bursts for you
	sm.reset_all_for_new_game("Network")
	gs.set_flag("chapter1_complete")
	_net_world_ready()
	for id in NetSites.ORDER:
		_net_build(String(id))
	check(Story.burst_count() == 0, "before Chapter 2 the network logs nothing")
	Story.begin()
	_quiet()
	var by_net := 0
	for e in Story.burst_log():
		if String(e["how"]) == "network":
			by_net += 1
	check(by_net >= 3 and qm.is_completed("c2_01_echoes"), "connected settlement nodes log the bursts, %d districts at once" % by_net)
	gs.world["area"] = "home"
	check(Story.reach("leila")["ok"] and String(Story.reach("leila")["how"]).contains("network"), "St. Agnes can be reached over the network")
	_quiet()
	# ---- Sam offers it too
	sm.reset_all_for_new_game("Sam")
	gs.set_flag("chapter1_complete")
	var sd = d.dialogue("sam_crew")
	var offered := false
	for l in sd.lines:
		for c in l.get("choices", []):
			if String(c.get("goto", "")) == "c2" and Cond.check(c.get("if")):
				offered = true
	check(offered, "Sam brings up the bursts once Chapter 1 is done")
	_drive("sam_crew", ["something riding on the carrier"])
	_quiet()
	check(qm.is_active("c2_01_echoes") or qm.is_completed("c2_01_echoes"), "and talking to him begins Chapter 2")
	# ---- an old save
	sm.reset_all_for_new_game("Old")
	gs.set_flag("chapter1_complete")
	gs.world["c2_wheels"] = "garbage"
	check(Story.wheels() == [0, 0, 0, 0] and Story.decision() == "" and Story.available(), "a save from before Chapter 2 loads with Chapter 2 waiting, and bad wheel data is ignored")
	sm.delete_slot("7")
	gs.world["area"] = "home"

# ------------------------------------------------------------ v0.12

func test_supply() -> void:
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var sm = A["SaveManager"]
	var st = A["Settings"]
	var old_setting: int = st.supply_respawn
	st.supply_respawn = 2
	sm.reset_all_for_new_game("Supply")
	LootTables.init_world_state()
	check(Resupply.enabled() and Resupply.interval_hours() == 12.0, "supply respawn is on by default, every 12 in-game hours")
	var full: Dictionary = LootTables.contents("dumpster").duplicate()
	check(not full.is_empty() and Resupply.minutes_left("dumpster") < 0.0, "an untouched container has no timer")
	var c: Dictionary = LootTables.contents("dumpster")
	for k in c.keys().duplicate():
		inv.add_to_storage(String(k), int(c[k]))
		c.erase(k)
	check(LootTables.contents("dumpster").is_empty() and absf(Resupply.minutes_left("dumpster") - 720.0) < 0.01, "emptying it starts a 12 hour timer")
	check(LootTables.search_label("dumpster", "dumpster").contains("restocks in 12h"), "its label says when it restocks")
	gs.game_minutes += 11.0 * 60.0
	check(LootTables.contents("dumpster").is_empty(), "nothing comes back early")
	gs.game_minutes += 61.0
	var back: Dictionary = LootTables.contents("dumpster")
	check(not back.is_empty() and Resupply.refills() == 1, "after 12 hours it fills up again")
	var within := true
	var base := Resupply.base_items("dumpster")
	for k in back.keys():
		if base.has(k) and int(back[k]) > int(base[k]):
			within = false
		if not base.has(k) and not Resupply.BONUS_POOL.has(k):
			within = false
	check(within, "a refill never holds more than the original stock, plus at most one common component")
	check(Resupply.roll("dumpster", 1) == Resupply.roll("dumpster", 1) and not Resupply.roll("dumpster", 1).is_empty(), "refills are seeded, so the same save always gets the same items")
	gs.game_minutes += 24.0 * 60.0 * 5.0
	var again: Dictionary = LootTables.contents("dumpster")
	var not_piled := true
	for k in again.keys():
		if int(again[k]) > maxi(int(base.get(k, 0)), 1) + 1:
			not_piled = false
	check(not_piled, "being away for days brings one refill, not a pile")
	# rare containers and caches are slower; story items never come back
	var rare_id := ""
	for did in A["Data"].districts.keys():
		var dd = A["Data"].district(did)
		for cc in dd.containers:
			if bool(cc.get("rare", false)):
				rare_id = dd.container_id(cc["key"])
		if rare_id != "":
			break
	check(rare_id != "" and Resupply.interval_for(rare_id) == 24.0, "rare containers restock half as often")
	check(not Resupply.respawns("keycard_bunker") and not Resupply.respawns("df_kit") and Resupply.respawns("transistor_npn") and Resupply.respawns("copper_wire"), "keycards and finished devices never respawn, parts do")
	check(Resupply.base_items("car").is_empty() and not Resupply.tick("car", {}), "the wrecked car is salvaged once and never refills")
	# setting
	st.supply_respawn = 0
	var e2: Dictionary = LootTables.contents("rubble_1")
	for k in e2.keys().duplicate():
		e2.erase(k)
	gs.game_minutes += 48.0 * 60.0
	check(LootTables.contents("rubble_1").is_empty() and Resupply.label_suffix("rubble_1") == "", "with respawn off nothing comes back")
	st.supply_respawn = 3
	LootTables.contents("rubble_1")
	gs.game_minutes += 6.0 * 60.0 + 1.0
	check(not LootTables.contents("rubble_1").is_empty(), "Fast refills after 6 hours")
	st.supply_respawn = 2
	# supply over many builds: a full refill cycle of the street keeps parts coming
	var got := {}
	for cycle in 5:
		for id in LootTables.CONTAINERS.keys():
			var live: Dictionary = LootTables.contents(String(id))
			for k in live.keys().duplicate():
				got[k] = int(got.get(k, 0)) + int(live[k])
				live.erase(k)
			LootTables.contents(String(id))
		gs.game_minutes += 12.0 * 60.0 + 1.0
	check(int(got.get("copper_wire", 0)) >= 20 and int(got.get("circuit_board_scrap", 0)) >= 10, "five refill cycles on one street give %d copper wire and %d board scraps" % [int(got.get("copper_wire", 0)), int(got.get("circuit_board_scrap", 0))])
	# save and load keep the timers; an old save without them works
	var c3: Dictionary = LootTables.contents("van")
	for k in c3.keys().duplicate():
		c3.erase(k)
	LootTables.contents("van")
	var left: float = Resupply.minutes_left("van")
	check(sm.save_game("6"), "save with restock timers")
	sm.reset_all_for_new_game("Other")
	sm.load_game("6")
	check(absf(Resupply.minutes_left("van") - left) < 1.0 and LootTables.contents("van").is_empty(), "timers survive a reload")
	gs.world.erase("restock")
	check(Resupply.minutes_left("van") < 0.0 and LootTables.contents("van").is_empty() and Resupply.minutes_left("van") > 0.0, "a save from before 0.12 starts the timer the first time an empty container is looked at")
	# the settings screen offers the choice
	var sp = load("res://scripts/ui/settings_panel.gd").new()
	get_tree().root.add_child(sp)
	await get_tree().process_frame
	var found := false
	for n in sp.find_children("*", "Button", true, false):
		if String((n as Button).text).begins_with("Fast (6 h)"):
			found = true
	sp.queue_free()
	await get_tree().process_frame
	check(found, "Settings has a supply respawn choice")
	st.supply_respawn = old_setting

func _c2_to_decision(name: String) -> void:
	var sm = A["SaveManager"]
	var gs = A["GameState"]
	sm.reset_all_for_new_game(name)
	gs.set_flag("chapter1_complete")
	_net_world_ready()
	gs.world["area"] = "home"
	_net_build("hub")
	_net_build("market")
	Story.begin()
	_quiet()
	for a in ["home", "residential", "hospital"]:
		RfManager.save_recording("carrier", 12.0, 104.3, a)
	_quiet()
	for i in 4:
		Story.set_wheel(i, int(Story.KEY[i]))
	_quiet()
	gs.set_flag("c2_heard_relink")
	gs.set_flag("c2_heard_island")
	_quiet()

func test_story2() -> void:
	var d = A["Data"]
	var gs = A["GameState"]
	var inv = A["InventoryManager"]
	var sm = A["SaveManager"]
	var qm = A["QuestManager"]
	var ok := d.character("ines") != null
	for id in Story.PART2:
		var m = d.mission(id)
		if m == null or m.chapter != 2 or m.objectives.is_empty():
			ok = false
	for dl in ["c2_aftermath_relink", "c2_aftermath_island", "c2_leila_backup", "c2_warden_charger", "c2_mara_peace", "c2_five_intro", "c2_five_read", "c2_rivermouth"]:
		if d.dialogue(dl) == null:
			ok = false
	check(ok, "part two: four missions, eight conversations and the Rivermouth operator exist")
	# ---- the relink path
	_c2_to_decision("Relink")
	check(qm.is_active("c2_04_quorum") and Story.can_decide(), "set up at the decision")
	_drive("c2_decision", ["Answer the sync", "Send SYNC."])
	_quiet()
	check(Story.part1_complete() and not Story.complete() and qm.is_active("c2_05_brownout") and not qm.is_active("c2_05_holdout"), "SYNC opens Brownout, not Holding Out")
	check(not gs.has_flag("c2_nodes_ok") and Story.weak_nodes().has("market"), "the surge left the market node below 75%%")
	check(await _panel_lines() >= 5, "the transmission screen shows the aftermath")
	var t: Dictionary = Story.aftermath_task("c2_leila_backup")
	gs.world["area"] = "hospital"
	check(Story.can_talk_after(t), "St. Agnes can be visited about the backup battery")
	_drive("c2_leila_backup")
	check(not gs.has_flag("c2_backup_given"), "without a battery pack nothing is handed over")
	inv.add("li_battery_pack", 1)
	_drive("c2_leila_backup", ["Hand over"])
	check(gs.has_flag("c2_backup_given") and inv.total_count("li_battery_pack") == 0, "handing over the battery pack takes it")
	gs.world["area"] = "home"
	NetGrid.nodes["market"]["condition"] = 80.0
	NetGrid._status_changed()
	_quiet()
	check(gs.has_flag("c2_nodes_ok") and qm.is_completed("c2_05_brownout") and qm.is_active("c2_06_node_five"), "repairing the nodes finishes Brownout and starts Node Five")
	_quiet()
	# ---- node five
	check(not Story.can_decrypt5() and not Story.try_key5([0, 3, 1, 2]), "the new message can't be read before it's recorded")
	RfManager.save_recording("carrier", 12.0, 104.3, "home")
	check(gs.has_flag("c2_burst5") and Story.can_decrypt5(), "recording 104.3 catches the burst from the east")
	check(Story.decrypt(Story.ciphertext5(), Story.KEY5) == Story.plaintext5() and Story.plaintext5().contains("SYNC"), "node five's message answers the SYNC you sent")
	Story.set_wheel5(0, 7)
	Story.set_wheel5(1, 3)
	Story.set_wheel5(2, 1)
	Story.set_wheel5(3, 2)
	check(not Story.decrypted5(), "the old key 7 3 1 2 doesn't open the new message")
	Story.set_wheel5(0, 0)
	check(Story.decrypted5() and qm.is_completed("c2_06_node_five") and qm.is_active("c2_07_east") and _has_journal("c2_node_five"), "0 3 1 2, the minute it went dark, reads it and starts Carrier East")
	_quiet()
	# ---- carrier east
	gs.set_flag("tower_repaired")
	gs.set_flag("yagi_mounted")
	NetworkManager.set_tower_config("antenna", "yagi")
	NetworkManager.set_tower_config("bearing_deg", 0.0)
	check(not Story.aimed_east() and Story.east_blocker().contains("east"), "pointing north doesn't count")
	NetworkManager.set_tower_config("bearing_deg", 90.0)
	check(Story.aimed_east() and gs.has_flag("c2_aimed_east"), "aiming the Yagi east ticks the objective")
	gs.game_minutes = 6.0 * 60.0
	check(not Story.dawn() and Story.east_blocker().contains("dawn") and not Story.send_east(), "at noon it has to wait for dawn")
	gs.game_minutes = 23.0 * 60.0 + 30.0
	check(Story.dawn() and Story.hour_now() == 5, "05:30 on the next day is dawn")
	check(await _panel_lines() >= 5, "the screen shows the carrier east card")
	check(Story.send_east() and qm.is_completed("c2_07_east"), "sending at dawn completes Carrier East")
	_drive("c2_rivermouth", ["share everything"])
	_quiet()
	check(Story.complete() and gs.has_flag("decision_rivermouth_share") and int(gs.trust.get("ines", 0)) >= 10 and _has_journal("c2_rivermouth"), "Rivermouth answers and Chapter 2 is complete")
	check(Story.free_roam_text().contains("Rivermouth"), "free roam mentions Rivermouth")
	# ---- the morning parcel
	var day_h: int = Automation.hour_index()
	while posmod(day_h + 6, 24) != Story.PARCEL_HOUR:
		day_h += 1
	var before := 0
	for k in Story.PARCEL_COMMON + Story.PARCEL_RARE:
		before += inv.storage_count(String(k)) if inv.has_method("storage_count") else inv.total_count(String(k))
	check(Story.hourly(day_h) and not Story.hourly(day_h), "at 07:00 one parcel arrives, once a day")
	var after := 0
	for k in Story.PARCEL_COMMON + Story.PARCEL_RARE:
		after += inv.storage_count(String(k)) if inv.has_method("storage_count") else inv.total_count(String(k))
	check(after >= before + 4, "the parcel holds at least four parts (%d)" % (after - before))
	check(not Story.hourly(day_h + 1) and Story.hourly(day_h + 24), "nothing at 08:00, another parcel the next morning")
	check(Story.parcel(3) == Story.parcel(3), "each day's parcel is fixed by the day")
	sm.save_game("6")
	sm.reset_all_for_new_game("Other")
	sm.load_game("6")
	check(Story.complete() and qm.is_completed("c2_07_east") and not qm.is_active("c2_05_brownout"), "a finished Chapter 2 reloads as finished")
	_quiet()
	# ---- the island path
	_c2_to_decision("Island")
	_drive("c2_decision", ["Send HOLD", "Send HOLD."])
	_quiet()
	check(qm.is_active("c2_05_holdout") and not qm.is_active("c2_05_brownout") and Story.aftermath().size() == 2, "HOLD opens Holding Out with two tasks")
	var wt: Dictionary = Story.aftermath_task("c2_warden_charger")
	gs.world["area"] = "home"
	check(not Story.can_talk_after(wt), "the civil defence desk is out of reach from home")
	gs.world["area"] = "underground"
	inv.add("solar_cell", 2)
	inv.add("copper_wire", 2)
	inv.add("battery_9v", 1)
	_drive("c2_warden_charger", ["Build it"])
	check(gs.has_flag("c2_charger_given"), "the solar charger goes to the civil defence desk")
	gs.world["area"] = "home"
	NetworkManager.links["tower_harbor"] = {"established": true}
	var mt: Dictionary = Story.aftermath_task("c2_mara_peace")
	check(Story.can_talk_after(mt), "Harbor answers over the radio link")
	inv.add("water_bottle", 2)
	inv.add("first_aid", 1)
	_drive("c2_mara_peace", ["Send a first aid kit"])
	_quiet()
	check(gs.has_flag("c2_peace_sent") and qm.is_completed("c2_05_holdout") and qm.is_active("c2_06_node_five"), "the peace offering finishes Holding Out and starts Node Five")
	check(Story.plaintext5().contains("HOLD"), "node five answers the HOLD you sent")
	_quiet()
	# ---- a save from 0.11 that finished at the decision
	_c2_to_decision("Old11")
	Story.choose("relink")
	_quiet()
	# Make it look like 0.11: chapter2_complete set, no part two mission.
	qm.active.erase("c2_05_brownout")
	gs.flags.erase("c2_part1_complete")
	gs.set_flag("chapter2_complete")
	gs.set_flag("c2_card_shown")
	sm.save_game("6")
	sm.reset_all_for_new_game("Other")
	sm.load_game("6")
	_quiet()
	check(not Story.complete() and Story.part1_complete() and qm.is_active("c2_05_brownout"), "a 0.11 save that ended at the decision gets part two")
	check(Story.free_roam_text().contains("part two"), "and the HUD points to it")

# ------------------------------------------------------------ 0.12.1 dialogue walk

## Game states the walk plays every conversation in: a new game, the end of
## Chapter 1 with full bags and trust, and both Chapter 2 decisions.
func _walk_state(kind: String) -> void:
	var gs = A["GameState"]
	var sm = A["SaveManager"]
	var inv = A["InventoryManager"]
	if kind == "new":
		sm.reset_all_for_new_game("Walk")
		return
	if kind == "relink" or kind == "island":
		_c2_to_decision("Walk")
		Story.choose(kind)
		_quiet()
	else:
		sm.reset_all_for_new_game("Walk")
		gs.set_flag("chapter1_complete")
	var dir := DirAccess.open("res://data/items")
	for f in dir.get_files():
		if f.ends_with(".tres"):
			inv.add_to_storage(f.get_basename(), 20)
			inv.add(f.get_basename(), 5)
	for c in ["mara", "bill", "sam", "elena", "leila", "warden", "ines", "reyes"]:
		gs.trust[c] = 90

## Plays one conversation, taking the choices in path in order (and the
## first open one after that). Returns the choice points it met beyond path
## as [count of open choices], and the blank lines it showed.
func _walk_once(id: String, path: Array) -> Dictionary:
	var dm = A["DialogueManager"]
	var blanks: Array = []
	var branch: Array = []
	var seen := func(line: Dictionary, d):
		var t := String(line.get("text", "")).strip_edges()
		if t == "" and dm.visible_choices(line).is_empty():
			blanks.append("%s: %s" % [d.id, str(line)])
	dm.line_shown.connect(seen)
	dm.start(id)
	var step := 0
	var k := 0
	while dm.current != null and step < 300:
		step += 1
		var line: Dictionary = dm.current_line()
		if line.has("choices") and not line.get("_chosen", false):
			var vis: Array = dm.visible_choices(line)
			var open: Array = []
			for i in vis.size():
				if not vis[i]["locked"]:
					open.append(i)
			if open.is_empty():
				blanks.append("%s: no open choice %s" % [dm.current.id, str(line)])
				break
			var pick: int = open[0]
			if k < path.size():
				pick = open[mini(int(path[k]), open.size() - 1)]
			else:
				branch.append(open.size())
			k += 1
			dm.choose(pick)
		else:
			dm.advance()
	dm.line_shown.disconnect(seen)
	dm.reset()
	return {"blanks": blanks, "branch": branch}

func test_dialogue_walk():
	var dm = A["DialogueManager"]
	var ids: Array = []
	var dir := DirAccess.open("res://data/dialogues")
	for f in dir.get_files():
		if f.ends_with(".tres"):
			ids.append(f.get_basename())
	ids.sort()
	var blanks: Array = []
	var runs := 0
	for kind in ["new", "ch1", "relink", "island"]:
		for id in ids:
			# Breadth first over choice paths, a few levels deep.
			var queue: Array = [[]]
			var tried := 0
			while not queue.is_empty() and tried < 60:
				var path: Array = queue.pop_front()
				tried += 1
				_walk_state(kind)
				var r := _walk_once(id, path)
				runs += 1
				for b in r["blanks"]:
					if not blanks.has(b):
						blanks.append(b)
				# Branch at every later choice point the run went through.
				for j in r["branch"].size():
					if path.size() + j >= 5:
						break
					for i in range(1, int(r["branch"][j])):
						var p2: Array = path.duplicate()
						for z in j:
							p2.append(0)
						p2.append(i)
						queue.append(p2)
	for b in blanks:
		print("    blank: ", b)
	check(runs > ids.size() * 4, "every conversation was played in four game states, down each branch (%d runs)" % runs)
	check(blanks.is_empty(), "no conversation shows an empty box (%d found)" % blanks.size())
	# Runtime-built scenes (notes, transmitter finds) never show an empty box either.
	var dd := DialogueData.new()
	dd.id = "note_walk"
	dd.lines = [{"speaker": "narrator", "text": ""}, {"speaker": "narrator", "text": "Body"}]
	var shown: Array = []
	var f := func(line: Dictionary, _d): shown.append(String(line.get("text", "")))
	dm.line_shown.connect(f)
	dm.start_data(dd)
	dm.skip_all()
	dm.line_shown.disconnect(f)
	dm.reset()
	check(not shown.has(""), "a line with no words is skipped rather than shown empty")
	await _dialogue_box_checks()

## The real conversation box at a phone-sized width: long replies wrap inside
## buttons of a sensible height and every button shows its words.
func _dialogue_box_checks() -> void:
	var dm = A["DialogueManager"]
	A["SaveManager"].reset_all_for_new_game("Box")
	var box := DialogueBox.new()
	box.size = Vector2(900, 400)
	get_tree().root.add_child(box)
	await get_tree().process_frame
	dm.start("harbor_contact")
	await get_tree().process_frame
	dm.advance()
	for i in 4:
		await get_tree().process_frame
	var buttons: Array = box.choices_box.get_children()
	var ok := buttons.size() == 2 and box.visible
	var tallest := 0.0
	for b in buttons:
		var w: Label = b.get_node_or_null("Words")
		if w == null or w.text.strip_edges() == "" or not w.visible:
			ok = false
		tallest = maxf(tallest, b.size.y)
	check(ok, "the Harbor call shows both replies with their words")
	check(tallest > 0.0 and tallest < 140.0, "a long reply wraps in a button of normal height (%.0f px), not a tall empty box" % tallest)
	check(box.card.size.y < 400.0, "the conversation box stays on screen (%.0f px tall)" % box.card.size.y)
	dm.choose(0)
	await get_tree().process_frame
	check(box.choices_box.get_child_count() == 0 and box._full != "", "after a reply the next line has words")
	dm.reset()
	await get_tree().process_frame
	check(not box.visible, "a dropped conversation (new game or load) hides the box")
	box.queue_free()
	await get_tree().process_frame
