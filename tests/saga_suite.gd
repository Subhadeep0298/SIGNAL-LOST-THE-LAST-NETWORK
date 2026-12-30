## Tests for Chapters 3 to 6: the rules, every mission in order, all four
## endings, old saves, and the real screens and places in a running game.
extends RefCounted

var r # the test runner, for check() and its helpers
var gs
var qm
var inv
var sm
var dm
var d

func run(runner) -> void:
	r = runner
	gs = r.A["GameState"]
	qm = r.A["QuestManager"]
	inv = r.A["InventoryManager"]
	sm = r.A["SaveManager"]
	dm = r.A["DialogueManager"]
	d = r.A["Data"]
	_data()
	_passes()
	_short_wave()
	_puzzles()
	for e in Saga.ENDING_ORDER:
		_play(String(e))
	_side_stories()
	_saves()
	await _in_game()

func check(ok: bool, label: String) -> void:
	r.check(ok, label)

# ------------------------------------------------------------ data

func _data() -> void:
	var bad: Array = []
	for n in Saga.CHAPTERS.keys():
		var ch: Dictionary = Saga.CHAPTERS[n]
		var ms: Array = ch["missions"]
		for i in ms.size():
			var m: MissionData = d.mission(ms[i])
			if m == null or m.chapter != n or m.objectives.is_empty() or m.description == "" or m.is_side:
				bad.append(ms[i])
				continue
			if i < ms.size() - 1 and not m.next_missions.has(ms[i + 1]):
				bad.append("%s chain" % ms[i])
			for k in [m.start_dialogue, m.complete_dialogue]:
				if k != "" and d.dialogue(k) == null:
					bad.append(k)
			for it in m.rewards.get("items", {}).keys():
				if d.item(it) == null:
					bad.append(it)
		if d.dialogue(ch["last_dialogue"]) == null:
			bad.append(ch["last_dialogue"])
	check(bad.is_empty(), "sixteen story missions chain through four chapters with real dialogue and rewards %s" % str(bad))
	bad = []
	for id in Saga.SITES.keys():
		var s: Dictionary = Saga.SITES[id]
		var p: Vector3 = s["pos"]
		if d.district(String(s["district"])) == null or absf(p.x) > DistrictWorld.HALF_W - 2.0 or p.z < DistrictWorld.NORTH + 2.0 or p.z > DistrictWorld.SOUTH - 2.0:
			bad.append(id)
	check(bad.is_empty() and Saga.TAPES.size() == 6, "every story place is inside a real district, with six night tapes %s" % str(bad))
	bad = []
	for b in ["lna_preamp", "hf_transceiver", "lantern_uplink"]:
		var bp: BlueprintData = d.blueprint(b)
		for s in bp.slots:
			var it: ItemData = d.item(s["accepts"])
			if it == null or not it.is_component():
				bad.append("%s %s" % [b, s["id"]])
		var used := {}
		for net in bp.nets:
			for pin in net["pins"]:
				var part := String(pin).split(".")
				var slot := bp.get_slot(part[0])
				if slot.is_empty() or not slot["pins"].has(part[1]) or used.has(pin):
					bad.append("%s %s" % [b, pin])
				used[pin] = true
		for s in bp.slots:
			for pin in s["pins"].keys():
				if not used.has("%s.%s" % [s["id"], pin]):
					bad.append("%s %s.%s unused" % [b, s["id"], pin])
		if CircuitBuilder.test_report(bp).size() < 4:
			bad.append(b + " report")
		var ca: Dictionary = r.correct_assembly(bp)
		if not CircuitBuilder.evaluate(bp, ca["placements"], ca["wires"])["ok"]:
			bad.append(b + " build")
	check(bad.is_empty(), "the three new devices use real parts, every pin is wired once, and a correct build works %s" % str(bad))
	bad = []
	for t in ["signal_amplification", "digital_comm", "advanced_stations"]:
		for b in d.tech(t).unlocks_blueprints:
			if d.blueprint(b) == null:
				bad.append(b)
		if d.tech(t).unlocks_blueprints.is_empty():
			bad.append(t)
	check(bad.is_empty(), "the late technologies now unlock something real")

# ------------------------------------------------------------ rules

func _passes() -> void:
	var ok := true
	for n in 40:
		var c := SatPass.chord(n)
		if absf((c[0] as Vector2).length() - 1.0) > 0.01 or absf((c[1] as Vector2).length() - 1.0) > 0.01:
			ok = false
		if SatPass.elevation(SatPass.sky(n, SatPass.DURATION / 2.0)) < 40.0:
			ok = false
	check(ok, "every pass rises and sets on the horizon and climbs above 40 degrees")
	check(SatPass.doppler_khz(0.0) > 9.0 and absf(SatPass.doppler_khz(SatPass.DURATION / 2.0)) < 0.01 and SatPass.doppler_khz(SatPass.DURATION) < -9.0, "the pitch arrives high, passes zero overhead and leaves low")
	var mid := SatPass.DURATION / 2.0
	var p := SatPass.sky(0, mid)
	var good := SatPass.snr(0, mid, p, 0.0)
	check(good > 20.0 and SatPass.snr(0, mid, -p + Vector2(0.6, 0.6), 0.0) < SatPass.LOCK_SNR and SatPass.snr(0, mid, p, 5.0) < SatPass.LOCK_SNR, "aim and tuning both matter (%.0f dB on target)" % good)
	# A careful player finishes in one or two passes; an idle one never does.
	ok = true
	for n in 12:
		var dish: Vector2 = SatPass.chord(n)[0] * 0.9
		var got := 0.0
		var t := 0.0
		while t < SatPass.DURATION:
			t += 0.1
			dish = SatPass.slew(dish, SatPass.sky(n, t), 0.1)
			if SatPass.snr(n, t, dish, SatPass.doppler_khz(t)) >= SatPass.LOCK_SNR:
				got += 0.1
		if got < SatPass.LOCK_SECONDS:
			ok = false
			print("    pass %d only %.0f s" % [n, got])
	check(ok, "the dish motors can follow every pass well enough to finish in one go")

func _short_wave() -> void:
	var bad: Array = []
	var easy: Array = []
	for id in Saga.NODE_ORDER:
		var n: Dictionary = Saga.NODES[id]
		var hours := 0
		var bands := {}
		for h in 24:
			var any := false
			for b in HfBand.BAND_ORDER:
				if HfBand.path(b, n["km"], n["bearing"], n["bearing"], float(h) + 0.5)["ok"]:
					any = true
					bands[b] = true
			if any:
				hours += 1
		print("    %s: %d h a day on %s" % [n["city"], hours, str(bands.keys())])
		if hours < 6:
			bad.append(id)
		if bands.size() == HfBand.BAND_ORDER.size():
			easy.append(id)
	check(bad.is_empty(), "every city can be reached at least six hours a day %s" % str(bad))
	check(easy.is_empty(), "no city can be reached on every band %s" % str(easy))
	check(not HfBand.path("15m", 240.0, 0.0, 0.0, 14.0)["open"] and HfBand.absorption_db(3.7, 1000.0, 12.0) > 12.0 and HfBand.absorption_db(3.7, 1000.0, 0.0) == 0.0, "high bands pass into space on short paths and low bands are soaked up by day")
	check(not HfBand.path("40m", 1100.0, 20.0, 200.0, 20.0)["ok"] and HfBand.path("40m", 1100.0, 20.0, 200.0, 20.0)["why"].contains("beam"), "pointing the beam away loses the call, and says so")

func _puzzles() -> void:
	sm.reset_all_for_new_game("Puzzle")
	# Power board: the obvious order trips, a thought-through one works.
	for id in ["air", "wall", "cool"]:
		Saga.bus_switch(id)
	var t := Saga.bus_switch("servers")
	check(t.get("trip", false) and Saga.bus().is_empty(), "running the display wall as well trips the generator and everything goes off")
	check(not Saga.bus_switch("servers")["ok"] and not Saga.bus_switch("cool")["ok"], "servers need cooling, and cooling needs air")
	Saga.bus_switch("air")
	Saga.bus_switch("lights")
	Saga.bus_switch("cool")
	check(Saga.bus_switch("servers").get("trip", false), "even the corridor lights are too much while the servers start")
	Saga.bus_switch("air")
	Saga.bus_switch("cool")
	Saga.bus_switch("air")
	check(Saga.bus().is_empty(), "switching off the air takes the cooling down with it")
	# Channels: never more than twelve, never everyone happy.
	var want := 0
	var need := 0
	for g in Saga.SHARE_ORDER:
		want += int(Saga.SHARES[g]["want"])
		need += int(Saga.SHARES[g]["min"])
	check(want > Saga.CHANNELS and need <= Saga.CHANNELS, "the settlements ask for %d channels, can live with %d, and there are %d" % [want, need, Saga.CHANNELS])
	for g in Saga.SHARE_ORDER:
		Saga.set_share(g, 9)
	check(Saga.shares_used() <= Saga.CHANNELS and Saga.shares_blocker() != "", "you can't hand out more channels than there are")
	# The night: starts wrong, and can't be guessed without the papers.
	check(Saga.night_order() != Saga.night_ids() and Saga.night_right() < 3 and not Saga.night_check()["ok"], "the night starts out of order")
	check(not Saga.turn_release(0, 2) and Story.decrypt(Saga.release_cipher(), Saga.RELEASE_KEY) == Saga.RELEASE_TEXT, "the release key undoes Lantern's reply")

# ------------------------------------------------------------ a whole playthrough

func _quiet() -> void:
	var guard := 0
	while dm.is_active() and guard < 20:
		guard += 1
		dm.skip_all()

func _give(need: Dictionary) -> void:
	for k in need.keys():
		var lack: int = int(need[k]) - inv.total_count(String(k))
		if lack > 0:
			inv.add_to_storage(String(k), lack)

func _research(id: String) -> bool:
	var rm = r.A["ResearchManager"]
	if rm.is_researched(id):
		return true
	var t: TechData = d.tech(id)
	for p in t.prerequisites:
		if not _research(p):
			return false
	if t.requires_flag != "":
		gs.set_flag(t.requires_flag)
	_give(t.cost)
	var ok: bool = rm.research(id)
	if not ok:
		print("    cannot research ", id)
	_quiet()
	return ok

func _build(id: String) -> void:
	var bp: BlueprintData = d.blueprint(id)
	var used := {}
	for s in bp.slots:
		used[s["accepts"]] = int(used.get(s["accepts"], 0)) + 1
	_give(used)
	var all := used.duplicate()
	for k in bp.extra_cost.keys():
		all[k] = int(all.get(k, 0)) + int(bp.extra_cost[k])
	_give(all)
	if not r.A["WorkshopManager"].complete_build(bp, used):
		print("    cannot build ", id)
	_quiet()

## A save that has just finished Chapter 2, with a working workshop.
func _after_ch2(name: String) -> void:
	sm.reset_all_for_new_game(name)
	gs.set_flag("chapter1_complete")
	r._net_world_ready()
	gs.world["area"] = "home"
	gs.set_flag("chapter2_complete")
	gs.set_flag("c2_part2_done")
	NpcManager.set_decision("quorum", "relink")
	NpcManager.set_decision("harbor_told", "all")
	inv.add_to_storage("df_kit", 1)
	_quiet()

func _chapter3(where: String) -> bool:
	var ok := Saga.available() == 3 and Saga.begin(3)
	_quiet()
	ok = ok and gs.chapter == 3 and RfManager.is_on("ghost_uhf") and qm.is_active("c3_01_ghosts") and qm.is_active("s11_night_tapes")
	for id in ["ghost_fm", "ghost_vhf", "ghost_uhf"]:
		RfManager.save_recording(id, 15.0, float(RfSources.source(id)["freq"]), "home")
		ok = ok and RfManager.identify(id)["ok"]
	_quiet()
	ok = ok and qm.is_active("c3_02_crossing") and not Travel.unlocked("earth_station")
	r._bearing_from("ghost_uhf", "home")
	r._bearing_from("ghost_uhf", "research_lab")
	_quiet()
	if not RfManager.located("ghost_uhf"):
		print("    ", where, ": not located ", RfManager.bearings.get("ghost_uhf"), RfManager.estimate("ghost_uhf"))
	ok = ok and RfManager.located("ghost_uhf") and Travel.unlocked("earth_station") and qm.is_active("c3_03_station")
	gs.world["area"] = "earth_station"
	gs.set_flag("visited_earth_station")
	ok = ok and Saga.interact("dish").get("dialogue", "") == "c3_dish_deaf"
	RfManager.investigate("ghost_uhf")
	gs.set_flag("read_dn_earth_station_log")
	ok = ok and _research("signal_amplification")
	_build("lna_preamp")
	ok = ok and Saga.interact("dish").get("dialogue", "") == "c3_dish_fit"
	r._drive("c3_dish_fit")
	_quiet()
	ok = ok and inv.total_count("lna_preamp") == 0 and Saga.pass_mode() == "receive"
	ok = ok and not Saga.pass_lock(SatPass.LOCK_SECONDS * 0.6)
	Saga.pass_over()
	ok = ok and Saga.pass_progress() > 0.5 and Saga.pass_lock(SatPass.LOCK_SECONDS * 0.5)
	_quiet()
	return ok and Saga.complete(3) and NpcManager.decisions.has("lantern_told")

func _chapter4(nodes: int, charter: String, fuel: String) -> bool:
	var ok := Saga.begin(4)
	_quiet()
	if NetGrid.connected_settlements().size() < 3:
		for id in ["hub", "ridge", "market", "university", "hospital", "railyard", "bunker", "maple", "industrial"]:
			if NetSites.SITES.has(id) and not NetGrid.is_built(id):
				r._net_build(id)
		NetGrid.auto_plan() if NetGrid.has_method("auto_plan") else null
		Saga.refresh()
	if not gs.has_flag("c4_three"):
		gs.set_flag("c4_three") # channel planning itself is covered by the network suite
	r._drive("c4_council")
	_quiet()
	ok = ok and qm.is_active("c4_02_shares") and not Saga.adopt_shares()
	r._drive("c4_fuel", [fuel])
	_quiet()
	for g in {"hospital": 5, "harbor": 2, "railyard": 3, "maple": 1, "desk": 1}.keys():
		Saga.set_share(g, {"hospital": 5, "harbor": 2, "railyard": 3, "maple": 1, "desk": 1}[g])
	var trust0 := int(gs.trust.get("leila", 0))
	ok = ok and Saga.adopt_shares() and int(gs.trust.get("leila", 0)) == trust0 + 10 and not Saga.set_share("desk", 2)
	_quiet()
	ok = ok and qm.is_active("c4_03_far") and _research("digital_comm") and not Saga.hf_call("two", "40m", 310.0)["ok"]
	_build("hf_transceiver")
	gs.world["area"] = "home"
	for i in nodes:
		var id: String = Saga.NODE_ORDER[i]
		var done := false
		for h in 24:
			for b in HfBand.BAND_ORDER:
				if not done and Saga.hf_call(id, b, float(Saga.NODES[id]["bearing"]))["ok"]:
					_quiet()
					done = Saga.contacted(id)
			if done:
				break
			gs.game_minutes += 60.0
		ok = ok and done
	ok = ok and Saga.nodes_answered() == 2 + nodes and qm.is_active("c4_04_charter")
	r._drive("c4_charter_vote", [charter])
	_quiet()
	return ok and Saga.complete(4)

func _chapter5(truth: String) -> bool:
	var ok := Saga.begin(5)
	_quiet()
	ok = ok and not Travel.unlocked("level_b") and Saga.interact("door").get("dialogue", "") == "c5_door"
	_give({"keycard_bunker": 1, "relay": 1, "microcontroller": 1})
	r._drive("c5_door", ["Wire it in"])
	_quiet()
	ok = ok and Travel.unlocked("level_b") and inv.total_count("keycard_bunker") == 1
	gs.world["area"] = "level_b"
	gs.set_flag("visited_level_b")
	_quiet()
	ok = ok and qm.is_active("c5_02_bus")
	for id in ["air", "cool", "servers", "lights", "locks"]:
		ok = ok and Saga.bus_switch(id)["ok"]
	_quiet()
	ok = ok and gs.has_flag("c5_power_on") and qm.is_active("c5_03_night")
	for e in Saga.NIGHT:
		gs.set_flag(String(e["flag"]))
	for i in Saga.NIGHT.size():
		var id := String(Saga.NIGHT[i]["id"])
		Saga.night_move(id, i - Saga.night_order().find(id))
	ok = ok and Saga.night_check()["ok"]
	_quiet()
	ok = ok and Saga.interact("archive").get("dialogue", "") == "c5_truth"
	r._drive("c5_truth")
	_quiet()
	r._drive("c5_tell", [truth])
	_quiet()
	return ok and Saga.complete(5) and NpcManager.decisions.has("truth")

func _chapter6(e: String) -> bool:
	var ok := Saga.begin(6)
	_quiet()
	ok = ok and _research("advanced_stations")
	_build("lantern_uplink")
	_give({"fuel_can": 2})
	r._drive("c6_boat", ["Hand over"])
	_quiet()
	ok = ok and Travel.unlocked("platform")
	gs.world["area"] = "platform"
	gs.set_flag("visited_platform")
	ok = ok and NpcManager.dialogue_for("halden") == "c6_halden" and not Saga.site_visible("uplink")
	NpcManager.talk("halden")
	_quiet()
	ok = ok and gs.has_flag("c6_node_one") and Saga.interact("uplink").get("dialogue", "") == "c6_uplink_fit"
	r._drive("c6_uplink_fit")
	_quiet()
	ok = ok and inv.total_count("lantern_uplink") == 0 and Saga.at_uplink() and not Saga.release_open()
	r._drive("c6_roll")
	_quiet()
	ok = ok and Saga.release_open()
	for i in 4:
		Saga.turn_release(i, int(Saga.RELEASE_KEY[i]))
	_quiet()
	ok = ok and Saga.released() and qm.is_active("c6_04_last") and Saga.pass_mode() == ""
	ok = ok and Saga.pick("watch") and Saga.pick(e) and Saga.choice() == e and Saga.pass_mode() == "send"
	ok = ok and Saga.pass_lock(SatPass.LOCK_SECONDS + 1.0)
	_quiet()
	return ok and Saga.complete(6) and Saga.ending() == e

func _play(e: String) -> void:
	_after_ch2("End " + e)
	check(_chapter3(e), "%s: Chapter 3 plays through, ghosts to downlink" % e)
	var nodes := 6 if e == "nine" else 3
	check(_chapter4(nodes, "open" if e != "empty" else "guarded", "hospital" if e == "dawn" else "The train"), "%s: Chapter 4 plays through, council to charter (%d nodes)" % [e, Saga.nodes_answered()])
	check(_chapter5("everyone" if e != "watch" else "council"), "%s: Chapter 5 plays through, the lift to the last recording" % e)
	check(_chapter6(e), "%s: Chapter 6 plays through to the ending" % e)
	if e != "nine":
		check(not Saga.can_pick("nine"), "%s: sharing the keys is closed with %d nodes" % [e, Saga.nodes_answered()])
	check(not Saga.pick("dawn") and Saga.current() == 0 and Saga.available() == 0 and Saga.unfinished_dialogue() == "", "%s: the choice can't be made twice and the story is closed" % e)
	RfManager._sources_changed()
	var on := {}
	for x in RfManager.on_air():
		on[x["id"]] = true
	var after := {"dawn": "after_dawn", "nine": "after_nine", "empty": "after_empty"}
	if e == "watch":
		check(on.has("carrier"), "watch: the carrier keeps counting")
	else:
		check(not on.has("carrier") and on.has(after[e]) and not on.has("ghost_uhf"), "%s: the carrier and its ghosts stop, and new voices take 104.3" % e)
	match e:
		"dawn": check(Saga.feed_bonus_w() > 0.0 and NpcManager.street_feed_watts() >= 60.0, "dawn: the city line carries more power")
		"nine": check(Saga.wear_mult() < 1.0, "nine: nodes wear more slowly")
		"empty": check(Saga.receiver_bonus_db() > 0.0 and NpcManager.receiver_bonus_db() >= 1.5, "empty: receivers hear better")
	var pages := Saga.epilogue()
	var fine := pages.size() >= 9
	for p in pages:
		if String(p["title"]) == "" or String(p["body"]).length() < 40 or String(p["body"]).contains("%"):
			fine = false
	check(fine, "%s: the epilogue has %d finished pages" % [e, pages.size()])
	check(Story.free_roam_text() != "" and Saga.effect_text() != "", "%s: the HUD has something to say afterwards" % e)

func _side_stories() -> void:
	_after_ch2("Side")
	gs.set_flag("dlg_tomas_intro")
	gs.set_flag("dlg_elena_intro")
	check(NpcManager.dialogue_for("tomas") == "s12_start" and NpcManager.dialogue_for("elena") != "s13_start", "Tomas asks about Ines once Rivermouth has answered")
	r._drive("s12_start")
	r._drive("s12_ines")
	check(NpcManager.dialogue_for("tomas") == "s12_tell", "Tomas is waiting for the answer")
	r._drive("s12_tell")
	check(qm.is_completed("s12_the_other_varga") and NpcManager.dialogue_for("tomas") == "tomas_talk", "the two Vargas find each other")
	Saga.begin(3)
	_quiet()
	check(NpcManager.dialogue_for("elena") == "s13_start", "Elena asks about Arjun in Chapter 3")
	r._drive("s13_start")
	r._drive("arjun_intro")
	check(NpcManager.dialogue_for("elena") == "s13_tell", "Elena can be told")
	r._drive("s13_tell")
	check(qm.is_completed("s13_arjun"), "Arjun is found")
	# Met Arjun before hearing about him: Elena must still be able to ask.
	gs.set_flag("c5_power_on")
	for id in Saga.TAPES:
		Saga.take_tape(id)
	check(qm.is_completed("s11_night_tapes") and Saga.tape_count() == 6 and not Saga.take_tape("tape_hill"), "all six night tapes complete the collection once")

func _saves() -> void:
	# A save made before 1.0, right after Chapter 2.
	_after_ch2("Old save")
	gs.chapter = 2
	check(sm.save_game("3"), "a save from the end of Chapter 2 is written")
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("3") and Saga.available() == 3 and Saga.current() == 0, "loading it offers Chapter 3")
	Saga.begin(3)
	_quiet()
	Saga.set_share("hospital", 3)
	gs.world["sat_progress_receive"] = 0.4
	gs.world["c5_order"] = ["found", "push", "carrier", "trip", "mains", "wipe"]
	Saga.bus_switch("air")
	sm.save_game("3")
	sm.reset_all_for_new_game("Other")
	check(sm.load_game("3") and qm.is_active("c3_01_ghosts") and int(Saga.shares()["hospital"]) == 3 and Saga.bus() == ["air"] and String(Saga.night_order()[1]) == "push" and RfManager.is_on("ghost_vhf"), "story progress, plans and puzzles survive saving and loading")
	# Closed during the last conversation of a chapter.
	for m in Saga.CHAPTERS[3]["missions"]:
		qm.active.erase(m)
		if not qm.completed.has(m):
			qm.completed.append(m)
	dm.reset()
	check(Saga.unfinished_dialogue() == "c3_downlink", "a closing scene that was cut short is offered again")
	sm.delete_slot("3")

# ------------------------------------------------------------ in the running game

func _small_buttons(p: Node) -> Array:
	var out: Array = []
	for b in p.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and ((b as Button).size.y < 44.0 or (b as Button).size.x < 44.0):
			out.append((b as Button).text)
	return out

func _wide(p: Node) -> bool:
	return (p as GamePanel).frame.size.x <= 1280.0 and (p as GamePanel).frame.size.y <= 720.0

func _in_game() -> void:
	r.get_tree().root.size = Vector2i(1280, 720)
	var main = load("res://scripts/main.gd").new()
	r.get_tree().root.add_child(main)
	await r.get_tree().process_frame
	main.start_new("3", "Walk")
	await r.create_timer(0.3).timeout
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c.queue_free()
	_quiet()
	gs.set_flag("chapter1_complete")
	r._net_world_ready()
	gs.set_flag("chapter2_complete")
	gs.set_flag("c2_part2_done")
	NpcManager.set_decision("quorum", "relink")
	inv.add_to_storage("df_kit", 1)
	_quiet()
	await r.create_timer(0.2).timeout
	# The card after Chapter 2 leads straight into Chapter 3.
	gs.flags.erase("c2_final_card_shown")
	game._on_dialogue_finished("c2_rivermouth")
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c._finish()
	await r.create_timer(0.9).timeout
	check(qm.is_active("c3_01_ghosts"), "dismissing the Chapter 2 card starts Chapter 3")
	_quiet()
	# Every screen, with everything unlocked.
	for f in ["c3_lna_fitted", "c3_pass_done", "chapter3_complete", "c4_started", "c5_started", "c5_power_on", "c5_timeline", "c5_door_open", "c6_passage"]:
		gs.set_flag(f)
	_quiet()
	inv.add_to_storage("hf_transceiver", 1)
	game.ui.open_panel("workshop_menu")
	await r.create_timer(0.3).timeout
	var texts: Array = []
	for b in game.ui.current_panel.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	check(texts.any(func(t): return t.begins_with("The Lantern file")) and texts.has("Short wave set") and _wide(game.ui.current_panel), "the workshop menu has the Lantern file and the short wave set, and still fits the screen")
	gs.flags.erase("c5_power_on")
	gs.flags.erase("c5_timeline")
	for q in ["c3_01_ghosts"]:
		qm.active.erase(q)
	qm.active.append("c4_02_shares")
	for pn in ["lantern", "dish", "hf", "bus", "evidence"]:
		game.ui.open_panel(pn)
		await r.create_timer(0.35).timeout
		var p = game.ui.current_panel
		var opened: bool = p != null and p.get_meta("panel_name", "") == pn
		var small: Array = _small_buttons(p) if opened else ["(no panel)"]
		check(opened and small.is_empty() and _wide(p), "the %s screen opens, fits, and every button is big enough %s" % [pn, str(small)])
	await r.close_ui(game)
	# Follow a pass on the real screen.
	qm.active.erase("c4_02_shares")
	gs.flags.erase("c3_pass_done")
	qm.active.append("c3_04_pass")
	game.ui.open_panel("dish")
	await r.get_tree().process_frame
	var dish = game.ui.current_panel
	dish.set_process(false)
	dish.auto_tune = true
	dish.start_pass()
	var guard := 0
	while dish.running and guard < 2000:
		guard += 1
		dish.plot.target = SatPass.sky(dish.plot.pass_n, dish.t + 0.4)
		dish.step(0.05)
	await r.get_tree().process_frame
	check(gs.has_flag("c3_pass_done"), "following the satellite on the tracking screen completes the download (%.0f s)" % dish.t if is_instance_valid(dish) else "following the satellite on the tracking screen completes the download")
	_quiet()
	await r.create_timer(0.3).timeout
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c.queue_free()
	await r.close_ui(game)
	# An idle pass earns nothing and the next one costs time.
	gs.flags.erase("c3_pass_done")
	gs.world["sat_progress_receive"] = 0.0
	qm.completed.erase("c3_04_pass")
	qm.active.append("c3_04_pass")
	game.ui.open_panel("dish")
	await r.get_tree().process_frame
	dish = game.ui.current_panel
	dish.set_process(false)
	dish.start_pass()
	guard = 0
	while dish.running and guard < 2000:
		guard += 1
		dish.step(0.05)
	var m0: float = gs.game_minutes
	check(Saga.pass_progress() < 0.35 and not dish.start_btn.disabled, "leaving the dish alone gets almost nothing (%d%%)" % int(Saga.pass_progress() * 100))
	dish.start_pass()
	check(gs.game_minutes >= m0 + SatPass.ORBIT_MIN - 0.1, "waiting for the next pass takes an orbit")
	await r.close_ui(game)
	qm.active.erase("c3_04_pass")
	# The epilogue pages through to the end.
	gs.set_flag("ending_nine")
	game.ui.open_panel("epilogue")
	await r.get_tree().process_frame
	var ep: EpilogueCard = null
	for c in game.ui.root.get_children():
		if c is EpilogueCard:
			ep = c
	var n := ep.pages.size() if ep else 0
	check(ep != null and game.ui.is_blocking(), "the epilogue opens over the game")
	var tall := false
	for i in n - 1:
		ep._finish()
		await r.get_tree().process_frame
		if ep._btn.global_position.y + ep._btn.size.y > 720.0:
			tall = true
	check(ep.page == n - 1 and ep._btn.text == "The end" and not tall, "every page of the epilogue fits, down to The end")
	ep._finish()
	await r.create_timer(0.8).timeout
	check(not game.ui.is_blocking(), "and the game goes on after it")
	gs.flags.erase("ending_nine")
	# Walk to every story place.
	await _places(game)
	sm.delete_slot("3")
	sm.delete_slot("auto")
	main.queue_free()
	await r.get_tree().process_frame

func _places(game) -> void:
	for f in ["rf_located_ghost_uhf", "c5_power_on", "c5_timeline", "c6_met_halden", "bill_radio_working", "tower_online", "read_dn_university_telescope", "visited_underground", "met_asha"]:
		gs.set_flag(f)
	_quiet()
	var crowd: Array = []
	var solid: Array = []
	var missing: Array = []
	var by_district := {}
	for id in Saga.SITES.keys():
		var di := String(Saga.SITES[id]["district"])
		if not by_district.has(di):
			by_district[di] = []
		by_district[di].append(id)
	for di in by_district.keys():
		gs.energy = 100.0
		gs.health = 100.0
		gs.world["area"] = "home"
		await game.travel_to(di)
		await r.create_timer(0.2).timeout
		if game.district == null or game.district.data.id != di:
			missing.append(di)
			continue
		var its: Dictionary = game.district.interactables
		var watch: Array = []
		for id in by_district[di]:
			watch.append("saga_" + id)
		if di in ["earth_station", "level_b", "platform"]:
			watch = its.keys()
		for key in watch:
			if not its.has(key):
				missing.append("%s/%s" % [di, key])
				continue
			for other in its.keys():
				if other != key and its[other].global_position.distance_to(its[key].global_position) < 2.0:
					crowd.append("%s~%s" % [key, other])
			if String(key).begins_with("npc_"):
				continue # a person's own body
			# The spot you stand on to use it has to be free.
			var q := PhysicsShapeQueryParameters3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 0.35
			q.shape = sph
			q.transform = Transform3D(Basis(), its[key].global_position + Vector3(0, 0.9, 0.35))
			for h in game.get_world_3d().direct_space_state.intersect_shape(q, 8):
				if not (h["collider"] is CharacterBody3D):
					solid.append("%s:%s" % [key, String(h["collider"].get_path()).right(70) + str(h["shape"])])
	check(missing.is_empty(), "every story place can be walked to %s" % str(missing))
	check(crowd.is_empty(), "no two things to use sit on top of each other %s" % str(crowd))
	check(solid.is_empty(), "nothing solid blocks a story place %s" % str(solid))
	# Use some of them for real.
	gs.world["area"] = "home"
	gs.energy = 100.0
	await game.travel_to("earth_station")
	await r.close_ui(game)
	await r.interact(game, "saga_dish")
	check(game.ui.current_panel != null and game.ui.current_panel.get_meta("panel_name", "") == "dish", "the dish desk opens the tracking screen")
	await r.close_ui(game)
	await r.interact(game, "saga_tape_hill")
	check(Saga.has_tape("tape_hill") and dm.is_active(), "a night tape plays and is kept")
	_quiet()
	# Walking away from something mid-prompt must clear the prompt.
	game.player.current_target = null
	game.player.position = game.world.interactables["saga_dish"].global_position
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	await r.get_tree().physics_frame
	await r.get_tree().physics_frame
	var seen: Array = [game.player.current_target != null, 0]
	var on_target := func(t): seen[1] = 1 if t == null else 2
	r.A["EventBus"].interact_target_changed.connect(on_target)
	gs.energy = 100.0
	await game.travel_to("home")
	game.player.position = Vector3(500, 0, 500)
	for i in 4:
		await r.get_tree().physics_frame
	r.A["EventBus"].interact_target_changed.disconnect(on_target)
	check(seen[0] and seen[1] == 1, "leaving a place clears its prompt from the screen %s" % str(seen))
	gs.energy = 100.0
	await game.travel_to("earth_station")
	await _bench_fits(game)
	# Turning Level B's power on lights the room you are standing in.
	gs.flags.erase("c5_power_on")
	gs.set_flag("c5_door_open")
	gs.energy = 100.0
	await game.travel_to("level_b")
	game.player.position = DistrictWorld.ORIGIN + Vector3(-5.0, 0.05, -0.5)
	var dark: float = game.world.env.ambient_light_energy
	gs.set_flag("c5_power_on")
	for i in 3:
		await r.get_tree().process_frame
	check(game.world.env.ambient_light_energy > dark * 1.5 and game.district != null and game.player.position.distance_to(DistrictWorld.ORIGIN + Vector3(-5.0, 0.05, -0.5)) < 1.0 and game.world.interactables.has("saga_evidence"), "restoring Level B's power lights it at once and leaves you where you stood")
	gs.energy = 100.0
	await game.travel_to("earth_station")
	await r.close_ui(game)
	await r.interact(game, "rf_site_ghost_uhf")
	check(gs.has_flag("rf_found_ghost_uhf"), "the repeater can be investigated")
	_quiet()
	gs.world["area"] = "home"
	gs.energy = 100.0
	await game.travel_to("platform")
	gs.flags.erase("c6_met_halden")
	await r.interact(game, "npc_halden")
	check(dm.is_active() and dm.current.id == "c6_halden", "Dr. Halden is on the platform and has something to say")
	_quiet()
	await r.get_tree().process_frame
	check(game.world.interactables.has("saga_uplink"), "the uplink rack opens up after meeting her")
	gs.world["area"] = "home"

## Every board, with every blueprint unlocked, on the smallest supported screen.
func _bench_fits(game) -> void:
	r.get_tree().root.size = Vector2i(1280, 720)
	var rm = r.A["ResearchManager"]
	for t in d.techs.keys():
		if not rm.researched.has(t):
			rm.researched.append(t)
	var bad: Array = []
	for b in d.blueprints.keys():
		game.ui.open_panel("bench")
		await r.get_tree().process_frame
		var bench = game.ui.current_panel
		bench._select(b)
		for i in 6:
			await r.get_tree().process_frame
		var view: Rect2 = bench.get_viewport_rect()
		var btn: Rect2 = bench.test_btn.get_global_rect()
		var brd: Rect2 = bench.board.get_global_rect()
		if not view.encloses(btn) or not view.encloses(brd) or brd.size.y < 250.0:
			bad.append("%s %s %s" % [b, btn, brd])
	check(bad.is_empty(), "every board and its test button fit a phone screen %s" % str(bad))
	await r.close_ui(game)
