## Data for the city communication network (Milestone 5): the sites where
## nodes can be built, what each kind of node needs and draws, the backbone
## radio settings and the faults a node can develop.
class_name NetSites
extends RefCounted

## Backbone radio: UHF, 12.5 kHz channels. Three channels to share out.
const FREQ_MHZ := 446.0
const CHANNELS := [1, 2, 3]
const CHANNEL_MHZ := {1: 446.1, 2: 446.3, 3: 446.5}
const BANDWIDTH_HZ := 12500.0
## A hop carries traffic when its SINR (both ways) is at least this.
const LINK_SINR := 10.0
## Nodes on the same channel listen before they talk, so only a "hidden"
## node (one that can't hear the sender) collides, and only part of the time.
const ACTIVITY_DB := -10.0
## Transmitter settings (W). Higher power reaches further and costs battery.
const POWER_LEVELS := {"low": 0.05, "normal": 0.5, "high": 2.0}
const POWER_ORDER := ["low", "normal", "high"]
## Watts drawn per watt of RF output (PA efficiency, keyed part of the time).
const TX_DRAW_PER_W := 3.0
## Voice channels a hop carries at a given SINR: [min SINR, channels].
const CAPACITY_TIERS := [[36.0, 24], [30.0, 16], [22.0, 12], [16.0, 8], [10.0, 4]]

const KINDS := {
	"hub": {"name": "Workshop hub", "gain": 5.0, "nf": 5.0, "base_w": 8.0, "power": "workshop", "solar_w": 0.0, "battery_wh": 0.0, "decay": 0.5},
	"relay": {"name": "Relay station", "gain": 8.0, "nf": 4.0, "base_w": 14.0, "power": "solar", "solar_w": 60.0, "battery_wh": 300.0, "decay": 1.0},
	"repeater": {"name": "Repeater", "gain": 5.0, "nf": 5.0, "base_w": 6.0, "power": "solar", "solar_w": 30.0, "battery_wh": 120.0, "decay": 1.0},
	"settlement": {"name": "Settlement node", "gain": 2.0, "nf": 6.0, "base_w": 3.0, "power": "local", "solar_w": 0.0, "battery_wh": 0.0, "decay": 0.8},
}

const BUILD := {
	"hub": {"rf_module": 1, "coax_cable": 1},
	"relay": {"repeater_board": 1, "rf_module": 1, "coax_cable": 2, "solar_cell": 2, "li_battery_pack": 1, "aluminum_rod": 2},
	"repeater": {"repeater_board": 1, "coax_cable": 1, "solar_cell": 1, "li_ion_cell": 2, "aluminum_rod": 1},
	"settlement": {"rf_module": 1, "coax_cable": 1, "telescopic_antenna": 1},
}

const MAX_UPGRADES := 3
const UPGRADE_SOLAR_W := 20.0
const UPGRADE_BATTERY_WH := 120.0
const UPGRADE_COST := {"solar": {"solar_cell": 1}, "battery": {"li_battery_pack": 1}}

## Servicing: tighten, clean, reseal. Brings condition back to 100.
const SERVICE_COST := {"mechanical_parts": 1, "copper_wire": 1}
## Condition lost per game hour before weather, exposure and perks.
const DECAY_PER_HOUR := 0.3
const WEATHER_DECAY := {"clear": 1.0, "rain": 1.5, "storm": 3.0, "fog": 1.2, "wind": 1.3}
## Below this condition a node can develop a fault.
const FAULT_BELOW := 40.0
## Battery level (fraction) a node waits for before restarting after a flat battery.
const RESTART_FRACTION := 0.2

const FAULTS := {
	"water": {"name": "Water in the antenna connector", "part": {"rf_connector": 1}, "weather": true},
	"fuse": {"name": "Blown supply fuse", "part": {"fuse_10a": 1}},
	"battery": {"name": "Failed battery cell", "part": {"li_ion_cell": 2}},
	"antenna": {"name": "Antenna knocked out of line", "part": {"aluminum_rod": 1}, "wind": true},
	"board": {"name": "Burnt relay driver", "part": {"relay": 1, "transistor_npn": 1}},
}
const FAULT_ORDER := ["water", "fuse", "battery", "antenna", "board"]

## Sites. pos is on the city map (m); site is where the mast stands in its
## district (district space). users = voice channels a settlement wants.
const SITES := {
	"hub": {"name": "Workshop hub", "kind": "hub", "district": "home"},
	"market": {"name": "Market rooftop repeater", "kind": "repeater", "district": "electronics_market",
		"pos": Vector2(590, 1420), "height": 14.0, "site": Vector3(-9.6, 0, 5.4)},
	"maple": {"name": "Maple Row shelter", "kind": "settlement", "district": "residential",
		"pos": Vector2(440, 1700), "height": 10.0, "site": Vector3(-9, 0, 5), "users": 5,
		"serves": "the Maple Row shelter", "supply": {"water_bottle": 1, "canned_food": 1}},
	"bunker": {"name": "Civil defence emergency desk", "kind": "settlement", "district": "underground",
		"pos": Vector2(760, 1000), "height": 6.0, "site": Vector3(-9, 0, 5), "users": 4,
		"serves": "the emergency services desk", "supply": {"energy_bar": 2, "first_aid": 1}},
	"hospital": {"name": "St. Agnes roof node", "kind": "settlement", "district": "hospital",
		"pos": Vector2(1365, 930), "height": 25.0, "site": Vector3(-9, 0, 5), "users": 6,
		"serves": "St. Agnes Hospital", "supply": {"medical_supplies": 1, "first_aid": 1}},
	"substation": {"name": "Substation repeater", "kind": "repeater", "district": "substation",
		"pos": Vector2(1235, 1045), "height": 20.0, "site": Vector3(-9, 0, 5)},
	"industrial": {"name": "Cannery chimney repeater", "kind": "repeater", "district": "industrial",
		"pos": Vector2(1570, 1260), "height": 18.0, "site": Vector3(-9, 0, 5)},
	"railyard": {"name": "Railyard camp node", "kind": "settlement", "district": "settlement",
		"pos": Vector2(1310, 1640), "height": 10.0, "site": Vector3(-9, 0, 5), "users": 8,
		"serves": "the Railyard camp", "supply": {"canned_food": 2, "water_bottle": 2}},
	"ridge": {"name": "Kestrel Ridge relay", "kind": "relay", "district": "comm_tower",
		"pos": Vector2(1030, 800), "height": 45.0, "site": Vector3(-9, 0, 5), "exposure": 1.5},
	"university": {"name": "University roof node", "kind": "settlement", "district": "university",
		"pos": Vector2(920, 500), "height": 30.0, "site": Vector3(-9, 0, 5), "users": 3,
		"serves": "Noor's lab at the university", "supply": {"semiconductor_salvage": 1, "circuit_board_scrap": 1}},
	"research": {"name": "Research annex node", "kind": "settlement", "district": "research_lab",
		"pos": Vector2(1080, 360), "height": 18.0, "site": Vector3(-9, 0, 5), "users": 3,
		"serves": "the Meridian research annex", "supply": {"rf_connector": 1}},
}
const ORDER := ["hub", "market", "maple", "bunker", "university", "research", "ridge", "substation", "hospital", "industrial", "railyard"]

static func site(id: String) -> Dictionary:
	return SITES.get(id, {})

static func kind_of(id: String) -> String:
	return String(SITES.get(id, {}).get("kind", ""))

static func kind_def(id: String) -> Dictionary:
	return KINDS.get(kind_of(id), {})

static func is_settlement(id: String) -> bool:
	return kind_of(id) == "settlement"

static func settlements() -> Array:
	var out: Array = []
	for id in ORDER:
		if is_settlement(id):
			out.append(id)
	return out

static func site_in(district: String) -> String:
	for id in ORDER:
		if String(SITES[id]["district"]) == district:
			return id
	return ""

static func capacity_for(sinr: float) -> int:
	for t in CAPACITY_TIERS:
		if sinr >= float(t[0]):
			return int(t[1])
	return 0

## Same daylight curve as the workshop's solar (ResourceManager.daylight),
## at any moment, so the network can be simulated over a sleep.
static func daylight_at(game_minutes: float) -> float:
	var minute := fmod(game_minutes + 360.0, 1440.0)
	var h := minute / 60.0
	if h < 6.0 or h > 19.5:
		return 0.0
	return clampf(sin((h - 6.0) / 13.5 * PI) * 1.2, 0.0, 1.0)

## Deterministic 0..1 roll for a node at a given hour (no saved RNG needed).
static func roll(id: String, hour: int, salt: int = 0) -> float:
	var h := hash("%s|%d|%d" % [id, hour, salt])
	return float(absi(h) % 100000) / 100000.0
