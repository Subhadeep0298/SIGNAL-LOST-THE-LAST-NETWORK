## Workshop automation (0.10): routines a recruited specialist can be put
## on. Each one unlocks with a skill ability (see Skills) plus the
## equipment it runs on, and does real work while you're away: charging,
## sorting, watching the power, watching the network, servicing nodes.
##
## State (who is on what, the log) lives in WorkshopManager's save data.
class_name Automation
extends RefCounted

const ORDER := ["charging", "sorting", "power_watch", "net_watch", "maintenance"]

const TASKS := {
	"charging": {"name": "Battery charging", "ability": "auto_charge",
		"needs": "charging_station", "needs_text": "the charging station",
		"crew": ["asha", "tomas", "elena"],
		"about": "Recharges one flat 9 V battery an hour from the workshop bank while it's above half full. Charged batteries go to storage."},
	"sorting": {"name": "Component sorting", "ability": "auto_sort",
		"needs": "sorting_bins", "needs_text": "the component sorting bins",
		"crew": ["asha", "leila", "elena"],
		"about": "Every four hours sorts 2 circuit board scraps into 3 useful parts, straight into storage."},
	"power_watch": {"name": "Power monitoring", "ability": "power_watch",
		"needs": "", "needs_text": "",
		"crew": ["asha", "tomas", "sam"],
		"about": "Switches lights and labs off when the bank drops below 30% and back on above 50%, so the radio never goes dark. Keeps a running forecast."},
	"net_watch": {"name": "Network monitoring", "ability": "net_watch",
		"needs": "hub", "needs_text": "the network hub",
		"crew": ["sam", "noor", "elena"],
		"about": "Listens to every node. A fault is reported the moment it happens, with the part it needs, and worn nodes are flagged early."},
	"maintenance": {"name": "Equipment maintenance", "ability": "auto_maint",
		"needs": "node", "needs_text": "a node out in the city",
		"crew": ["tomas", "noor", "leila"],
		"about": "Each morning at 09:00 services the most worn node below 70%, using service parts from your bag or storage."},
}

const CHARGE_WH := 20.0
const CHARGE_MIN_PCT := 50.0
const SORT_EVERY_HOURS := 4
const MAINT_HOUR := 9
const MAINT_BELOW := 70.0
const WATCH_SHED_PCT := 30.0
const WATCH_RESTORE_PCT := 50.0
const MAX_CATCHUP_HOURS := 24
const LOG_SIZE := 12
## auto_hour before the first tick of a game.
const UNSET := -1000000

static func task(id: String) -> Dictionary:
	return TASKS.get(id, {})

## Why a task can't run yet ("" when it is unlocked).
static func blocker(id: String) -> String:
	var t := task(id)
	if t.is_empty():
		return "Unknown task."
	var ab := String(t["ability"])
	if not Skills.has(ab):
		return "Needs %s (%s)." % [Skills.requirement(ab), String(Skills.ability(ab)["name"])]
	match String(t["needs"]):
		"":
			pass
		"hub":
			if not NetGrid.hub_installed:
				return "Needs %s." % String(t["needs_text"])
		"node":
			if _built_nodes().is_empty():
				return "Needs %s." % String(t["needs_text"])
		_:
			if not WorkshopManager.has_equipment(String(t["needs"])):
				return "Needs %s." % String(t["needs_text"])
	return ""

static func unlocked(id: String) -> bool:
	return blocker(id) == ""

static func unlocked_count() -> int:
	var n := 0
	for id in ORDER:
		if unlocked(id):
			n += 1
	return n

static func assigned(id: String) -> String:
	return String(WorkshopManager.crew.get(id, ""))

static func task_of(npc: String) -> String:
	for id in WorkshopManager.crew.keys():
		if String(WorkshopManager.crew[id]) == npc:
			return String(id)
	return ""

static func can_staff(id: String, npc: String) -> bool:
	return task(id).has("crew") and (task(id)["crew"] as Array).has(npc) and NpcManager.is_recruited(npc)

## Recruited people who could take this task (free or not).
static func candidates(id: String) -> Array:
	var out: Array = []
	for npc in task(id).get("crew", []):
		if NpcManager.is_recruited(String(npc)):
			out.append(String(npc))
	return out

## Put someone on a task (moving them off any other). Returns "" or why not.
static func assign(id: String, npc: String) -> String:
	if not unlocked(id):
		return blocker(id)
	if not can_staff(id, npc):
		return "%s can't do that job." % _name(npc)
	var other := task_of(npc)
	if other != "":
		WorkshopManager.crew.erase(other)
	WorkshopManager.crew[id] = npc
	log_line("%s is on %s." % [_name(npc), String(task(id)["name"]).to_lower()])
	EventBus.crew_changed.emit()
	return ""

static func unassign(id: String) -> void:
	if WorkshopManager.crew.has(id):
		var npc := assigned(id)
		WorkshopManager.crew.erase(id)
		log_line("%s stopped %s." % [_name(npc), String(task(id)["name"]).to_lower()])
		EventBus.crew_changed.emit()

## Running: unlocked and staffed by someone who can do it.
static func active(id: String) -> bool:
	var npc := assigned(id)
	return npc != "" and can_staff(id, npc) and unlocked(id)

static func log_line(text: String) -> void:
	WorkshopManager.auto_log.append({"time": GameState.clock_string(), "text": text})
	while WorkshopManager.auto_log.size() > LOG_SIZE:
		WorkshopManager.auto_log.pop_front()

static func _name(npc: String) -> String:
	var c: CharacterData = Data.character(npc)
	if c == null:
		return npc
	var first := c.display_name.get_slice(" ", 0)
	# "Dr. Leila Okoye" is Leila.
	return c.display_name.get_slice(" ", 1) if first.ends_with(".") else first

static func _built_nodes() -> Array:
	var out: Array = []
	for nid in NetGrid.nodes.keys():
		if NetGrid.is_built(String(nid)) and String(nid) != "hub":
			out.append(String(nid))
	return out

static func hour_index() -> int:
	return int(floor(GameState.game_minutes / 60.0))

## Called every second from the power tick. Runs each whole game hour that
## has passed since the last call (capped, so a long sleep doesn't flood).
static func tick() -> void:
	var now := hour_index()
	if WorkshopManager.auto_hour == UNSET or WorkshopManager.auto_hour > now:
		WorkshopManager.auto_hour = now
		return
	if now - WorkshopManager.auto_hour > MAX_CATCHUP_HOURS:
		WorkshopManager.auto_hour = now - MAX_CATCHUP_HOURS
	var changed := false
	while WorkshopManager.auto_hour < now:
		WorkshopManager.auto_hour += 1
		if run_hour(WorkshopManager.auto_hour):
			changed = true
	if changed:
		EventBus.crew_changed.emit()

## One game hour of automation. Returns true when something happened.
static func run_hour(h: int) -> bool:
	var did := false
	if active("charging"):
		did = charge_one() or did
	if active("sorting") and h % SORT_EVERY_HOURS == 0:
		did = sort_once() or did
	if active("maintenance") and (h + 6) % 24 == MAINT_HOUR:
		did = maintain_once() or did
	if Story.hourly(h):
		did = true
	return did

static func charge_one() -> bool:
	if InventoryManager.total_count("battery_9v_flat") <= 0 or not ResourceManager.main_breaker:
		return false
	if ResourceManager.battery_percent() < CHARGE_MIN_PCT:
		return false
	InventoryManager.consume("battery_9v_flat", 1)
	ResourceManager.battery_wh = maxf(ResourceManager.battery_wh - CHARGE_WH, 0.0)
	InventoryManager.add_to_storage("battery_9v", 1)
	_bump("charging")
	log_line("%s charged a 9 V battery (in storage)." % _name(assigned("charging")))
	EventBus.power_tick.emit()
	return true

static func sort_once() -> bool:
	if InventoryManager.total_count("circuit_board_scrap") < 2:
		return false
	var got := WorkshopManager.sort_scrap(true)
	if got.is_empty():
		return false
	var names: Array = []
	for g in got:
		names.append(Data.item_name(String(g)))
	_bump("sorting")
	log_line("%s sorted scrap: %s (in storage)." % [_name(assigned("sorting")), ", ".join(names)])
	return true

## The most worn node that needs it, or "".
static func most_worn() -> String:
	var best := ""
	var low := MAINT_BELOW
	for nid in _built_nodes():
		if NetGrid.fault(nid) != "":
			continue
		var c := NetGrid.condition(nid)
		if c < low:
			low = c
			best = nid
	return best

static func maintain_once() -> bool:
	var nid := most_worn()
	if nid == "":
		return false
	var cost := NetGrid.service_cost()
	if not InventoryManager.has_all(cost):
		log_line("%s wanted to service %s but there are no service parts." % [_name(assigned("maintenance")), NetSites.site(nid)["name"]])
		return true
	InventoryManager.consume_all(cost)
	NetGrid.nodes[nid]["condition"] = 100.0
	NetGrid.warned.erase(nid)
	_bump("maintenance")
	log_line("%s serviced %s." % [_name(assigned("maintenance")), NetSites.site(nid)["name"]])
	NetGrid._status_changed()
	return true

## Power watch thresholds, or [] when nothing is watching the battery.
static func shed_thresholds() -> Array:
	if active("power_watch"):
		return [WATCH_SHED_PCT, WATCH_RESTORE_PCT]
	if WorkshopManager.has_equipment("energy_monitor"):
		return [12.0, 25.0]
	return []

## Hours until the bank is flat at today's balance, or -1 when it isn't
## draining.
static func hours_left() -> float:
	var net := ResourceManager.solar_watts() + NpcManager.street_feed_watts() - ResourceManager.load_watts()
	if net >= 0.0:
		return -1.0
	# The bank drains at half speed against the clock (see ResourceManager).
	return ResourceManager.battery_wh / (-net * 0.5)

static func forecast_text() -> String:
	var h := hours_left()
	if h < 0.0:
		return "The bank is charging (%d%%)." % int(ResourceManager.battery_percent())
	return "At this load the bank lasts about %d hours (%d%% now)." % [int(h), int(ResourceManager.battery_percent())]

static func _bump(id: String) -> void:
	WorkshopManager.auto_stats[id] = int(WorkshopManager.auto_stats.get(id, 0)) + 1
