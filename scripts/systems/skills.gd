## Player skills (0.10): six categories, each of which unlocks real
## capabilities at levels 2 and 3 rather than bigger numbers.
##
## The three skills from before 0.10 still exist as names. "engineering"
## is electronics + power + repair, "communication" is RF + networking, so
## anything that checked those levels (contracts, backpack size, receiver
## noise) behaves exactly as before, and old saves are split on load.
class_name Skills
extends RefCounted

const ORDER := ["electronics", "rf", "power", "networking", "exploration", "repair"]

const CATS := {
	"electronics": {"name": "Electronics",
		"about": "Building devices, lab circuits, research. Gained at the bench.",
		"abilities": {
			2: {"id": "auto_sort", "name": "Sorting routine",
				"text": "A crew member can be put on component sorting: scrap boards in storage get sorted every few hours."},
			3: {"id": "hand_sort", "name": "Sort by hand",
				"text": "You can sort circuit board scrap without the sorting bins."}}},
	"rf": {"name": "RF engineering",
		"about": "Recording, identifying and tracking signals, antennas. Gained with the scanner and radio.",
		"abilities": {
			2: {"id": "rf_peak", "name": "Peak finder",
				"text": "A scanner sweep also turns the antenna to the strongest direction, ready to take the bearing."},
			3: {"id": "close_df", "name": "Close-in direction finding",
				"text": "Inside a transmitter's own district you can walk the signal down to its building with one bearing."}}},
	"power": {"name": "Power systems",
		"about": "Batteries, solar, the power line and restoration. Gained by wiring power.",
		"abilities": {
			2: {"id": "auto_charge", "name": "Charging routine",
				"text": "A crew member can be put on battery charging: flat 9 V batteries get recharged from spare workshop power."},
			3: {"id": "power_watch", "name": "Power watch",
				"text": "A crew member can watch the battery bank: lights and labs are switched off early to keep the radio alive, even without an energy monitor."}}},
	"networking": {"name": "Networking",
		"about": "Relays, repeaters, links and routes. Gained by building the city network.",
		"abilities": {
			2: {"id": "net_watch", "name": "Network watch",
				"text": "A crew member can monitor the network: every fault is reported at once with the part it needs."},
			3: {"id": "remote_reset", "name": "Remote bypass",
				"text": "When a node's relay driver burns out you can switch it to its spare driver from the workshop, once a day per node. It comes back worn."}}},
	"exploration": {"name": "Exploration",
		"about": "+2 backpack slots per level. Gained by searching the city.",
		"abilities": {
			2: {"id": "fog_sense", "name": "Know the streets",
				"text": "Fog no longer slows you down between districts."},
			3: {"id": "cache_sense", "name": "Eye for hiding places",
				"text": "Each district's hidden stash is marked until you've searched it."}}},
	"repair": {"name": "Repair and maintenance",
		"about": "Fixing towers, nodes and the city. Gained by repairing things.",
		"abilities": {
			2: {"id": "field_fix", "name": "Field repair",
				"text": "A broken node can be fixed with 2 mechanical parts when you don't carry the exact part (not antennas)."},
			3: {"id": "auto_maint", "name": "Maintenance routine",
				"text": "A crew member can be put on maintenance: once a day the most worn node is serviced from your storage."}}},
}

## Skills from before 0.10 and what they are made of now.
const LEGACY := {"engineering": ["electronics", "power", "repair"], "communication": ["rf", "networking"]}
## Where XP given under an old name goes.
const ALIAS := {"engineering": "electronics", "communication": "rf"}
## How an old save's XP is split across the new skills (shares add up to 1).
const SPLIT := {"engineering": {"electronics": 0.5, "power": 0.25, "repair": 0.25},
	"communication": {"rf": 0.6, "networking": 0.4}}

const XP_PER_LEVEL := 100

static func name_of(skill: String) -> String:
	if CATS.has(skill):
		return String(CATS[skill]["name"])
	return skill.capitalize()

static func level_for(xp: int) -> int:
	return 1 + int(xp / XP_PER_LEVEL)

## Every ability as {id, skill, level, name, text}.
static func abilities() -> Array:
	var out: Array = []
	for sk in ORDER:
		var ab: Dictionary = CATS[sk]["abilities"]
		for lv in ab.keys():
			var a: Dictionary = ab[lv]
			out.append({"id": a["id"], "skill": sk, "level": int(lv), "name": a["name"], "text": a["text"]})
	return out

static func ability(id: String) -> Dictionary:
	for a in abilities():
		if String(a["id"]) == id:
			return a
	return {}

static func has(id: String) -> bool:
	var a := ability(id)
	return not a.is_empty() and GameState.skill_level(String(a["skill"])) >= int(a["level"])

## "Electronics 2" style requirement text.
static func requirement(id: String) -> String:
	var a := ability(id)
	return "%s level %d" % [name_of(String(a["skill"])), int(a["level"])] if not a.is_empty() else ""

## Split an old save's {engineering, exploration, communication} XP into
## the six skills. Totals are kept exactly.
static func migrate(old: Dictionary) -> Dictionary:
	var out := {}
	for sk in ORDER:
		out[sk] = 0
	out["exploration"] = int(old.get("exploration", 0))
	for legacy in SPLIT.keys():
		var total := int(old.get(legacy, 0))
		var shares: Dictionary = SPLIT[legacy]
		var given := 0
		var first := ""
		for sk in shares.keys():
			if first == "":
				first = sk
			var n := int(floor(total * float(shares[sk])))
			out[sk] += n
			given += n
		out[first] += total - given
	return out
