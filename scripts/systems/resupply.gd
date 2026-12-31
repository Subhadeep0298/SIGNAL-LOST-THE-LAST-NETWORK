## Supply respawn (0.12): searched containers fill up again over time, so
## parts never run out however many devices you build.
##
## How it works
##   - Once you take something from a container, its restock timer starts.
##   - After the restock interval (in-game hours, set in Settings) the
##     container is topped up with a fresh mix of what it held at the
##     start, sometimes with a common component on top.
##   - Rare containers and hidden caches take twice as long.
##   - Story items (keycards, notes, finished devices) never respawn.
##
## The fill is lazy: it happens the next time anything looks at the
## container (its label, or opening it), so containers in districts you
## haven't visited cost nothing. Each refill is seeded by the container
## and its refill number, so the same save always gets the same items.
##
## State lives in GameState.world["restock"]: {container_id: {"since":
## game minutes the timer started, "n": refills so far}}. Saves from before
## 0.12 have no entry; their emptied containers start a timer the first
## time they're looked at.
class_name Resupply
extends RefCounted

## Settings.supply_respawn index -> hours between refills (0 = off).
const INTERVALS := [0, 24, 12, 6]
const SETTING_NAMES := ["Off", "Slow", "Normal", "Fast"]
## Rare containers and hidden caches restock this much slower.
const RARE_MULT := 2.0
## Chance that each original item comes back in a refill.
const KEEP_CHANCE := 0.85
## Chance of one extra common component in a refill.
const BONUS_CHANCE := 0.5
const BONUS_POOL := {
	"resistor_220": 6, "resistor_10k": 6, "capacitor_ceramic": 6, "capacitor_electrolytic": 4,
	"led_red": 5, "diode_germanium": 3, "rectifier_diode": 4, "zener_diode": 3,
	"transistor_npn": 4, "switch_toggle": 3, "inductor_coil": 3, "capacitor_variable": 2,
	"copper_wire": 5, "speaker": 1,
}
## Containers that never refill (the car is salvaged once, by hand).
const NEVER := ["car"]

static func interval_hours() -> float:
	return float(INTERVALS[clampi(Settings.supply_respawn, 0, INTERVALS.size() - 1)])

static func enabled() -> bool:
	return interval_hours() > 0.0

static func setting_name() -> String:
	return SETTING_NAMES[clampi(Settings.supply_respawn, 0, SETTING_NAMES.size() - 1)]

## Hours between refills for one container.
static func interval_for(id: String) -> float:
	var h := interval_hours()
	var def := LootTables.container_def(id)
	if bool(def.get("rare", false)) or id.begins_with("dc_"):
		h *= RARE_MULT
	return h

## Can this item come back? Notes, keycards and finished devices can't.
static func respawns(item_id: String) -> bool:
	var it: ItemData = Data.item(item_id)
	if it == null:
		return false
	return it.category != ItemData.Category.NOTE and it.category != ItemData.Category.DEVICE

static func _state_all() -> Dictionary:
	if not GameState.world.has("restock") or typeof(GameState.world["restock"]) != TYPE_DICTIONARY:
		GameState.world["restock"] = {}
	return GameState.world["restock"]

## What a full refill can hold: the original items that respawn.
static func base_items(id: String) -> Dictionary:
	var out := {}
	var def := LootTables.container_def(id)
	var items: Dictionary = def.get("items", {})
	for k in items.keys():
		if respawns(String(k)):
			out[String(k)] = int(items[k])
	return out

static func _total(d: Dictionary) -> int:
	var n := 0
	for k in d.keys():
		n += int(d[k])
	return n

## True when the container holds less than a full refill would give.
static func depleted(id: String, live: Dictionary) -> bool:
	var base := base_items(id)
	if base.is_empty():
		return false
	for k in base.keys():
		if int(live.get(k, 0)) < int(base[k]):
			return true
	return false

## The items refill number n brings (deterministic).
static func roll(id: String, n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s#%d" % [id, n])
	var out := {}
	var base := base_items(id)
	var keys := base.keys()
	keys.sort()
	for k in keys:
		var full := int(base[k])
		if rng.randf() > KEEP_CHANCE:
			continue
		out[k] = rng.randi_range(maxi(1, ceili(full / 2.0)), full)
	if out.is_empty() and not keys.is_empty():
		out[keys[0]] = 1
	if rng.randf() < BONUS_CHANCE:
		var total := 0
		for k in BONUS_POOL.keys():
			total += int(BONUS_POOL[k])
		var r := rng.randi_range(1, total)
		for k in BONUS_POOL.keys():
			r -= int(BONUS_POOL[k])
			if r <= 0:
				if Data.item(String(k)) != null:
					out[k] = int(out.get(k, 0)) + 1
				break
	return out

## Called whenever a container's contents are looked at. Starts the timer
## once something is missing and refills when it runs out. Returns true
## when a refill happened just now.
static func tick(id: String, live: Dictionary) -> bool:
	if NEVER.has(id) or not enabled():
		return false
	var all := _state_all()
	if not depleted(id, live):
		if all.has(id):
			all[id]["since"] = -1.0
		return false
	var st: Dictionary = all.get(id, {})
	if st.is_empty():
		st = {"since": -1.0, "n": 0}
		all[id] = st
	var now := GameState.game_minutes
	if float(st.get("since", -1.0)) < 0.0:
		st["since"] = now
		return false
	var wait := interval_for(id) * 60.0
	if now - float(st["since"]) < wait:
		return false
	# One refill, however long you were away: supplies come back, they don't pile up.
	var n := int(st.get("n", 0)) + 1
	var add := roll(id, n)
	var base := base_items(id)
	for k in add.keys():
		var cap := maxi(int(base.get(k, 0)), int(add[k]))
		live[k] = maxi(int(live.get(k, 0)), mini(int(add[k]), cap))
	st["n"] = n
	st["since"] = now if depleted(id, live) else -1.0
	return true

## Minutes until the next refill, or -1 when no timer is running.
static func minutes_left(id: String) -> float:
	if not enabled():
		return -1.0
	var st: Dictionary = _state_all().get(id, {})
	if st.is_empty() or float(st.get("since", -1.0)) < 0.0:
		return -1.0
	return maxf(interval_for(id) * 60.0 - (GameState.game_minutes - float(st["since"])), 0.0)

## Short text for an empty container's label, e.g. " (restocks in 5h)".
static func label_suffix(id: String) -> String:
	var m := minutes_left(id)
	if m < 0.0:
		return ""
	if m < 60.0:
		return " (restocks within the hour)"
	return " (restocks in %dh)" % ceili(m / 60.0)

## How many refills have happened anywhere (for stats and tests).
static func refills() -> int:
	var n := 0
	var all := _state_all()
	for k in all.keys():
		n += int((all[k] as Dictionary).get("n", 0))
	return n
