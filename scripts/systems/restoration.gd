## World restoration: things you put back into service that change how the
## city looks and works. Each project is done on site with parts, and its
## state is one GameState flag ("restored_<id>"), so saves need no new key.
## Pure rules; the world scenes read the flags to show the change.
class_name Restoration
extends RefCounted

const ORDER := ["streetlights", "broadcast", "substation", "shelter"]

## area: "home" or a district id. requires: a Cond. site: where its
## control point stands in a district (district space), unused at home.
const PROJECTS := {
	"streetlights": {"name": "Street lights on your street", "area": "home",
		"requires": {"flag": "power_line_repaired"},
		"requires_text": "Needs the street power line repaired first.",
		"cost": {"copper_wire": 2, "fuse_10a": 1, "relay": 1},
		"about": "The lamps on your street still have their heads, but the control box by the workshop is burned out: two lamps are dead and one flickers. A new fuse, fresh wiring and a relay for the light sensor would bring them all back.",
		"benefit": "All seven lamps light at dusk and switch off at dawn. Walking at night no longer costs extra energy.",
		"done_text": "The lamps came on one by one down the street. It looks like somewhere people live.",
		"xp": {"engineering": 30, "exploration": 10}},
	"broadcast": {"name": "Community radio station", "area": "home",
		"requires": {"flag": "tower_online"},
		"requires_text": "Needs the tower on the air first.",
		"cost": {"tx_module": 1, "audio_amp_board": 1, "microcontroller": 1},
		"about": "With the tower working you could run a small FM station from the workshop: news, the water runs and the list of missing people, read on a loop for anyone with a radio.",
		"benefit": "Your own station on FM 97.9, and an ON AIR sign over the workshop door.",
		"done_text": "The loop started. Somewhere out there, someone with a wind-up radio just heard a human voice.",
		"xp": {"communication": 40}},
	"substation": {"name": "Eastside substation feeder", "area": "substation",
		"requires": {"flag": "power_line_repaired"},
		"requires_text": "Needs the street power line repaired first, so there is somewhere for the power to go.",
		"cost": {"transformer": 1, "copper_wire": 3, "mechanical_parts": 2, "fuse_10a": 2},
		"site": Vector3(9, 0, 4.5), "site_name": "Feeder cabinet",
		"about": "One feeder bay at the substation is still sound. With a replacement transformer, new links and fuses it could feed your street properly, and stop the cracked insulators arcing.",
		"benefit": "The street feed to the workshop doubles to 90 W, the yard lights come on and the insulators stop hissing on VHF.",
		"done_text": "The breaker closed with a thump and the yard lights buzzed on. The hiss on the scanner is gone.",
		"xp": {"engineering": 50}},
	"shelter": {"name": "Maple Row shelter", "area": "residential",
		"requires": {"flag": "net_connected_maple"},
		"requires_text": "Needs Maple Row on your radio network first, so the shelter can call for help.",
		"cost": {"solar_cell": 1, "li_ion_cell": 2, "led_red": 2, "canned_food": 2, "water_bottle": 2},
		"site": Vector3(9, 0, 3), "site_name": "Shelter door",
		"about": "The church hall on Maple Row was the shelter on the first night. With some light and a stocked pantry, people would come back to it.",
		"benefit": "Lit windows and an open sign on Maple Row, and the pantry shares a meal and water with you once a day.",
		"done_text": "Two families came in before the lights had warmed up. Someone put the kettle on a camping stove.",
		"xp": {"exploration": 30, "engineering": 10}},
}

const PANTRY_GIFT := {"energy_bar": 1, "water_bottle": 1}

static func project(id: String) -> Dictionary:
	return PROJECTS.get(id, {})

static func flag(id: String) -> String:
	return "restored_" + id

static func is_done(id: String) -> bool:
	return GameState.has_flag(flag(id))

static func done_count() -> int:
	var n := 0
	for id in ORDER:
		if is_done(id):
			n += 1
	return n

static func available(id: String) -> bool:
	return Cond.check(project(id).get("requires", {}))

static func place_name(id: String) -> String:
	var a := String(project(id).get("area", "home"))
	if a == "home":
		return "your street"
	var d: DistrictData = Data.district(a)
	return d.display_name if d else a

static func here(id: String) -> bool:
	return Travel.area() == String(project(id).get("area", "home"))

## Projects with a control point in this district.
static func in_district(district_id: String) -> Array:
	var out: Array = []
	for id in ORDER:
		if String(PROJECTS[id]["area"]) == district_id and PROJECTS[id].has("site"):
			out.append(id)
	return out

## Why it can't be done now, or "".
static func blocker(id: String) -> String:
	var p := project(id)
	if p.is_empty():
		return "Unknown project."
	if is_done(id):
		return "Already done."
	if not available(id):
		return String(p.get("requires_text", "Not possible yet."))
	if not here(id):
		return "Go to %s to do this." % place_name(id)
	if not InventoryManager.has_all(p["cost"]):
		return "Missing parts."
	return ""

static func restore(id: String) -> Dictionary:
	var why := blocker(id)
	if why != "":
		return {"ok": false, "reason": why}
	var p := project(id)
	InventoryManager.consume_all(p["cost"])
	var xp: Dictionary = p.get("xp", {})
	for skill in xp.keys():
		GameState.add_xp(String(skill), int(xp[skill]))
	GameState.add_journal("restored_" + id, String(p["name"]), String(p["done_text"]) + " " + String(p["benefit"]), "note")
	GameState.set_flag(flag(id))
	if done_count() >= ORDER.size():
		GameState.set_flag("city_restoration_complete")
	AudioManager.play_sfx("build_complete", -4.0)
	EventBus.toast.emit("%s restored." % String(p["name"]), "success")
	EventBus.power_changed.emit()
	return {"ok": true}

# ------------------------------------------------------------ shelter pantry

static func pantry_ready() -> bool:
	return is_done("shelter") and int(GameState.world.get("shelter_pantry_day", 0)) < GameState.day()

static func claim_pantry() -> bool:
	if not pantry_ready() or Travel.area() != "residential":
		return false
	GameState.world["shelter_pantry_day"] = GameState.day()
	for item in PANTRY_GIFT.keys():
		InventoryManager.add(String(item), int(PANTRY_GIFT[item]))
	EventBus.toast.emit("The shelter shared an energy bar and a bottle of water.", "success")
	return true
