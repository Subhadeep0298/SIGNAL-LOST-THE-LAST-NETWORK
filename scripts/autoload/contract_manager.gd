## Engineering contract board: offers built from ContractData templates,
## accepted contracts with live objective tracking, optional challenges and
## turn-in rewards. Offers are drawn once per in-game day and only from
## templates whose objectives can actually be completed right now.
extends Node

const MAX_ACTIVE := 3
const MAX_OFFERS := 3

## [{"id", "level"}]
var offers: Array = []
var offers_day := -1
## [{"id", "level", "day", "done": [bool], "base": {}, "challenge_ok": bool}]
var active: Array = []
## template id -> times completed
var completed: Dictionary = {}
var declined: Array = []   # template ids skipped for the current day

func _ready() -> void:
	EventBus.lab_project_completed.connect(_on_lab_done)
	EventBus.area_entered.connect(_on_area)
	EventBus.device_built.connect(func(_b): _refresh())
	EventBus.tech_researched.connect(func(_t): _refresh())
	EventBus.labs_changed.connect(_refresh)
	EventBus.link_established.connect(func(_l): _refresh())
	EventBus.inventory_changed.connect(_refresh)

func reset_new_game() -> void:
	offers = []
	offers_day = -1
	active = []
	completed = {}
	declined = []

func board_unlocked() -> bool:
	return WorkshopManager.labs_unlocked()

func template(id: String) -> ContractData:
	return Data.contracts.get(id)

func level_def(c: Dictionary) -> Dictionary:
	var t := template(String(c["id"]))
	if t == null or t.levels.is_empty():
		return {}
	return t.levels[clampi(int(c["level"]), 0, t.levels.size() - 1)]

## Highest level the player is ready for: engineering skill, plus one with
## an organizer recruited.
func max_level() -> int:
	var lv := GameState.skill_level("engineering") - 1
	if NpcManager.has_perk("organizer"):
		lv += 1
	return clampi(lv, 0, 2)

func reward_mult() -> float:
	return 1.25 if NpcManager.has_perk("organizer") else 1.0

# ------------------------------------------------------------ validation

## True when every objective of this level can be achieved with what the
## player has unlocked now, and the contract isn't already trivially done.
func level_valid(t: ContractData, level: int) -> bool:
	if level < 0 or level >= t.levels.size():
		return false
	var lv: Dictionary = t.levels[level]
	var all_done := true
	for o in lv.get("objectives", []):
		if not objective_possible(o):
			return false
		if not _state_done(o):
			all_done = false
	return not all_done

func objective_possible(o: Dictionary) -> bool:
	match String(o.get("type", "")):
		"lab":
			var p: LabProjectData = Data.lab_projects.get(String(o.get("project", "")))
			return p != null and WorkshopManager.has_lab(p.lab) and Cond.check(p.unlock_if)
		"deliver":
			var item := String(o.get("item", ""))
			if Data.item(item) == null:
				return false
			var src := module_source(item)
			if src != null:
				# A module comes from a design (needs the PCB station) or a repair.
				return WorkshopManager.has_lab(src.lab) and (src.kind == "repair" or WorkshopManager.has_equipment("pcb_assembly"))
			var bp := _blueprint_for(item)
			if bp != "":
				return ResearchManager.is_blueprint_unlocked(bp)
			return true
		"build":
			return Data.blueprint(String(o.get("blueprint", ""))) != null and ResearchManager.is_blueprint_unlocked(String(o["blueprint"]))
		"visit":
			return Data.district(String(o.get("district", ""))) != null and Travel.unlocked(String(o["district"]))
		"research":
			var tid := String(o.get("tech", ""))
			if Data.tech(tid) == null:
				return false
			if ResearchManager.is_researched(tid):
				return true
			var c := ResearchManager.check(tid)
			for r in c.get("reasons", []):
				if String(r).begins_with("Story") or String(r).begins_with("Requires"):
					return false
			return true
		"link":
			return Data.location(String(o.get("location", ""))) != null
		"equip":
			var e := Labs.equipment(String(o.get("equipment", "")))
			return not e.is_empty() and WorkshopManager.has_lab(String(e["room"]))
		"net_node":
			return NetSites.SITES.has(String(o.get("node", ""))) and NetworkManager.tower_repaired()
		"net_pair":
			return NetSites.SITES.has(String(o.get("a", ""))) and NetSites.SITES.has(String(o.get("b", ""))) and NetworkManager.tower_repaired()
		"net_count":
			return int(o.get("n", 0)) > 0 and int(o.get("n", 0)) <= NetSites.settlements().size() and NetworkManager.tower_repaired()
	return false

func module_source(item_id: String) -> LabProjectData:
	for id in Data.lab_projects.keys():
		var p: LabProjectData = Data.lab_projects[id]
		if p.reward_item == item_id:
			return p
	return null

func _blueprint_for(item_id: String) -> String:
	for id in Data.blueprints.keys():
		if Data.blueprint(id).output_item == item_id:
			return id
	return ""

# ------------------------------------------------------------ offers

func refresh_offers(force := false) -> void:
	var today := GameState.day()
	if not force and offers_day == today:
		# Drop offers that stopped being valid (or got accepted elsewhere).
		offers = offers.filter(func(o): return _offer_ok(String(o["id"]), int(o["level"])))
		return
	offers_day = today
	declined = []
	offers = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("contracts:%d:%d" % [today, completed.size()])
	var ids: Array = Data.contracts.keys()
	ids.sort()
	# Shuffle deterministically for the day.
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	for id in ids:
		if offers.size() >= MAX_OFFERS:
			break
		var t := template(id)
		var top := mini(max_level(), t.levels.size() - 1)
		# Prefer the hardest level the player is ready for, else easier ones.
		for lv in range(top, -1, -1):
			if _offer_ok(id, lv):
				offers.append({"id": id, "level": lv})
				break

func _offer_ok(id: String, level: int) -> bool:
	var t := template(id)
	if t == null or is_active(id):
		return false
	if t.manufacturing and not WorkshopManager.has_equipment("mfg_contracts"):
		return false
	if not Cond.check(t.offer_if):
		return false
	return level_valid(t, level)

func current_offers() -> Array:
	if not board_unlocked():
		return []
	refresh_offers()
	return offers

func is_active(id: String) -> bool:
	for c in active:
		if String(c["id"]) == id:
			return true
	return false

func get_active(id: String) -> Dictionary:
	for c in active:
		if String(c["id"]) == id:
			return c
	return {}

func accept(id: String) -> bool:
	if active.size() >= MAX_ACTIVE or is_active(id):
		return false
	var off := {}
	for o in offers:
		if String(o["id"]) == id:
			off = o
	if off.is_empty():
		return false
	var lv := level_def(off)
	var c := {"id": id, "level": int(off["level"]), "day": GameState.day(), "done": [], "base": {}, "challenge_ok": true}
	for o in lv.get("objectives", []):
		var done := false
		if String(o["type"]) == "build":
			c["base"]["build_" + String(o["blueprint"])] = WorkshopManager.built_count(String(o["blueprint"]))
		c["done"].append(done)
	active.append(c)
	offers.erase(off)
	_refresh()
	AudioManager.play_sfx("beep_ok", -4.0)
	EventBus.toast.emit("Contract accepted: %s" % template(id).title, "mission")
	EventBus.contracts_changed.emit()
	return true

func abandon(id: String) -> void:
	var c := get_active(id)
	if c.is_empty():
		return
	active.erase(c)
	EventBus.contracts_changed.emit()

# ------------------------------------------------------------ progress

## Objectives that are about the world's state are checked live; lab and
## visit objectives are recorded when they happen after accepting.
func _state_done(o: Dictionary, c: Dictionary = {}) -> bool:
	match String(o["type"]):
		"deliver":
			return InventoryManager.total_count(String(o["item"])) >= int(o.get("n", 1))
		"research":
			return ResearchManager.is_researched(String(o["tech"]))
		"link":
			return NetworkManager.link_established(String(o["location"]))
		"equip":
			return WorkshopManager.has_equipment(String(o["equipment"]))
		"net_node":
			return NetGrid.connected(String(o["node"])) and NetGrid.service(String(o["node"])) >= 0.5
		"net_pair":
			return NetGrid.connected(String(o["a"])) and NetGrid.connected(String(o["b"]))
		"net_count":
			return NetGrid.connected_settlements().size() >= int(o["n"])
		"build":
			var base := int(c.get("base", {}).get("build_" + String(o["blueprint"]), 0)) if not c.is_empty() else WorkshopManager.built_count(String(o["blueprint"]))
			return WorkshopManager.built_count(String(o["blueprint"])) >= base + int(o.get("n", 1)) if not c.is_empty() else false
	return false

func objective_done(c: Dictionary, i: int) -> bool:
	var objs: Array = level_def(c).get("objectives", [])
	if i >= objs.size():
		return false
	var o: Dictionary = objs[i]
	if String(o["type"]) in ["lab", "visit"]:
		return bool(c["done"][i]) if i < (c["done"] as Array).size() else false
	return _state_done(o, c)

func ready_to_turn_in(c: Dictionary) -> bool:
	var objs: Array = level_def(c).get("objectives", [])
	for i in objs.size():
		if not objective_done(c, i):
			return false
	return true

func challenge_status(c: Dictionary) -> String:
	var ch: Dictionary = level_def(c).get("challenge", {})
	if ch.is_empty():
		return ""
	if not bool(c.get("challenge_ok", true)):
		return "failed"
	if String(ch["type"]) == "deadline" and GameState.day() - int(c["day"]) > int(ch.get("days", 1)):
		return "failed"
	return "ok"

func _on_lab_done(project_id: String, stats: Dictionary) -> void:
	var changed := false
	for c in active:
		var lv := level_def(c)
		var objs: Array = lv.get("objectives", [])
		for i in objs.size():
			var o: Dictionary = objs[i]
			if String(o["type"]) == "lab" and String(o["project"]) == project_id and not bool(c["done"][i]):
				c["done"][i] = true
				changed = true
				var ch: Dictionary = lv.get("challenge", {})
				match String(ch.get("type", "")):
					"first_try":
						if not bool(stats.get("first_try", false)):
							c["challenge_ok"] = false
					"no_burn":
						if int(stats.get("burns", 0)) > 0:
							c["challenge_ok"] = false
					"probes":
						if int(stats.get("probes", 0)) > int(ch.get("max", 3)):
							c["challenge_ok"] = false
					"clean_fix":
						if int(stats.get("swaps", 0)) > 0:
							c["challenge_ok"] = false
	if changed:
		_refresh()

func _on_area(area_id: String) -> void:
	var changed := false
	for c in active:
		var objs: Array = level_def(c).get("objectives", [])
		for i in objs.size():
			var o: Dictionary = objs[i]
			if String(o["type"]) == "visit" and String(o["district"]) == area_id and not bool(c["done"][i]):
				c["done"][i] = true
				changed = true
	if changed:
		_refresh()

var _was_ready := {}
func _refresh() -> void:
	for c in active:
		var r := ready_to_turn_in(c)
		var id := String(c["id"])
		if r and not bool(_was_ready.get(id, false)):
			EventBus.toast.emit("Contract ready to hand in: %s" % template(id).title, "mission")
		_was_ready[id] = r
	EventBus.contracts_changed.emit()

## Hand in: deliveries are taken, rewards (and the challenge bonus) given.
func turn_in(id: String) -> Dictionary:
	var c := get_active(id)
	if c.is_empty() or not ready_to_turn_in(c):
		return {}
	var lv := level_def(c)
	var t := template(id)
	var cost := {}
	for o in lv.get("objectives", []):
		if String(o["type"]) == "deliver":
			cost[String(o["item"])] = int(cost.get(String(o["item"]), 0)) + int(o.get("n", 1))
	if not InventoryManager.has_all(cost):
		return {}
	InventoryManager.consume_all(cost)
	var bonus := challenge_status(c) == "ok"
	var given := _give(t.client, lv.get("rewards", {}))
	if bonus:
		var extra := _give(t.client, lv.get("challenge", {}).get("bonus", {}))
		for k in extra.keys():
			given[k] = int(given.get(k, 0)) + int(extra[k])
	active.erase(c)
	_was_ready.erase(id)
	completed[id] = int(completed.get(id, 0)) + 1
	GameState.set_flag("contract_done_" + id)
	AudioManager.play_sfx("quest_complete")
	EventBus.contract_completed.emit(id)
	EventBus.contracts_changed.emit()
	return {"items": given, "bonus": bonus}

func _give(client: String, r: Dictionary) -> Dictionary:
	var got := {}
	var m := reward_mult()
	for k in r.get("items", {}).keys():
		var n := int(ceil(int(r["items"][k]) * m))
		if n <= 0 or Data.item(String(k)) == null:
			continue
		var added := InventoryManager.add(String(k), n, false)
		if added < n:
			InventoryManager.add_to_storage(String(k), n - added)
		got[String(k)] = n
	for s in r.get("xp", {}).keys():
		GameState.add_xp(String(s), int(round(int(r["xp"][s]) * m)))
	if int(r.get("trust", 0)) != 0 and client != "":
		GameState.change_trust(client, int(r["trust"]))
	if int(r.get("credit", 0)) > 0 and client != "":
		var st := NpcManager.trader_state(client)
		if not st.is_empty() and not Data.character(client).stock.is_empty():
			st["credit"] = int(st["credit"]) + int(round(int(r["credit"]) * m))
			got["_credit"] = int(round(int(r["credit"]) * m))
	return got

## Plain-language line for an objective, with progress.
func objective_text(c: Dictionary, i: int) -> String:
	var o: Dictionary = level_def(c).get("objectives", [])[i]
	return describe_objective(o, c)

func describe_objective(o: Dictionary, c: Dictionary = {}) -> String:
	match String(o["type"]):
		"lab":
			var p: LabProjectData = Data.lab_projects.get(String(o["project"]))
			return "%s %s in the %s" % ["Repair:" if p.kind == "repair" else "Design:", p.title, Labs.room(p.lab)["name"].to_lower()]
		"deliver":
			var n := int(o.get("n", 1))
			return "Hand over %d x %s (have %d)" % [n, Data.item_name(String(o["item"])), InventoryManager.total_count(String(o["item"]))]
		"build":
			return "Build %s at the bench" % Data.blueprint(String(o["blueprint"])).display_name
		"visit":
			return "Go to %s" % Data.district(String(o["district"])).display_name
		"research":
			return "Research %s" % Data.tech(String(o["tech"])).display_name
		"link":
			return "Establish the link to %s" % Data.location(String(o["location"])).display_name
		"equip":
			return "Install the %s" % String(Labs.equipment(String(o["equipment"]))["name"]).to_lower()
		"net_node":
			return "Put %s on the network with good service" % String(NetSites.site(String(o["node"]))["name"])
		"net_pair":
			return "Connect %s and %s at the same time" % [String(NetSites.site(String(o["a"]))["name"]), String(NetSites.site(String(o["b"]))["name"])]
		"net_count":
			return "Have %d settlements on the network at once (now %d)" % [int(o["n"]), NetGrid.connected_settlements().size()]
	return "?"

func reward_text(r: Dictionary) -> String:
	var parts: Array = []
	var m := reward_mult()
	for k in r.get("items", {}).keys():
		parts.append("%d x %s" % [int(ceil(int(r["items"][k]) * m)), Data.item_name(String(k))])
	for s in r.get("xp", {}).keys():
		parts.append("%d %s XP" % [int(round(int(r["xp"][s]) * m)), String(s)])
	if int(r.get("credit", 0)) > 0:
		parts.append("%d trade credit" % int(round(int(r["credit"]) * m)))
	if int(r.get("trust", 0)) > 0:
		parts.append("trust +%d" % int(r["trust"]))
	return ", ".join(parts)

func get_save_data() -> Dictionary:
	return {"offers": offers, "offers_day": offers_day, "active": active, "completed": completed}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	offers_day = int(d.get("offers_day", -1))
	for o in d.get("offers", []):
		if template(String(o.get("id", ""))) != null:
			offers.append({"id": String(o["id"]), "level": int(o.get("level", 0))})
	for c in d.get("active", []):
		if template(String(c.get("id", ""))) == null:
			continue
		var cc := {"id": String(c["id"]), "level": int(c.get("level", 0)), "day": int(c.get("day", GameState.day())),
			"done": c.get("done", []), "base": c.get("base", {}), "challenge_ok": bool(c.get("challenge_ok", true))}
		var n: int = (level_def(cc).get("objectives", []) as Array).size()
		while (cc["done"] as Array).size() < n:
			cc["done"].append(false)
		active.append(cc)
	for k in d.get("completed", {}).keys():
		completed[String(k)] = int(d["completed"][k])
