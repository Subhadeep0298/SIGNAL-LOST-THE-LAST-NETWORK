## Fixed contents of every searchable container (deterministic, so saves stay
## consistent and story-critical parts are always where the missions say).
class_name LootTables
extends RefCounted

const CONTAINERS := {
	"supply_shelf": {"name": "Supply shelf", "items": {"canned_food": 2, "water_bottle": 2, "energy_bar": 1}},
	"bench_drawer": {"name": "Bench drawer", "items": {"toolkit": 1, "copper_wire": 2, "circuit_board_scrap": 1}},
	"van": {"name": "City Radio Service van", "items": {"telescopic_antenna": 1, "fuse_10a": 1, "fuel_can": 1, "mechanical_parts": 2, "coax_cable": 1}},
	"store_shelf": {"name": "Electronics store shelves", "items": {"capacitor_variable": 1, "rf_connector": 2, "opamp": 1, "solar_cell": 1, "semiconductor_salvage": 2}},
	"store_counter": {"name": "Store counter", "items": {"diode_germanium": 2, "voltage_regulator": 1, "mosfet": 1, "water_bottle": 1}, "note": "note_store"},
	"dumpster": {"name": "Dumpster", "items": {"aluminum_rod": 3, "aluminum_scrap": 3, "circuit_board_scrap": 2}},
	"tower_cabinet": {"name": "Tower maintenance cabinet", "items": {"coax_cable": 2, "relay": 1, "copper_wire": 2, "first_aid": 1}, "note": "note_tower"},
	"rubble_1": {"name": "Rubble pile", "items": {"copper_wire": 3, "mechanical_parts": 1, "semiconductor_salvage": 1}},
	"rubble_2": {"name": "Rubble pile", "items": {"aluminum_scrap": 2, "solar_cell": 1, "canned_food": 1}},
	"rubble_3": {"name": "Rubble pile", "items": {"microcontroller": 1, "circuit_board_scrap": 2, "water_bottle": 1}},
}

## The car needs the toolkit to salvage.
const CAR_SALVAGE := {"transistor_npn": 2, "speaker": 1, "copper_wire": 2}

## Starting workshop storage.
const START_STORAGE := {
	"resistor_220": 4, "resistor_10k": 3, "capacitor_ceramic": 4, "led_red": 3,
	"switch_toggle": 2, "battery_9v": 2, "inductor_coil": 1, "copper_wire": 2,
	"circuit_board_scrap": 2, "aluminum_scrap": 1,
}

const NOTES := {
	"note_workshop": {"title": "Things I know (my handwriting)", "body": "1. Phones died at 03:12. All of them, same second.\n2. Radios too, mostly. Car radios fried.\n3. Night 3: the old receiver caught a pattern. Then smoke.\n4. Nobody has come down this street in six days.\n5. Do NOT panic. Build something."},
	"note_tower": {"title": "Tower maintenance log", "body": "03:11:58  Unscheduled carrier detected on ALL monitored bands.\n03:12:01  Every node in the region rebooted at once.\nNot a fault. Firmware log shows a remote command, origin unknown.\nTechnician's scrawl: 'who signs a push at 3am?'"},
	"note_store": {"title": "Note taped to the till", "body": "Took the generators and the good radios to the Harbor. If you're reading this, the old analog sets still work if you're clever. Help yourself. Leave the cat food. - R."},
}

static func init_world_state() -> void:
	var c := {}
	for id in CONTAINERS.keys():
		c[id] = CONTAINERS[id]["items"].duplicate()
	GameState.world["containers"] = c
	for id in START_STORAGE.keys():
		InventoryManager.add_to_storage(id, START_STORAGE[id])

## The definition of any container: the fixed street ones, district
## containers ("d_<district>_<key>") and district caches ("dc_<district>").
static func container_def(id: String) -> Dictionary:
	if CONTAINERS.has(id):
		return CONTAINERS[id]
	if id == "car":
		return {"name": "Wrecked car", "items": {}}
	for did in Data.districts.keys():
		var d: DistrictData = Data.district(did)
		if id == "dc_" + did and not d.cache.is_empty():
			return {"name": d.cache["name"], "items": d.cache["items"], "district": did}
		for c in d.containers:
			if d.container_id(c["key"]) == id:
				var out: Dictionary = c.duplicate()
				out["district"] = did
				return out
	return {}

## Interaction label: "Search X", or "Empty: X (restocks in 5h)".
static func search_label(id: String, nm: String) -> String:
	if not contents(id).is_empty():
		return "Search " + nm
	return "Empty: " + nm + Resupply.label_suffix(id)

static func is_container(id: String) -> bool:
	return not container_def(id).is_empty()

## Live contents. District containers are filled the first time they're
## opened, so saves from before districts existed need no migration.
static func contents(id: String) -> Dictionary:
	if not GameState.world.has("containers"):
		GameState.world["containers"] = {}
	var all: Dictionary = GameState.world["containers"]
	if not all.has(id):
		var def := container_def(id)
		if def.has("district"):
			all[id] = (def["items"] as Dictionary).duplicate()
		else:
			return {}
	var live: Dictionary = all[id]
	if Resupply.tick(id, live):
		EventBus.toast.emit("Fresh supplies have turned up: %s." % String(container_def(id).get("name", "container")).to_lower(), "item")
	return live
