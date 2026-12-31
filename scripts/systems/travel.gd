## Travel between the home street and the city's districts. Pure rules and
## state; the game controller does the fades and builds the scenes.
class_name Travel
extends RefCounted

const HOME := "home"
## Walking pace across the ruined city, in map metres per game minute.
const METRES_PER_MINUTE := 40.0
const MIN_MINUTES := 15.0

static func area() -> String:
	return String(GameState.world.get("area", HOME))

static func in_district() -> bool:
	return area() != HOME

static func ids() -> Array:
	var out: Array = Data.districts.keys()
	out.sort_custom(func(a, b): return Data.district(a).map_pos.y > Data.district(b).map_pos.y)
	return out

static func unlocked(id: String) -> bool:
	if id == HOME:
		return true
	var d: DistrictData = Data.district(id)
	return d != null and Cond.check(d.unlock_if)

static func map_pos_of(id: String) -> Vector2:
	if id == HOME:
		return NetworkManager.workshop_pos()
	var d: DistrictData = Data.district(id)
	return d.map_pos if d else NetworkManager.workshop_pos()

static func distance_to(id: String) -> float:
	return map_pos_of(area()).distance_to(map_pos_of(id))

static func minutes_to(id: String) -> float:
	if id == area():
		return 0.0
	var m := snappedf(maxf(MIN_MINUTES, distance_to(id) / METRES_PER_MINUTE), 10.0)
	if fog_mult() > 1.0:
		m += maxf(10.0, snappedf(m * (fog_mult() - 1.0), 10.0))
	return m

## Fog slows you down: you keep to streets you can see.
static func fog_mult() -> float:
	if Skills.has("fog_sense"):
		return 1.0
	return ResourceManager.FOG_TRAVEL_MULT if ResourceManager.fog() >= 0.5 else 1.0

## Walking in the dark is harder, until the street lights work again.
static func night_mult() -> float:
	if ResourceManager.is_night() and not GameState.has_flag("restored_streetlights"):
		return ResourceManager.NIGHT_TRAVEL_ENERGY_MULT
	return 1.0

static func energy_to(id: String) -> float:
	if id == area():
		return 0.0
	var e := 4.0 + distance_to(id) / 120.0
	if NpcManager.has_perk("scout"):
		e *= 0.6
	e *= night_mult()
	return roundf(e)

## Why the trip can't be made now, or "" when it can.
static func blocker(id: String) -> String:
	if id == area():
		return "You're already here."
	if not unlocked(id):
		var d: DistrictData = Data.district(id)
		return d.locked_hint if d and d.locked_hint != "" else "Not reachable yet."
	if GameState.energy < energy_to(id):
		return "Too tired to walk that far. Rest first."
	return ""

## Makes the trip: time passes, energy drops, first visits are logged.
## Returns false (and changes nothing) when blocked.
static func go(id: String) -> bool:
	if blocker(id) != "":
		return false
	var mins := minutes_to(id)
	GameState.energy = maxf(GameState.energy - energy_to(id), 0.0)
	ResourceManager.pass_time(mins)
	GameState.world["area"] = id
	if id != HOME:
		var first := not GameState.has_flag("visited_" + id)
		GameState.set_flag("visited_" + id)
		if first:
			var d: DistrictData = Data.district(id)
			GameState.add_xp("exploration", 25)
			GameState.add_journal("place_" + id, d.display_name, d.description, "location")
	EventBus.stats_changed.emit()
	EventBus.area_entered.emit(id)
	return true

## Districts that became reachable since the last call (for a toast).
static func newly_unlocked() -> Array:
	var known: Array = GameState.world.get("unlocked_districts", [])
	var out: Array = []
	for id in ids():
		if unlocked(id) and not known.has(id):
			known.append(id)
			out.append(id)
	GameState.world["unlocked_districts"] = known
	return out

## How much of a district has been explored.
static func progress(id: String) -> Dictionary:
	var d: DistrictData = Data.district(id)
	if d == null:
		return {}
	var searched := 0
	for c in d.containers:
		if GameState.has_flag("searched_" + d.container_id(c["key"])):
			searched += 1
	var notes := 0
	for n in d.notes:
		if GameState.has_flag("read_" + note_id(id, n["key"])):
			notes += 1
	return {"searched": searched, "containers": d.containers.size(), "notes": notes, "notes_total": d.notes.size(),
		"cache": GameState.has_flag("searched_" + cache_id(id)), "has_cache": not d.cache.is_empty(),
		"visited": GameState.has_flag("visited_" + id)}

static func note_id(district: String, key: String) -> String:
	return "dn_%s_%s" % [district, key]

static func cache_id(district: String) -> String:
	return "dc_" + district

static func note_def(nid: String) -> Dictionary:
	for id in Data.districts.keys():
		var d: DistrictData = Data.district(id)
		for n in d.notes:
			if note_id(id, n["key"]) == nid:
				return n
	return {}
