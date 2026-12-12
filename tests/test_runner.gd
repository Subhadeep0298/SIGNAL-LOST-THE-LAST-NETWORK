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
	print("\nRESULT: %d passed, %d failed" % [passed, failed])
	finished.emit(1 if failed > 0 else 0)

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
