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
	print("== Electronics models and DC solver")
	test_electronics()
	print("== Signal simulator")
	test_signal()
	print("== RF receiver and propagation models")
	test_rf()
	print("== Save system")
	test_save()
	print("== Full Chapter 1 playthrough")
	await test_playthrough()
	print("== Camera and touch controls")
	test_camera_math()
	await test_controls()
	print("== Android lifecycle (back button, background, resume)")
	await test_android_lifecycle()
	print("== Performance features")
	await test_performance()
	print("== Mobile UI layout (16:9, 19.5:9, 20:9 x notch insets x UI scale)")
	await test_ui_layout()
	print("== Architecture boundaries")
	test_architecture()
	print("== Asset pipeline")
	test_assets()
	print("\nRESULT: %d passed, %d failed" % [passed, failed])
	finished.emit(1 if failed > 0 else 0)

func test_data() -> void:
	var d = A["Data"]
	check(d.items.size() >= 35, "items loaded (%d)" % d.items.size())
	check(d.blueprints.size() == 3, "3 blueprints loaded")
	check(d.missions.size() == 9, "9 missions loaded")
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
	check(m["value"] != null and m["value"] > 1.95 and m["value"] < 2.1, "multimeter reads about 2.0 V across the LED (%s)" % m["text"])
	var w2: Array = asm["wires"].duplicate()
	w2.pop_back()
	r = CircuitBuilder.evaluate(bp, asm["placements"], w2)
	check(not r["ok"] and r["faults"][0]["kind"] == "open", "missing return wire -> open-circuit diagnosis")
	check(r["symptoms"].size() > 0, "open circuit explains the symptom: %s" % (r["symptoms"][0] if r["symptoms"].size() else ""))
	var p_noled: Dictionary = asm["placements"].duplicate(true)
	p_noled.erase("D1")
	m = CircuitBuilder.measure(bp, p_noled, w2, "D1.k", "B1.-")
	check(m["value"] == null, "multimeter shows OL on a floating node (%s)" % m["text"])
	m = CircuitBuilder.measure(bp, asm["placements"], w2, "D1.k", "B1.-")
	check(m["value"] != null and m["value"] > 6.0 and m["value"] < 8.5, "open return: the meter's 10 MΩ input pulls µA through the LED, a ghost reading (%s)" % m["text"])
	m = CircuitBuilder.measure(bp, asm["placements"], w2, "D1.a", "B1.-")
	check(m["value"] != null and absf(m["value"] - 9.0) < 0.05, "open loop: no current, so the LED anode sits at the full 9 V (%s)" % m["text"])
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

func test_electronics() -> void:
	var DM = DeviceModels
	# Resistors
	check(near(DM.ohm_current(9.0, 220.0), 0.040909, 1e-5) and near(DM.series([100.0, 220.0]), 320.0) and near(DM.parallel([220.0, 220.0]), 110.0) and near(DM.divider(9.0, 10000.0, 10000.0), 4.5), "Ohm's law, series, parallel and divider")
	# Capacitors: one time constant = 63.2 %, discharge to 36.8 %
	var tau: float = DM.rc_tau(10000.0, 100e-9)
	check(near(tau, 1e-3, 1e-9), "RC time constant 10 k x 100 nF = 1 ms")
	check(near(DM.rc_voltage(0.0, 9.0, tau, tau), 9.0 * 0.632121, 1e-4) and near(DM.rc_voltage(9.0, 0.0, tau, tau), 9.0 * 0.367879, 1e-4), "capacitor charges to 63.2 % and discharges to 36.8 % in one tau")
	check(near(DM.rc_time_to(0.0, 9.0, 4.5, tau), tau * log(2.0), 1e-9) and near(DM.cap_energy(100e-9, 9.0), 4.05e-6, 1e-10) and near(DM.rc_current(0.0, 9.0, 10000.0, tau, 0.0), 9e-4, 1e-9), "RC half-charge time, energy and inrush current")
	# Transient solver against the analytic curve
	var c := DCSolver.new_circuit(3)
	DCSolver.add(c, "B1", "V", {"+": 1, "-": 0}, {"v": 9.0, "r": 1e-3})
	DCSolver.add(c, "R1", "R", {"a": 1, "b": 2}, {"r": 10000.0})
	DCSolver.add(c, "C1", "C", {"a": 2, "b": 0}, {"c": 100e-9})
	var tr := DCSolver.transient(c, 1e-5, 300)
	var worst := 0.0
	for k in [49, 99, 199, 299]:
		var t: float = tr[k]["t"]
		worst = maxf(worst, absf(tr[k]["v"][2] - DM.rc_voltage(0.0, 9.0, tau, t)))
	check(worst < 0.05, "transient RC charge matches 9(1 - e^-t/tau) within 50 mV (worst %.3f V)" % worst)
	var c2 := DCSolver.new_circuit(2)
	DCSolver.add(c2, "R1", "R", {"a": 1, "b": 0}, {"r": 10000.0})
	DCSolver.add(c2, "C1", "C", {"a": 1, "b": 0}, {"c": 100e-9})
	var td := DCSolver.transient(c2, 1e-5, 100, {"C1": 9.0})
	check(absf(td[99]["v"][1] - DM.rc_voltage(9.0, 0.0, tau, 1e-3)) < 0.05, "transient RC discharge from 9 V (%.2f V after 1 ms)" % td[99]["v"][1])
	# Diodes
	var led: Dictionary = DM.model("led_red")
	var ge: Dictionary = DM.model("diode_germanium")
	check(near(DM.diode_voltage(0.02, led["is"], led["n"]), 2.0, 0.01), "LED model: 2.0 V at 20 mA")
	check(near(DM.diode_voltage(0.001, ge["is"], ge["n"]), 0.30, 0.01), "germanium model: 0.3 V at 1 mA")
	var ds: Dictionary = DM.diode_series(9.0, 220.0, led["is"], led["n"])
	check(near(ds["i"] * 220.0 + ds["vd"], 9.0, 1e-4) and ds["i"] > 0.031 and ds["i"] < 0.033, "LED + 220 ohm from 9 V: %.1f mA" % (ds["i"] * 1000.0))
	check(DM.diode_current(-5.0, led["is"], led["n"]) < 0.0 and absf(DM.diode_current(-5.0, led["is"], led["n"])) < 1e-12, "reverse-biased diode passes only leakage")
	# Transistor switching (hand formula and solver agree on the region)
	check(DM.bjt_switch(0.0, 10000.0, 9.0, 1000.0, 150.0)["region"] == "cutoff" and DM.bjt_switch(5.0, 10000.0, 9.0, 1000.0, 150.0)["region"] == "saturation" and DM.bjt_switch(5.0, 1e6, 9.0, 1000.0, 150.0)["region"] == "active", "BJT switch: cutoff, saturation and active regions")
	var q: Dictionary = DM.model("transistor_npn")
	var res_by_rb := {}
	for rb in [10000.0, 1e6]:
		for vin in [0.0, 5.0]:
			var cq := DCSolver.new_circuit(5)
			DCSolver.add(cq, "VCC", "V", {"+": 1, "-": 0}, {"v": 9.0, "r": 0.01})
			DCSolver.add(cq, "VIN", "V", {"+": 2, "-": 0}, {"v": vin, "r": 0.01})
			DCSolver.add(cq, "RB", "R", {"a": 2, "b": 3}, {"r": rb})
			DCSolver.add(cq, "RC", "R", {"a": 1, "b": 4}, {"r": 1000.0})
			DCSolver.add(cq, "Q1", "Q", {"c": 4, "b": 3, "e": 0}, q)
			var r := DCSolver.solve(cq)
			res_by_rb["%d_%d" % [int(rb), int(vin)]] = [r["converged"], r["v"][3], r["v"][4], r["currents"]["Q1"]["c"]]
	var sat: Array = res_by_rb["10000_5"]
	var act: Array = res_by_rb["1000000_5"]
	var off: Array = res_by_rb["10000_0"]
	check(sat[0] and act[0] and off[0], "transistor circuits converge")
	check(sat[2] < 0.3 and DM.bjt_region(sat[1], sat[1] - sat[2]) == "saturation", "solver: 10 k base drive saturates Q1 (Vce %.2f V)" % sat[2])
	check(act[3] > 0.4e-3 and act[3] < 1.0e-3 and act[2] > 7.5 and DM.bjt_region(act[1], act[1] - act[2]) == "active", "solver: 1 M base drive leaves Q1 active (Ic %.2f mA, Vce %.2f V)" % [act[3] * 1000.0, act[2]])
	check(absf(off[3]) < 1e-6 and off[2] > 8.99, "solver: no base drive, Q1 off (Vce %.2f V)" % off[2])
	# Bench boards through the solver
	var bp = A["Data"].blueprint("led_tester")
	var asm := correct_assembly(bp)
	var i_led: Dictionary = CircuitBuilder.measure_current(bp, asm["placements"], asm["wires"], "D1")
	check(i_led["value"] != null and absf(i_led["value"] - ds["i"]) < 0.0005, "ammeter: LED current %s matches the hand calculation" % i_led["text"])
	var p2: Dictionary = asm["placements"].duplicate(true)
	p2["D1"]["flipped"] = true
	var i_rev: Dictionary = CircuitBuilder.measure_current(bp, p2, asm["wires"], "D1")
	var v_rev: Dictionary = CircuitBuilder.measure(bp, p2, asm["wires"], "D1.a", "D1.k")
	check(absf(i_rev["value"]) < 1e-9 and v_rev["value"] != null and v_rev["value"] > 8.9, "reversed LED: no current, full supply across it (%s)" % v_rev["text"])
	var p3: Dictionary = asm["placements"].duplicate(true)
	p3["R1"]["item"] = "capacitor_ceramic"
	check(absf(CircuitBuilder.measure_current(bp, p3, asm["wires"], "D1")["value"]) < 1e-9, "capacitor in the resistor slot blocks DC: LED current 0")
	var rep: Array = CircuitBuilder.test_report(bp, asm["placements"], asm["wires"])
	check(rep.size() >= 4 and "31." in rep[2] and "mA" in rep[2], "LED tester report uses solved values: %s" % rep[2])
	var fm = A["Data"].blueprint("fm_receiver")
	var fa := correct_assembly(fm)
	var t0 := Time.get_ticks_usec()
	var op: Dictionary = CircuitBuilder.operating_point(fm, fa["placements"], fa["wires"])
	var us := Time.get_ticks_usec() - t0
	var vbe: float = DCSolver.measure_voltage(op["circuit"], op, "Q1.b", "Q1.e")["value"]
	check(op["converged"] and op["iterations"] < 60 and vbe > 0.6 and vbe < 0.85, "FM receiver bias point solves (Vbe %.2f V, %d iterations, %d us)" % [vbe, op["iterations"], us])
	check(us < 20000, "solver is fast enough for every probe tap (%d us)" % us)
	check(CircuitBuilder.measure(fm, fa["placements"], fa["wires"], "D1.k", "B1.-")["value"] != null, "receiver detector node reads a voltage (DC path through the diode)")
	var yagi = A["Data"].blueprint("yagi_antenna")
	var ya := correct_assembly(yagi)
	check(CircuitBuilder.measure(yagi, ya["placements"], ya["wires"], "DRV.a", "FEED.core")["value"] != null, "boards without a battery keep the nominal multimeter")

func test_rf() -> void:
	var nm = A["NetworkManager"]
	var RF = RFMath
	check(near(RF.selectivity_db(0.1, 25000.0), 6.0) and near(RF.bandwidth_noise_db(25000.0), 0.0) and near(RF.occupancy_loss_db(16000.0, 25000.0), 0.0), "default 25 kHz receiver reproduces the original tuning curve")
	check(RF.selectivity_db(0.1, 200000.0) < 1.0 and near(RF.bandwidth_noise_db(200000.0), 9.03, 0.01), "wide filter: forgiving tuning, +9 dB noise")
	check(near(RF.occupancy_loss_db(16000.0, 12500.0), 1.07, 0.01), "narrow filter clips a 16 kHz voice signal by about 1 dB")
	var sigs := [{"id": "a", "freq": 98.6, "snr": 15.0, "pr": -100.0}, {"id": "b", "freq": 91.5, "snr": 8.0, "pr": -105.0}]
	var old_eff := 15.0 - pow(0.1 / 0.1, 2.0) * 6.0
	check(near(RF.reception(sigs, 98.5, 25000.0)["eff"], old_eff, 1e-6), "reception matches the original radio formula at the default bandwidth")
	check(RF.reception(sigs, 95.0, 25000.0).is_empty(), "nothing between stations: static")
	var crowded := [{"id": "a", "freq": 98.6, "snr": 15.0}, {"id": "x", "freq": 98.7, "snr": 15.0}]
	var rc: Dictionary = RF.reception(crowded, 98.6, 200000.0)
	var rn: Dictionary = RF.reception(crowded, 98.6, 12500.0)
	check(rc["interferers"].has("x") and rc["eff"] < rc["snr_only"] - 3.0, "wide filter lets the adjacent station in: SINR %.1f vs SNR %.1f" % [rc["eff"], rc["snr_only"]])
	check(rn["eff"] > rc["eff"], "narrow filter rejects the adjacent station (SINR %.1f vs %.1f)" % [rn["eff"], rc["eff"]])
	check(near(RF.scan(sigs, 92.0, 1), 98.6) and near(RF.scan(sigs, 98.6, 1), 91.5) and near(RF.scan(sigs, 98.6, -1), 91.5) and near(RF.scan(sigs, 91.5, -1), 98.6), "scan steps up and down to the next peak and wraps around the band")
	check(RF.scan([{"id": "w", "freq": 100.0, "snr": -20.0}], 92.0, 1) < 0.0, "scan skips signals below the squelch")
	check(near(RF.polarization_loss_db(0.0, 0.0), 0.0) and near(RF.polarization_loss_db(0.0, 45.0), 3.01, 0.01) and near(RF.polarization_loss_db(0.0, 90.0), 20.0), "polarisation: 0 / 3 / 20 dB at 0 / 45 / 90 degrees")
	check(near(RF.gamma_p(1.0, 0.5), 1.0 - exp(-0.5), 1e-9) and near(RF.lgamma(5.0), log(24.0), 1e-9), "incomplete gamma and log-gamma are correct")
	var ray := RF.outage_probability(20.0, 10.0, -INF)
	var ric := RF.outage_probability(20.0, 10.0, 6.0)
	check(near(ray, 1.0 - exp(-0.1), 1e-6) and ric < ray and RF.outage_probability(40.0, 10.0, -INF) < 0.002, "fading outage: Rayleigh %.1f %%, Rician K=6 %.1f %%" % [ray * 100.0, ric * 100.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var acc := 0.0
	for k in 4000:
		acc += RF.db_to_lin(RF.fade_sample_db(-INF, rng))
	check(absf(acc / 4000.0 - 1.0) < 0.1, "fading samples keep the mean power (%.2f)" % (acc / 4000.0))
	# Link budget: polarisation and fading reach the game, tuning unchanged.
	A["SaveManager"].reset_all_for_new_game("Test")
	A["ResourceManager"].weather = "clear"
	A["GameState"].flags = {"tower_repaired": true, "yagi_mounted": true}
	A["ResourceManager"].battery_wh = 1000.0
	A["ResourceManager"].main_breaker = true
	A["ResourceManager"].circuits["tower"] = true
	nm._cache.clear()
	var v: Dictionary = nm.analyze_link("harbor")
	nm.set_tower_config("polarization", "horizontal")
	var h: Dictionary = nm.analyze_link("harbor")
	check(near(v["up"]["snr"] - h["up"]["snr"], 20.0, 0.01) and near(h["up"]["pol_db"], 20.0), "horizontal tower antenna loses 20 dB to vertical Harbor")
	check(v.has("outage") and v["outage"] >= 0.0 and v["outage"] <= 1.0 and v["down"].has("fading"), "link analysis reports fading and outage (%s, %.1f %%)" % [v["down"]["fading"], v["outage"] * 100.0])
	nm.set_tower_config("polarization", "sideways")
	check(nm.tower_config["polarization"] == "horizontal", "invalid polarisation is ignored")
	nm.load_save_data({"tower": {"antenna": "omni", "bearing_deg": 0.0, "power_w": 2.0, "height": 15.0}, "links": {}})
	check(nm.tower_config["polarization"] == "vertical", "0.2 saves without polarisation load as vertical")
	var rs: Array = nm.radio_signals()
	check(not rs.is_empty() and rs[0].has("bw_hz") and rs[0].has("k_db"), "radio signals carry bandwidth and fading class")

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

const AUTOLOAD_ORDER := ["EventBus", "Data", "Settings", "AudioManager", "GameState", "InventoryManager", "ResourceManager", "ResearchManager", "WorkshopManager", "SignalSimulator", "NetworkManager", "QuestManager", "DialogueManager", "SaveManager", "UIManager"]

## Code of a script without comments and string literals, for dependency
## checks.
func _code(path: String) -> String:
	var strings := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var t := strings.sub(line, "\"\"", true)
		var hash := t.find("#")
		if hash >= 0:
			t = t.substr(0, hash)
		out.append(t)
	return "\n".join(out)

func _mentions(code: String, names: Array) -> Array:
	var found: Array = []
	for n in names:
		var re := RegEx.create_from_string("\\b%s\\b" % n)
		if re.search(code) != null:
			found.append(n)
	return found

func _scripts_in(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out

func test_architecture() -> void:
	# Autoload names and order are part of the save/boot contract.
	var order: Array = []
	for prop in ProjectSettings.get_property_list():
		var nm: String = prop["name"]
		if nm.begins_with("autoload/"):
			order.append(nm.substr(9))
	check(order == AUTOLOAD_ORDER, "autoload names and order unchanged %s" % str(order))
	# Managers never reach into UI or world nodes; they talk through EventBus.
	var ui_and_world := ["GameUI", "GamePanel", "HUD", "UITheme", "BoardView", "SpectrumView", "MapView", "DialogueBox", "World", "Player", "Game", "FollowCamera", "Interactable", "WorkshopArea", "StreetArea", "PlayerModel"]
	var leaks: Array = []
	for path in _scripts_in("res://scripts/autoload"):
		var hit := _mentions(_code(path), ui_and_world)
		if not hit.is_empty():
			leaks.append("%s -> %s" % [path.get_file(), hit])
	check(leaks.is_empty(), "autoload managers do not depend on UI or world classes %s" % str(leaks))
	# Pure model code has no autoload dependencies (unit-testable, reusable).
	var pure := ["res://scripts/circuit/device_models.gd", "res://scripts/circuit/dc_solver.gd", "res://scripts/radio/rf_math.gd", "res://scripts/world/camera_math.gd", "res://scripts/world/touch_gestures.gd", "res://scripts/assets/mesh_kit.gd"]
	var impure: Array = []
	for path in pure:
		var hit := _mentions(_code(path), AUTOLOAD_ORDER)
		if not hit.is_empty():
			impure.append("%s -> %s" % [path.get_file(), hit])
	check(impure.is_empty(), "model code stays free of autoloads %s" % str(impure))
	# UI panels do not build world geometry or each other.
	var cross: Array = []
	for path in _scripts_in("res://scripts/ui"):
		var hit := _mentions(_code(path), ["World", "WorkshopArea", "StreetArea", "Game"])
		if not hit.is_empty():
			cross.append("%s -> %s" % [path.get_file(), hit])
	check(cross.is_empty(), "UI scripts do not reach into the world %s" % str(cross))
	# Interaction data parses and every entry is well-formed.
	var defs := InteractionRegistry.definitions()
	check(defs.size() == 10 and InteractionRegistry.definition("crate_does_not_exist").is_empty() and InteractionRegistry.definition("dumpster")["action"] == "container", "interaction data loads; loot containers resolve automatically")
	A["GameState"].flags.erase("radio_inspected")
	var p1 := InteractionRegistry.prompt("comm_lab", "x")
	A["GameState"].flags["radio_inspected"] = true
	var p2 := InteractionRegistry.prompt("comm_lab", "x")
	check(p1 == "Inspect old radio" and p2 == "Use radio" and InteractionRegistry.prompt("electronics_bench", "Electronics bench") == "Electronics bench", "prompt rules follow story flags")
	var wa = load("res://scenes/world/workshop.tscn").instantiate()
	var sa = load("res://scenes/world/street.tscn").instantiate()
	check(wa is WorkshopArea and sa is StreetArea, "area scenes instantiate their components")
	wa.free()
	sa.free()

func test_assets() -> void:
	var man := AssetLibrary.manifest()
	var assets: Array = man.get("assets", [])
	check(assets.size() == 19, "manifest lists 19 assets (%d)" % assets.size())
	check(AssetLibrary.ids("equipment").size() == 6 and AssetLibrary.ids("component").size() == 12 and AssetLibrary.ids("character").size() == 1, "manifest categories: 6 equipment, 12 components, 1 character")
	var checks = load("res://tools/assets/asset_checks.gd").new()
	var bad: Array = []
	for e in assets:
		var r: Dictionary = checks.check(e, man["budgets"])
		if not r["ok"]:
			bad.append("%s: %s" % [e["id"], ", ".join(r["problems"])])
	check(bad.is_empty(), "every GLB exists, imports and is within its budget %s" % str(bad))
	var scope := AssetLibrary.instantiate("oscilloscope")
	var mis: Array = scope.find_children("*", "MeshInstance3D", true, false) if scope else []
	check(scope != null and mis.size() == 1 and (mis[0] as MeshInstance3D).material_override == MeshKit.palette(), "equipment instantiates as one mesh with the shared palette material")
	if scope:
		scope.free()
	check(AssetLibrary.instantiate("no_such_asset") == null, "unknown asset returns null")
	var fb := AssetLibrary.instantiate_or("no_such_asset", func(): var n := Node3D.new(); n.name = "fallback"; return n)
	check(fb != null and fb.name == "fallback", "missing asset falls back to the procedural builder")
	if fb:
		fb.free()
	var eng := AssetLibrary.instantiate("engineer")
	var ap: AnimationPlayer = eng.find_child("AnimationPlayer", true, false) if eng else null
	check(ap != null and ap.has_animation("idle") and ap.has_animation("walk") and ap.has_animation("run"), "engineer GLB has idle/walk/run animations")
	if eng:
		eng.free()
	# Builders are deterministic and face +X with the origin on the floor.
	for id in EquipmentModels.ids():
		var n := EquipmentModels.build(id)
		var aabb := (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.get_aabb()
		if aabb.position.y < -0.005 or aabb.size.y > 0.6:
			bad.append(id)
		n.free()
	check(bad.is_empty(), "equipment sits on its origin and is bench-sized %s" % str(bad))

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
	var bench_assets := 0
	for id in EquipmentModels.ids():
		if game.world.get_node_or_null("Workshop/" + id) != null:
			bench_assets += 1
	check(bench_assets == EquipmentModels.ids().size(), "bench uses the %d GLB equipment assets (%d found)" % [EquipmentModels.ids().size(), bench_assets])
	check(game.world.get_node_or_null("Workshop/PsuDigits") != null, "bench supply digits still present")
	check(game.world.get_node("Workshop") is WorkshopArea and game.world.get_node("Street") is StreetArea, "workshop and street are separate area scenes")
	var problems := InteractionRegistry.validate(game.world.interactables.keys(), GameUI.PANELS, game.handlers().keys())
	check(problems.is_empty(), "every interactable resolves to valid data-driven behaviour %s" % str(problems))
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

# ------------------------------------------------------------ camera & controls

func near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) <= eps

func test_camera_math() -> void:
	# Smoothing is frame-rate independent: two 60 FPS steps == one 30 FPS step.
	var a := CameraMath.smooth_factor(8.0, 1.0 / 60.0)
	check(near(1.0 - (1.0 - a) * (1.0 - a), CameraMath.smooth_factor(8.0, 1.0 / 30.0)), "camera smoothing is frame-rate independent")
	# The legacy fixed offset round-trips through yaw/pitch/distance.
	var legacy := Vector3(0, 8.0, 6.8)
	var o := CameraMath.offset_to_orbit(legacy)
	check(near(o.x, 0.0) and CameraMath.orbit_offset(o.x, o.y, o.z).is_equal_approx(legacy), "default orbit reproduces the 0.1 camera offset")
	# Camera-relative movement.
	check(CameraMath.camera_relative(Vector2(0, -1), 0.0).is_equal_approx(Vector3(0, 0, -1)) and CameraMath.camera_relative(Vector2(1, 0), 0.0).is_equal_approx(Vector3(1, 0, 0)), "yaw 0 keeps the old stick mapping")
	var turned := CameraMath.camera_relative(Vector2(0, -1), PI / 2.0)
	check(turned.is_equal_approx(Vector3(-1, 0, 0)), "stick up moves away from a camera rotated 90 degrees")
	check(near(CameraMath.camera_relative(Vector2(0.6, 0.8), 1.234).length(), 1.0), "camera-relative mapping preserves stick magnitude")
	# Yaw read back from a real camera basis.
	var t := Transform3D(Basis(), CameraMath.orbit_offset(0.9, 0.8, 10.0)).looking_at(Vector3.ZERO)
	check(near(CameraMath.yaw_from_basis(t.basis), 0.9), "camera yaw recovered from its basis")
	# Swipe -> yaw/pitch, sensitivity and inversion.
	var r := CameraMath.apply_swipe(0.0, 0.8, Vector2(100, 0), 0.2)
	check(r.x < 0.0 and near(r.y, 0.8), "swipe right turns the view right")
	var r2 := CameraMath.apply_swipe(0.0, 0.8, Vector2(100, 0), 0.4)
	check(near(r2.x, r.x * 2.0), "sensitivity scales swipe rotation")
	check(near(CameraMath.apply_swipe(0.0, 0.8, Vector2(100, 0), 0.2, true).x, -r.x), "horizontal invert flips the direction")
	check(CameraMath.apply_swipe(0.0, 0.8, Vector2(0, 50), 0.2).y > 0.8 and CameraMath.apply_swipe(0.0, 0.8, Vector2(0, 50), 0.2, false, true).y < 0.8, "vertical swipe and vertical invert")
	check(near(CameraMath.collided_distance(10.0, 0.3, 1.6), 3.0) and near(CameraMath.collided_distance(10.0, 0.0, 1.6), 1.6) and near(CameraMath.collided_distance(10.0, 1.0, 1.6), 10.0), "collision distance clamps between minimum and wanted")
	# Gesture tracker.
	var g := TouchGestures.new()
	g.press(0, Vector2(100, 100))
	var d := g.drag(0, Vector2(130, 90))
	check(d["orbit"] == Vector2(30, -10) and d["zoom"] == 1.0, "one finger drag orbits")
	g.press(1, Vector2(200, 100))
	d = g.drag(1, Vector2(300, 100))
	check(d["orbit"] == Vector2.ZERO and d["zoom"] < 1.0, "spreading two fingers zooms in (ratio %.2f)" % d["zoom"])
	d = g.drag(0, Vector2(250, 100))
	check(d["zoom"] > 1.0, "pinching two fingers zooms out")
	g.release(1)
	d = g.drag(0, Vector2(255, 100))
	check(d["orbit"] == Vector2(5, 0), "lifting one finger resumes orbit without a jump")
	check(g.drag(7, Vector2.ZERO)["orbit"] == Vector2.ZERO and not g.owns(7), "touches the camera does not own are ignored")
	# Multitouch buttons: only non-primary fingers need manual handling.
	var t0 := InputEventScreenTouch.new()
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	check(not MultiTouch.needs_handling(t0) and MultiTouch.needs_handling(t1), "second-finger taps are routed to buttons")

func touch(vp: Viewport, index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	vp.push_input(e)

func touch_drag(vp: Viewport, index: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	vp.push_input(e)

func ctl_center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func test_controls() -> void:
	var st = A["Settings"]
	# Back up the developer's real settings file; restored at the end.
	var settings_backup := FileAccess.get_file_as_bytes(st.PATH) if FileAccess.file_exists(st.PATH) else PackedByteArray()
	var old_size := get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	A["DialogueManager"].reset()
	var vp: Viewport = get_tree().root
	var cam = game.camera
	var hud: HUD = game.ui.hud
	st.show_touch_controls = true
	st.ui_scale = 1.0
	st.apply_ui_scale()
	st.camera_sensitivity = 1.0
	st.camera_invert_x = false
	st.camera_invert_y = false
	st.camera_pinch_zoom = true
	st.camera_collision = true
	hud._apply_settings()
	game.player.position = Vector3(0, 0.05, 2.0)
	cam.snap()
	await get_tree().physics_frame
	check((cam.global_position - game.player.global_position).is_equal_approx(cam.offset_inside), "default camera pose matches the 0.1 view")
	# Swipe on empty screen orbits.
	var empty := Vector2(760, 330)
	var y0: float = cam.yaw_goal
	touch(vp, 0, empty, true)
	touch_drag(vp, 0, empty + Vector2(120, 0), Vector2(120, 0))
	touch(vp, 0, empty + Vector2(120, 0), false)
	var dy1: float = cam.yaw_goal - y0
	check(dy1 < -0.1, "swipe on empty screen rotates the camera (%.2f rad)" % dy1)
	# Same swipe at double sensitivity turns twice as far.
	cam.yaw_goal = 0.0
	st.camera_sensitivity = 2.0
	touch(vp, 0, empty, true)
	touch_drag(vp, 0, empty + Vector2(120, 0), Vector2(120, 0))
	touch(vp, 0, empty + Vector2(120, 0), false)
	check(near(cam.yaw_goal, dy1 * 2.0, 0.01), "camera sensitivity setting applies to swipes")
	st.camera_sensitivity = 1.0
	# A drag that starts on the joystick moves the player stick, not the camera.
	cam.yaw_goal = 0.0
	var js := ctl_center(hud.joystick)
	touch(vp, 0, js, true)
	touch_drag(vp, 0, js + Vector2(0, -60), Vector2(0, -60))
	check(near(cam.yaw_goal, 0.0) and game.player.joystick_vector.y < -0.5, "joystick drag does not rotate the camera")
	# Second finger taps RUN while the first holds the joystick.
	var run_before: bool = hud.run_btn.button_pressed
	touch(vp, 1, ctl_center(hud.run_btn), true)
	touch(vp, 1, ctl_center(hud.run_btn), false)
	check(hud.run_btn.button_pressed != run_before and game.player.run_toggle == hud.run_btn.button_pressed, "second finger toggles RUN while steering")
	# A third finger on empty screen orbits at the same time.
	touch(vp, 2, empty, true)
	touch_drag(vp, 2, empty + Vector2(-80, 0), Vector2(-80, 0))
	touch(vp, 2, empty + Vector2(-80, 0), false)
	check(cam.yaw_goal > 0.05 and game.player.joystick_vector.y < -0.5, "camera swipe works while the joystick is held")
	touch(vp, 0, js + Vector2(0, -60), false)
	check(game.player.joystick_vector == Vector2.ZERO, "joystick releases with its own finger")
	if hud.run_btn.button_pressed: hud.run_btn.button_pressed = false
	# Taps on buttons never reach the camera.
	cam.yaw_goal = 0.0
	var bag: Control = null
	for b in hud.find_children("*", "Button", true, false):
		if b.text == "Bag": bag = b
	touch(vp, 1, ctl_center(bag), true)
	touch_drag(vp, 1, ctl_center(bag) + Vector2(40, 0), Vector2(40, 0))
	touch(vp, 1, ctl_center(bag) + Vector2(40, 0), false)
	check(near(cam.yaw_goal, 0.0), "touches on HUD buttons do not move the camera")
	await get_tree().process_frame
	game.ui.close_panels()
	# Pinch zoom.
	cam.zoom_goal = 1.0
	touch(vp, 0, Vector2(600, 400), true)
	touch(vp, 1, Vector2(800, 400), true)
	touch_drag(vp, 1, Vector2(900, 400), Vector2(100, 0))
	var z_in: float = cam.zoom_goal
	touch_drag(vp, 1, Vector2(700, 400), Vector2(-200, 0))
	touch(vp, 1, Vector2(700, 400), false)
	touch(vp, 0, Vector2(600, 400), false)
	check(z_in < 1.0 and cam.zoom_goal > z_in, "pinch zooms in and out (%.2f -> %.2f)" % [z_in, cam.zoom_goal])
	st.camera_pinch_zoom = false
	cam.zoom_goal = 1.0
	touch(vp, 0, Vector2(600, 400), true)
	touch(vp, 1, Vector2(800, 400), true)
	touch_drag(vp, 1, Vector2(900, 400), Vector2(100, 0))
	touch(vp, 1, Vector2(900, 400), false)
	touch(vp, 0, Vector2(600, 400), false)
	check(near(cam.zoom_goal, 1.0), "pinch zoom can be turned off")
	st.camera_pinch_zoom = true
	# Open panels block camera gestures.
	game.ui.open_panel("inventory")
	await get_tree().process_frame
	cam.yaw_goal = 0.0
	cam._unhandled_input(_mk_touch(0, empty, true))
	cam._unhandled_input(_mk_drag(0, empty + Vector2(150, 0)))
	cam._unhandled_input(_mk_touch(0, empty, false))
	check(near(cam.yaw_goal, 0.0), "camera ignores gestures while a panel is open")
	game.ui.close_panels()
	await get_tree().process_frame
	# Desktop mouse: right-drag orbits, left-drag does not, wheel zooms.
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_RIGHT
	mb.pressed = true
	cam._unhandled_input(mb)
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(50, 0)
	mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
	cam._unhandled_input(mm)
	mb.pressed = false
	cam._unhandled_input(mb)
	check(cam.yaw_goal < -0.05, "right mouse drag orbits on desktop")
	var y_after: float = cam.yaw_goal
	cam._unhandled_input(mm)
	check(near(cam.yaw_goal, y_after), "mouse motion without the right button does not orbit")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	cam.zoom_goal = 1.0
	cam._unhandled_input(wheel)
	check(cam.zoom_goal < 1.0, "mouse wheel zooms")
	cam.reset_view()
	check(near(cam.yaw_goal, 0.0) and near(cam.zoom_goal, 1.0), "reset view restores the default camera")
	# Camera-relative movement with a rotated camera.
	cam.yaw_goal = PI / 2.0
	game.player.position = Vector3(-3, 0.05, 2.0)
	cam.snap()
	game.player.velocity = Vector3.ZERO
	game.player.joystick_vector = Vector2(0, -1)
	for i in 20:
		await get_tree().physics_frame
	game.player.joystick_vector = Vector2.ZERO
	var v: Vector3 = game.player.velocity
	var fwd := Vector3(-1, 0, 0)
	check(Vector2(v.x, v.z).length() > 1.0 and Vector3(v.x, 0, v.z).normalized().dot(fwd) > 0.95, "stick up walks away from the rotated camera")
	# Camera collision: put the camera behind the workshop's north wall.
	game.player.position = Vector3(-4.5, 0.05, -4.6)
	game.player.velocity = Vector3.ZERO
	cam.yaw_goal = PI
	cam.zoom_goal = 1.0
	cam.snap()
	await get_tree().physics_frame
	cam.snap()
	var cz: float = cam.global_position.z
	check(cz > -5.8, "camera collision keeps the lens inside the workshop wall (z %.2f)" % cz)
	st.camera_collision = false
	cam.snap()
	check(cam.global_position.z < -6.2, "with collision off the camera passes behind the wall (z %.2f)" % cam.global_position.z)
	st.camera_collision = true
	# Smoothing: following a moved player converges but is not instant.
	cam.reset_view()
	game.player.position = Vector3(0, 0.05, 2.0)
	cam.snap()
	game.player.position = Vector3(2, 0.05, 2.0)
	cam._process(1.0 / 60.0)
	var gap1: float = (cam.global_position - game.player.global_position - cam.offset_inside).length()
	for i in 120:
		cam._process(1.0 / 60.0)
	var gap2: float = (cam.global_position - game.player.global_position - cam.offset_inside).length()
	check(gap1 > 0.2 and gap2 < 0.05, "camera follows smoothly and settles (%.2f -> %.3f)" % [gap1, gap2])
	# Settings persist (old settings files without camera keys load defaults).
	st.camera_sensitivity = 1.75
	st.camera_invert_y = true
	st.save_settings()
	st.camera_sensitivity = 1.0
	st.camera_invert_y = false
	st.load_settings()
	check(near(st.camera_sensitivity, 1.75) and st.camera_invert_y, "camera settings persist")
	# A 0.2 settings file (no [camera] section) loads with camera defaults.
	var legacy := ConfigFile.new()
	legacy.set_value("audio", "music", 0.5)
	legacy.set_value("controls", "touch", true)
	legacy.save(st.PATH)
	st.load_settings()
	check(near(st.camera_sensitivity, 1.75) and near(st.music_volume, 0.5), "legacy settings file loads (missing camera keys keep current values)")
	st.camera_sensitivity = 1.0
	st.camera_invert_y = false
	st.save_settings()
	game.ui.open_panel("settings")
	await get_tree().process_frame
	check(game.ui.current_panel != null, "settings panel opens with camera options")
	game.ui.close_panels()
	A["SaveManager"].delete_slot("3")
	A["SaveManager"].delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame
	get_tree().root.size = old_size
	if settings_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.PATH))
	else:
		var f := FileAccess.open(st.PATH, FileAccess.WRITE)
		f.store_buffer(settings_backup)
		f.close()
	st.load_settings()

func _mk_touch(i: int, p: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = pressed
	return e

func _mk_drag(i: int, p: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	return e

# ------------------------------------------------------------ mobile UI

func test_ui_layout() -> void:
	var st = A["Settings"]
	var settings_backup := FileAccess.get_file_as_bytes(st.PATH) if FileAccess.file_exists(st.PATH) else PackedByteArray()
	st.ui_scale = 1.0
	st.apply_ui_scale()
	# Safe-area conversion with an override.
	SafeArea.override = Vector4(60, 0, 0, 20)
	var old_size := get_tree().root.size
	get_tree().root.size = Vector2i(1600, 720)
	await get_tree().process_frame
	var r := SafeArea.rect(get_tree().root)
	check(r.position.x == 60.0 and r.position.y == SafeArea.EDGE and r.end.x == 1600.0 - SafeArea.EDGE and r.end.y == 700.0, "safe rect honours notch insets (%s)" % r)
	SafeArea.override = Vector4(-1, -1, -1, -1)
	check(SafeArea.rect(get_tree().root).position == Vector2(SafeArea.EDGE, SafeArea.EDGE), "headless safe rect = edge margin only")
	get_tree().root.size = old_size
	# UI scale setting persists and old files default to 1.0.
	st.ui_scale = 1.15
	st.save_settings()
	st.ui_scale = 1.0
	st.load_settings()
	check(near(st.ui_scale, 1.15), "interface size setting persists")
	# Full audit: every screen, every configuration must be clean.
	var runner: Node = load("res://tests/ui_audit_runner.gd").new()
	add_child(runner)
	var results: Dictionary = await runner.run_audit(false)
	for k in results.keys():
		var list: Array = results[k]
		check(list.is_empty(), "layout clean: %s%s" % [k, "" if list.is_empty() else "  -> " + "; ".join(list.slice(0, 3))])
	runner.queue_free()
	if settings_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.PATH))
	else:
		var f := FileAccess.open(st.PATH, FileAccess.WRITE)
		f.store_buffer(settings_backup)
		f.close()
	st.load_settings()
	st.apply_ui_scale()

# ------------------------------------------------------------ performance

func test_android_lifecycle() -> void:
	check(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Android back does not quit the game (quit_on_go_back off)")
	get_tree().root.size = Vector2i(1280, 720)
	var main = load("res://scripts/main.gd").new()
	main.allow_quit = false
	var quits := [0]
	main.quit_requested.connect(func(): quits[0] += 1)
	get_tree().root.add_child(main)
	await get_tree().process_frame
	# Main menu: back closes an open panel first, then asks to leave.
	var menu = main.current.get_child(0)
	menu._open("settings")
	await get_tree().process_frame
	main.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	check(menu.panel_layer.get_child_count() == 0 and quits[0] == 0, "menu: back closes the settings panel")
	main.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(quits[0] == 1, "menu: back with nothing open leaves the app")
	main.start_new("3", "Tester")
	await get_tree().process_frame
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await create_timer(0.8).timeout
	await step_dialogues()
	A["DialogueManager"].reset()
	await get_tree().process_frame
	game.ui.close_panels()
	await get_tree().process_frame
	# In game: back opens pause, back again closes it; never quits.
	main.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	var paused: bool = game.ui.current_panel != null and game.ui.current_panel.get_script().resource_path.ends_with("pause_panel.gd")
	main.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	check(paused and not game.ui.is_blocking() and quits[0] == 1, "game: back opens the pause menu, back again closes it")
	# A finger is holding the joystick when the app goes to the background.
	var st = A["Settings"]
	var settings_backup := FileAccess.get_file_as_bytes(st.PATH) if FileAccess.file_exists(st.PATH) else PackedByteArray()
	st.show_touch_controls = true
	st.ui_scale = 1.0
	st.apply_ui_scale()
	game.ui.hud._apply_settings()
	await get_tree().process_frame
	var vp: Viewport = get_tree().root
	var stick: VirtualJoystick = game.ui.hud.joystick
	var c0 := stick.get_global_rect().get_center()
	touch(vp, 0, c0, true)
	touch_drag(vp, 0, c0 + Vector2(60, 0), Vector2(60, 0))
	await get_tree().process_frame
	var held: bool = game.player.joystick_vector.length() > 0.3
	A["SaveManager"].delete_slot("auto")
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await get_tree().process_frame
	check(held and game.player.joystick_vector == Vector2.ZERO and stick.value == Vector2.ZERO, "background: a held joystick is released (no runaway walking on resume)")
	check(FileAccess.file_exists(A["SaveManager"].slot_path("auto")), "background: progress is autosaved")
	touch(vp, 0, c0 + Vector2(60, 0), false)
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await get_tree().process_frame
	check(game.ui.current_panel != null and game.ui.current_panel.get_script().resource_path.ends_with("pause_panel.gd"), "resume: the game waits on the pause menu")
	game.ui.close_panels()
	# Focus loss alone (notification shade, incoming call) also drops touches.
	touch(vp, 0, c0, true)
	touch_drag(vp, 0, c0 + Vector2(0, -60), Vector2(0, -60))
	await get_tree().process_frame
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await get_tree().process_frame
	check(game.player.joystick_vector == Vector2.ZERO, "focus loss releases the joystick")
	touch(vp, 0, c0 + Vector2(0, -60), false)
	# Saved game loads back after a background save.
	main.load_slot("auto")
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.current is Game and GameState.in_game, "autosave from the background loads, and the game runs (clock and autosave on)")
	if settings_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.PATH))
	else:
		var f := FileAccess.open(st.PATH, FileAccess.WRITE)
		f.store_buffer(settings_backup)
		f.close()
	st.load_settings()
	A["SaveManager"].delete_slot("3")
	A["SaveManager"].delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame

func test_performance() -> void:
	var st = A["Settings"]
	var settings_backup := FileAccess.get_file_as_bytes(st.PATH) if FileAccess.file_exists(st.PATH) else PackedByteArray()
	# Adaptive quality logic.
	var aq := AdaptiveQuality.new()
	aq.target_fps = 60
	var fired := false
	for i in 600:   # 10 s of 16 ms frames
		fired = fired or aq.feed(16.0)
	check(not fired, "adaptive quality stays put at 60 FPS")
	aq.reset()
	var t_fire := -1.0
	var t := 0.0
	for i in 800:   # 20 s of 25 ms frames = 40 FPS against a 60 FPS target
		t += 0.025
		if aq.feed(25.0) and t_fire < 0.0:
			t_fire = t
	check(t_fire > AdaptiveQuality.COOLDOWN_S and t_fire < AdaptiveQuality.COOLDOWN_S + AdaptiveQuality.WINDOW_S + 1.0, "adaptive quality steps down after cooldown + window (%.1f s)" % t_fire)
	aq.reset(0.0)
	aq.target_fps = 30
	fired = false
	for i in 300:
		fired = fired or aq.feed(25.0)
	check(not fired, "40 FPS is fine against a 30 FPS target")
	aq.reset(0.0)
	fired = false
	for i in 200:
		fired = fired or aq.feed(400.0)
	check(not fired, "loading hitches are ignored")
	# FPS limit + persistence.
	st.fps_limit = 30
	st.save_settings()
	check(Engine.max_fps == 30, "30 FPS limit applied to the engine")
	st.fps_limit = 60
	st.load_settings()
	check(st.fps_limit == 30, "FPS limit persists")
	st.fps_limit = 60
	st.save_settings()
	check(Engine.max_fps == 60, "60 FPS limit applied")
	# Character batching: plain-colour parts share one material per joint.
	var pm := PlayerModel.new()
	add_child(pm)
	await get_tree().process_frame
	await get_tree().process_frame
	var n := pm.find_children("*", "MeshInstance3D", true, false).size()
	check(n <= 30, "character is batched into %d meshes (was 36)" % n)
	pm.queue_free()
	# In-game: overlay and auto quality.
	var main = load("res://scripts/main.gd").new()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.start_new("3", "Tester")
	await get_tree().process_frame
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard: c._finish()
	await create_timer(0.6).timeout
	A["DialogueManager"].skip_all()
	await get_tree().process_frame
	st.show_perf_overlay = true
	st.save_settings()
	await create_timer(0.6).timeout
	check(game.ui.perf_overlay.visible and game.ui.perf_overlay.label.text.contains("FPS"), "performance overlay shows live stats")
	st.show_perf_overlay = false
	st.auto_quality = true
	st.graphics_quality = 2
	st.save_settings()
	game.adaptive.reset(0.0)
	for i in 400:
		game._check_frame_rate(0.03)   # 33 FPS on a 60 FPS target
	check(st.graphics_quality == 1, "slow frames lower graphics from High to Medium")
	st.auto_quality = false
	st.graphics_quality = 1
	game.adaptive.reset(0.0)
	for i in 400:
		game._check_frame_rate(0.03)
	check(st.graphics_quality == 1, "auto quality can be turned off")
	A["SaveManager"].delete_slot("3")
	A["SaveManager"].delete_slot("auto")
	main.queue_free()
	await get_tree().process_frame
	if settings_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.PATH))
	else:
		var f := FileAccess.open(st.PATH, FileAccess.WRITE)
		f.store_buffer(settings_backup)
		f.close()
	st.load_settings()
	st.apply_fps_limit()
