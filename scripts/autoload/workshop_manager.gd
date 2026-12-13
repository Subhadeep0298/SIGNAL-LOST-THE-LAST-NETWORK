## Devices built at the bench, installed equipment, workshop upgrades and
## the lab annex: its rooms, instruments and circuit projects.
extends Node

var devices_built: Dictionary = {}   # blueprint_id -> count
var installed: Dictionary = {}       # slot -> item id, e.g. {"receiver": "fm_receiver"}
## In-progress assembly per blueprint so the player can leave the bench.
var assemblies: Dictionary = {}
## Lab annex (0.6).
var labs: Array = []                 # room ids built
var equipment: Array = []            # equipment ids installed
## project id -> {"done": n, "attempts": n, "probes": n, "burns": n,
##  "fault": index into faults (repair), "picks": last choices, "swapped": [ids]}
var projects: Dictionary = {}
var packs := 0                       # Li-ion packs wired into the bank
var shed := false                    # energy monitor has switched loads off
var shed_prev: Dictionary = {}
## Automation (0.10): task id -> specialist id, last game hour run, a short
## log and how many times each task has done its job.
var crew: Dictionary = {}
var auto_hour: int = Automation.UNSET
var auto_log: Array = []
var auto_stats: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func reset_new_game() -> void:
	devices_built = {}
	installed = {}
	assemblies = {}
	labs = []
	equipment = []
	projects = {}
	packs = 0
	shed = false
	shed_prev = {}
	crew = {}
	auto_hour = Automation.UNSET
	auto_log = []
	auto_stats = {}

func built_count(bp_id: String) -> int:
	return int(devices_built.get(bp_id, 0))

func has_installed(slot: String) -> bool:
	return installed.has(slot)

## Called by the bench after a successful test.
func complete_build(bp: BlueprintData, used: Dictionary) -> bool:
	# Verify and consume components plus extra materials (bag first, then storage).
	# Both are checked together: the Yagi's mechanical parts used to be skipped
	# silently when missing, so the antenna could be built for free.
	var cost := used.duplicate()
	for k in bp.extra_cost.keys():
		cost[k] = int(cost.get(k, 0)) + int(bp.extra_cost[k])
	if not InventoryManager.has_all(cost):
		var missing: Array = []
		for k in cost.keys():
			if InventoryManager.total_count(k) < int(cost[k]):
				missing.append("%s (%d/%d)" % [Data.item_name(k), InventoryManager.total_count(k), int(cost[k])])
		EventBus.toast.emit("Missing materials to finish the build: " + ", ".join(missing), "warning")
		return false
	InventoryManager.consume_all(cost)
	devices_built[bp.id] = built_count(bp.id) + 1
	assemblies.erase(bp.id)
	var added := InventoryManager.add(bp.output_item, 1, false)
	if added == 0:
		InventoryManager.add_to_storage(bp.output_item, 1)
		EventBus.toast.emit("%s placed in workshop storage (backpack full)." % Data.item_name(bp.output_item), "item")
	GameState.add_xp("engineering", int(round(bp.xp_reward * NpcManager.build_xp_mult())))
	GameState.set_flag("built_" + bp.id)
	EventBus.device_built.emit(bp.id)
	return true

func install(slot: String, item_id: String) -> bool:
	if not InventoryManager.consume(item_id, 1):
		return false
	installed[slot] = item_id
	AudioManager.play_sfx("relay_click")
	GameState.set_flag("installed_" + slot)
	return true

func get_save_data() -> Dictionary:
	return {"built": devices_built, "installed": installed, "assemblies": assemblies,
		"labs": labs, "equipment": equipment, "projects": projects, "packs": packs,
		"shed": shed, "shed_prev": shed_prev,
		"crew": crew, "auto_hour": auto_hour, "auto_log": auto_log, "auto_stats": auto_stats}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	for k in d.get("built", {}).keys():
		devices_built[String(k)] = int(d["built"][k])
	installed = d.get("installed", {})
	assemblies = d.get("assemblies", {})
	# Lab annex: saves from before 0.6 simply have none of it yet.
	for id in d.get("labs", []):
		if Labs.ROOMS.has(String(id)) and not labs.has(String(id)):
			labs.append(String(id))
	for id in d.get("equipment", []):
		if Labs.EQUIPMENT.has(String(id)) and not equipment.has(String(id)):
			equipment.append(String(id))
	var pr: Dictionary = d.get("projects", {})
	for k in pr.keys():
		var st: Dictionary = pr[k]
		projects[String(k)] = {"done": int(st.get("done", 0)), "attempts": int(st.get("attempts", 0)),
			"probes": int(st.get("probes", 0)), "burns": int(st.get("burns", 0)), "fault": int(st.get("fault", -1)),
			"picks": st.get("picks", {}), "swapped": st.get("swapped", [])}
	packs = clampi(int(d.get("packs", 0)), 0, Labs.MAX_PACKS)
	shed = bool(d.get("shed", false))
	shed_prev = d.get("shed_prev", {})
	# Automation: saves from before 0.10 have none, so nobody is on a task.
	var cr: Dictionary = d.get("crew", {})
	for k in cr.keys():
		if Automation.TASKS.has(String(k)):
			crew[String(k)] = String(cr[k])
	auto_hour = int(d.get("auto_hour", Automation.UNSET))
	for e in d.get("auto_log", []):
		if e is Dictionary:
			auto_log.append({"time": String(e.get("time", "")), "text": String(e.get("text", ""))})
	var st: Dictionary = d.get("auto_stats", {})
	for k in st.keys():
		auto_stats[String(k)] = int(st[k])

# ------------------------------------------------------------ lab annex

func has_lab(id: String) -> bool:
	return labs.has(id)

func has_equipment(id: String) -> bool:
	return equipment.has(id)

func labs_unlocked() -> bool:
	return GameState.has_flag("workshop_powered") or not labs.is_empty()

## Why a room can't be built yet, or "".
func lab_blocker(id: String) -> String:
	var r := Labs.room(id)
	if r.is_empty():
		return "Unknown room."
	if has_lab(id):
		return "Already built."
	if not Cond.check(r["req"]):
		return "Needs " + Cond.describe(r["req"]) + "."
	if not InventoryManager.has_all(r["cost"]):
		return "Needs " + Labs.cost_text(r["cost"]) + "."
	return ""

func build_lab(id: String) -> bool:
	if lab_blocker(id) != "":
		return false
	InventoryManager.consume_all(Labs.room(id)["cost"])
	labs.append(id)
	GameState.add_xp("engineering", 30)
	GameState.set_flag("lab_" + id)
	AudioManager.play_sfx("relay_click")
	EventBus.labs_changed.emit()
	EventBus.power_changed.emit()
	EventBus.toast.emit("%s is set up." % Labs.room(id)["name"], "mission")
	return true

func equipment_blocker(id: String) -> String:
	var e := Labs.equipment(id)
	if e.is_empty():
		return "Unknown equipment."
	if has_equipment(id):
		return "Installed."
	if not has_lab(String(e["room"])):
		return "Build the %s first." % Labs.room(String(e["room"]))["name"]
	if not InventoryManager.has_all(e["cost"]):
		return "Needs " + Labs.cost_text(e["cost"]) + "."
	return ""

func install_equipment(id: String) -> bool:
	if equipment_blocker(id) != "":
		return false
	InventoryManager.consume_all(Labs.equipment(id)["cost"])
	equipment.append(id)
	GameState.add_xp("engineering", 15)
	GameState.set_flag("equip_" + id)
	AudioManager.play_sfx("relay_click")
	EventBus.labs_changed.emit()
	# Several instruments change power or radio numbers.
	EventBus.power_changed.emit()
	EventBus.network_changed.emit()
	EventBus.toast.emit("%s installed." % Labs.equipment(id)["name"], "item")
	return true

## Watts the labs draw while their circuit is on.
func lab_load_watts() -> float:
	var w := 0.0
	for id in labs:
		w += float(Labs.room(id).get("load", 0.0))
	return w

func labs_powered() -> bool:
	return not labs.is_empty() and ResourceManager.circuit_on("labs")

# ---- gameplay effects of the instruments

func battery_mult() -> float:
	var m := 1.0 + 0.25 * packs
	if has_equipment("battery_tester"):
		m *= 1.1
	return m

func solar_mult() -> float:
	return 1.4 if has_equipment("solar_array") else 1.0

func antenna_bonus_db(antenna_id: String) -> float:
	var b := 0.0
	if antenna_id != "telescopic" and has_equipment("network_analyzer"):
		b += 1.0
	if antenna_id == "yagi" and has_equipment("antenna_range"):
		b += 1.5
	return b

func receiver_bonus_db() -> float:
	var b := 1.0 if has_equipment("rx_test") else 0.0
	if has_equipment("spectrum_analyzer"):
		b += 0.5
	return b

func max_tx_w() -> float:
	return 20.0 if has_equipment("rf_amp_bench") else 10.0

## Called every power tick: the energy monitor (or a crew member on power
## watch) sheds lights and labs before the battery runs flat, and restores
## them once it has recovered. Also runs the hourly automation.
func energy_monitor_tick() -> void:
	Automation.tick()
	var th := Automation.shed_thresholds()
	if th.is_empty() or not ResourceManager.main_breaker:
		return
	var pct := ResourceManager.battery_percent()
	var who := "Energy monitor" if not Automation.active("power_watch") else Automation._name(Automation.assigned("power_watch"))
	if not shed and pct < float(th[0]):
		shed = true
		shed_prev = {}
		for c in ["lights", "labs"]:
			shed_prev[c] = bool(ResourceManager.circuits.get(c, false))
			ResourceManager.circuits[c] = false
		EventBus.toast.emit("%s: battery low, lights and labs switched off to save power." % who, "warning")
		if Automation.active("power_watch"):
			Automation.log_line("%s switched off lights and labs at %d%%." % [who, int(pct)])
		EventBus.power_changed.emit()
	elif shed and pct > float(th[1]):
		shed = false
		for c in shed_prev.keys():
			ResourceManager.circuits[c] = bool(shed_prev[c])
		shed_prev = {}
		EventBus.toast.emit("%s: battery recovered, loads restored." % who, "info")
		if Automation.active("power_watch"):
			Automation.log_line("%s switched the loads back on at %d%%." % [who, int(pct)])
		EventBus.power_changed.emit()

# ---- bench actions

func charge_flat_battery() -> String:
	if not has_equipment("charging_station"):
		return "Install the charging station first."
	if not labs_powered():
		return "The labs have no power."
	if InventoryManager.total_count("battery_9v_flat") <= 0:
		return "You have no flat 9 V batteries."
	if ResourceManager.battery_wh < 20.0 + ResourceManager.battery_capacity() * 0.05:
		return "The battery bank is too low to spare 20 Wh."
	InventoryManager.consume("battery_9v_flat", 1)
	ResourceManager.battery_wh -= 20.0
	_give("battery_9v", 1)
	EventBus.power_tick.emit()
	return ""

func assemble_pack() -> String:
	if not has_equipment("pack_assembly"):
		return "Install pack assembly first."
	var cost := {"li_ion_cell": 4, "copper_wire": 1}
	if not InventoryManager.has_all(cost):
		return "Needs " + Labs.cost_text(cost) + "."
	InventoryManager.consume_all(cost)
	_give("li_battery_pack", 1)
	GameState.add_xp("power", 10)
	return ""

func install_pack() -> String:
	if not has_equipment("pack_assembly"):
		return "Install pack assembly first."
	if packs >= Labs.MAX_PACKS:
		return "The bank already holds %d packs." % Labs.MAX_PACKS
	if not InventoryManager.consume("li_battery_pack", 1):
		return "You have no Li-ion battery pack."
	packs += 1
	EventBus.power_changed.emit()
	return ""

## Sorting needs the bins, or Electronics 3 to do it by hand.
func can_sort() -> bool:
	return has_equipment("sorting_bins") or Skills.has("hand_sort")

func sort_scrap(to_storage := false) -> Array:
	if not can_sort() or not InventoryManager.consume("circuit_board_scrap", 2):
		return []
	var out: Array = []
	var total := 0
	for k in Labs.SORT_YIELD.keys():
		total += int(Labs.SORT_YIELD[k])
	for n in 3:
		var r := _rng.randi_range(1, total)
		for k in Labs.SORT_YIELD.keys():
			r -= int(Labs.SORT_YIELD[k])
			if r <= 0:
				out.append(k)
				if to_storage:
					InventoryManager.add_to_storage(k, 1)
				else:
					_give(k, 1)
				break
	if not to_storage:
		GameState.add_xp("electronics", 4)
	return out

func etch_pcb() -> String:
	if not has_equipment("pcb_production"):
		return "Install PCB production first."
	var cost := {"copper_wire": 2, "circuit_board_scrap": 1}
	if not InventoryManager.has_all(cost):
		return "Needs " + Labs.cost_text(cost) + "."
	InventoryManager.consume_all(cost)
	_give("pcb_blank", 1)
	return ""

func _give(id: String, n: int) -> void:
	var added := InventoryManager.add(id, n, false)
	if added < n:
		InventoryManager.add_to_storage(id, n - added)

# ---- circuit projects

func project(id: String) -> LabProjectData:
	return Data.lab_projects.get(id)

func project_state(id: String) -> Dictionary:
	if not projects.has(id):
		projects[id] = {"done": 0, "attempts": 0, "probes": 0, "burns": 0, "fault": -1, "picks": {}, "swapped": []}
	return projects[id]

func project_done(id: String) -> int:
	return int(projects.get(id, {}).get("done", 0))

## Projects whose lab is built, in level order.
func available_projects(lab_id := "") -> Array:
	var out: Array = []
	for id in Data.lab_projects.keys():
		var p: LabProjectData = Data.lab_projects[id]
		if (lab_id == "" or p.lab == lab_id) and has_lab(p.lab) and Cond.check(p.unlock_if):
			out.append(p)
	out.sort_custom(func(a, b): return a.level < b.level or (a.level == b.level and a.id < b.id))
	return out

func missing_equipment(p: LabProjectData) -> Array:
	var out: Array = []
	for e in p.needs:
		if not has_equipment(String(e)):
			out.append(String(Labs.equipment(String(e)).get("name", e)))
	return out

## Why the project can't be worked on, or "".
func project_blocker(p: LabProjectData) -> String:
	if not has_lab(p.lab):
		return "Build the %s first." % Labs.room(p.lab)["name"]
	var miss := missing_equipment(p)
	if not miss.is_empty():
		return "Needs: " + ", ".join(miss) + "."
	if not labs_powered():
		return "Switch on the LABS circuit in the power station."
	return ""

## The hidden fault of a repair job; a new one is drawn each time it's fixed.
func current_faults(p: LabProjectData) -> Array:
	if p.kind != "repair" or p.faults.is_empty():
		return []
	var st := project_state(p.id)
	if int(st["fault"]) < 0 or int(st["fault"]) >= p.faults.size():
		var seed_v := hash("%s:%d:%d" % [p.id, int(st["done"]), GameState.day()])
		st["fault"] = absi(seed_v) % p.faults.size()
		st["swapped"] = []
	return [p.faults[int(st["fault"])]]

func record_probe(id: String) -> void:
	var st := project_state(id)
	st["probes"] = int(st["probes"]) + 1

## Power up a design with the player's picks. Returns LabRunner's result plus
## "lost": parts that burnt out (no programmable supply).
func test_design(p: LabProjectData, picks: Dictionary) -> Dictionary:
	var st := project_state(p.id)
	st["attempts"] = int(st["attempts"]) + 1
	st["picks"] = picks.duplicate()
	var res := LabRunner.evaluate(p, picks, [])
	res["lost"] = []
	if not res["burnt"].is_empty():
		st["burns"] = int(st["burns"]) + 1
		if not has_equipment("prog_psu"):
			for eid in res["burnt"]:
				var it := _element_item(p, String(eid))
				if it != "" and InventoryManager.total_count(it) > 0:
					InventoryManager.consume(it, 1)
					res["lost"].append(it)
		AudioManager.play_sfx("spark", -4.0)
	if res["pass"]:
		res["reward"] = _complete(p)
	return res

## Swap a part on a repair job. Uses one replacement part if the element has
## one. Fixing the faulty part completes the job.
func replace_part(p: LabProjectData, element_id: String) -> Dictionary:
	var st := project_state(p.id)
	var faults := current_faults(p)
	if faults.is_empty():
		return {"ok": false, "error": "Nothing to repair."}
	var it := _element_item(p, element_id)
	if it != "":
		if InventoryManager.total_count(it) <= 0:
			return {"ok": false, "error": "You need a %s to replace it." % Data.item_name(it)}
		InventoryManager.consume(it, 1)
	st["attempts"] = int(st["attempts"]) + 1
	if String(faults[0]["id"]) != element_id:
		var sw: Array = st["swapped"]
		if not sw.has(element_id):
			sw.append(element_id)
		return {"ok": true, "fixed": false}
	var check := LabRunner.evaluate(p, {}, [])
	var out := {"ok": true, "fixed": check["pass"]}
	if check["pass"]:
		out["reward"] = _complete(p)
	return out

func _element_item(p: LabProjectData, element_id: String) -> String:
	for e in p.netlist:
		if String(e["id"]) == element_id:
			return String(e.get("item", ""))
	return ""

## Rewards for a finished project. First completion gives full XP; repeats
## (repairs draw a new fault) a quarter. Designs only produce a module with
## the PCB assembly station; repairs always hand back the fixed board.
func _complete(p: LabProjectData) -> Dictionary:
	var st := project_state(p.id)
	var first := int(st["done"]) == 0
	var stats := {"attempts": int(st["attempts"]), "probes": int(st["probes"]), "burns": int(st["burns"]),
		"first_try": int(st["attempts"]) <= 1, "swaps": (st["swapped"] as Array).size()}
	st["done"] = int(st["done"]) + 1
	st["attempts"] = 0
	st["probes"] = 0
	st["burns"] = 0
	st["fault"] = -1
	st["swapped"] = []
	var xp := p.xp if first else maxi(5, p.xp / 4)
	GameState.add_xp(p.skill, xp)
	var reward := {"xp": xp, "skill": p.skill, "item": "", "first": first}
	var make := p.reward_item != "" and (p.kind == "repair" or has_equipment("pcb_assembly"))
	if make and p.kind == "design" and not first:
		make = false   # repeats of a design come from the assembly line
	if make and p.kind == "design" and not InventoryManager.has_all(p.parts):
		make = false
		reward["need_parts"] = true
	if make:
		if p.kind == "design":
			InventoryManager.consume_all(p.parts)
		_give(p.reward_item, 1)
		reward["item"] = p.reward_item
	GameState.set_flag("lab_done_" + p.id)
	AudioManager.play_sfx("quest_complete", -4.0)
	EventBus.lab_project_completed.emit(p.id, stats)
	return reward

## Assembly line: build another module from a finished design.
func make_another(p: LabProjectData) -> String:
	if not has_equipment("assembly_line"):
		return "Install equipment assembly first."
	if project_done(p.id) <= 0:
		return "Finish the design first."
	if p.reward_item == "" or p.kind != "design":
		return "Nothing to make."
	if not InventoryManager.has_all(p.parts):
		return "Needs " + Labs.cost_text(p.parts) + "."
	InventoryManager.consume_all(p.parts)
	_give(p.reward_item, 1)
	GameState.add_xp("engineering", 5)
	EventBus.module_made.emit(p.reward_item)
	return ""
