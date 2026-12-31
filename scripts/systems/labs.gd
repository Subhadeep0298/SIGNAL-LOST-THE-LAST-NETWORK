## Static data for the workshop's lab annex: four rooms, the equipment that
## can be installed in each, and what every piece actually does in play.
## State (what is built) lives in WorkshopManager.
class_name Labs
extends RefCounted

const ORDER := ["electronics", "rf", "battery", "manufacturing"]

## cost: items used (bag first, then storage). req: Cond dictionary.
## load: watts drawn while the lab circuit is on.
const ROOMS := {
	"electronics": {"name": "Advanced electronics lab", "short": "Electronics",
		"desc": "A proper bench with room for instruments. Design and repair real circuits here.",
		"cost": {"mechanical_parts": 2, "copper_wire": 2, "circuit_board_scrap": 1},
		"req": {"flag": "workshop_powered"}, "load": 20.0, "color": Color(0.35, 0.85, 1.0)},
	"rf": {"name": "RF lab", "short": "RF",
		"desc": "Shielded corner with a dummy load and coax runs to the roof. Radio-frequency projects and tower upgrades.",
		"cost": {"coax_cable": 2, "aluminum_scrap": 3, "rf_connector": 1},
		"req": {"researched": "radio_receivers"}, "load": 15.0, "color": Color(1.0, 0.55, 0.25)},
	"battery": {"name": "Battery lab", "short": "Battery",
		"desc": "Fireproof shelving and charge controllers. Test, charge and build battery packs.",
		"cost": {"mechanical_parts": 1, "copper_wire": 3, "fuse_10a": 1},
		"req": {"flag": "workshop_powered"}, "load": 10.0, "color": Color(0.45, 1.0, 0.55)},
	"manufacturing": {"name": "Manufacturing room", "short": "Manufacturing",
		"desc": "Sorting bins, a small etching tank and an assembly table. Turn scrap into parts and parts into products.",
		"cost": {"mechanical_parts": 3, "aluminum_rod": 2, "circuit_board_scrap": 2},
		"req": {"any": [{"chapter": 2}, {"researched": "power_electronics"}]}, "load": 25.0, "color": Color(1.0, 0.85, 0.35)},
}

const EQUIPMENT := {
	# ---- Advanced electronics lab
	"oscilloscope": {"room": "electronics", "name": "Oscilloscope",
		"effect": "See every voltage at once and how it changes over time. Needed for timing and AC projects.",
		"cost": {"circuit_board_scrap": 2, "led_red": 1, "semiconductor_salvage": 1, "copper_wire": 1}},
	"function_generator": {"room": "electronics", "name": "Function generator",
		"effect": "In repair jobs, each reading is compared with a healthy board and marked normal or wrong.",
		"cost": {"opamp": 1, "capacitor_ceramic": 2, "resistor_10k": 2}},
	"spectrum_analyzer": {"room": "electronics", "name": "Spectrum analyzer",
		"effect": "See every signal on the band at once and trace noise in your own gear: reception 0.5 dB better.",
		"cost": {"microcontroller": 1, "inductor_coil": 1, "capacitor_variable": 1, "led_red": 1}},
	"prog_psu": {"room": "electronics", "name": "Programmable power supply",
		"effect": "Current limiting: a failed design no longer burns out the part that overheated.",
		"cost": {"voltage_regulator": 1, "transistor_npn": 1, "fuse_10a": 1}},
	"pcb_assembly": {"room": "electronics", "name": "PCB assembly station",
		"effect": "Finished designs are built onto a board: you keep the module, for contracts or trade.",
		"cost": {"pcb_blank": 1, "copper_wire": 2, "mechanical_parts": 1}},
	# ---- RF lab
	"rf_generator": {"room": "rf", "name": "RF signal generator",
		"effect": "A clean test signal. Needed for RF projects.",
		"cost": {"rf_module": 1, "capacitor_variable": 1, "transistor_npn": 1}},
	"network_analyzer": {"room": "rf", "name": "Network analyzer",
		"effect": "Tune the tower antenna's match: +1 dB tower antenna gain.",
		"cost": {"rf_connector": 2, "coax_cable": 1, "microcontroller": 1}},
	"antenna_range": {"room": "rf", "name": "Antenna test range",
		"effect": "Trim the Yagi's elements: +1.5 dB more when the Yagi is mounted.",
		"cost": {"aluminum_rod": 2, "coax_cable": 1, "mechanical_parts": 1}},
	"rx_test": {"room": "rf", "name": "Receiver test station",
		"effect": "Align your receivers: noise figure 1 dB lower, so weak stations come through.",
		"cost": {"inductor_coil": 1, "capacitor_ceramic": 2, "speaker": 1}},
	"rf_amp_bench": {"room": "rf", "name": "RF amplifier assembly",
		"effect": "Tower transmitter can run up to 20 W instead of 10 W. Needed for the emergency transmitter.",
		"cost": {"mosfet": 1, "inductor_coil": 1, "transformer": 1, "aluminum_scrap": 2}},
	# ---- Battery lab
	"battery_tester": {"room": "battery", "name": "Battery tester",
		"effect": "Finds weak cells and balances the bank: +10% battery capacity.",
		"cost": {"led_tester": 1, "resistor_220": 2}},
	"charging_station": {"room": "battery", "name": "Charging station",
		"effect": "Recharge flat 9 V batteries from the bank. Needed for charger projects.",
		"cost": {"voltage_regulator": 1, "transformer": 1, "diode_germanium": 2}},
	"pack_assembly": {"room": "battery", "name": "Pack assembly",
		"effect": "Build Li-ion packs from loose cells, and wire up to 4 packs into the bank (+25% capacity each).",
		"cost": {"copper_wire": 2, "fuse_10a": 1, "mechanical_parts": 1}},
	"solar_array": {"room": "battery", "name": "Extra solar array",
		"effect": "More panels on the roof: +40% solar charging.",
		"cost": {"solar_cell": 3, "aluminum_rod": 2, "copper_wire": 2}},
	"energy_monitor": {"room": "battery", "name": "Energy monitor",
		"effect": "Sheds the lights and labs when the battery falls below 12% so the breaker never trips, and restores them at 25%.",
		"cost": {"microcontroller": 1, "relay": 1, "resistor_10k": 1}},
	# ---- Manufacturing room
	"sorting_bins": {"room": "manufacturing", "name": "Component sorting",
		"effect": "Strip scrap boards for parts: 2 board scrap become 3 useful components.",
		"cost": {"mechanical_parts": 1, "aluminum_scrap": 2}},
	"pcb_production": {"room": "manufacturing", "name": "PCB production",
		"effect": "Etch blank boards: 2 copper wire and 1 board scrap make a blank PCB.",
		"cost": {"copper_wire": 2, "medical_supplies": 1, "mechanical_parts": 1}},
	"assembly_line": {"room": "manufacturing", "name": "Equipment assembly",
		"effect": "Make another copy of any module you've designed, from its parts.",
		"cost": {"mechanical_parts": 2, "relay": 1, "switch_toggle": 1}},
	"auto_storage": {"room": "manufacturing", "name": "Automated storage",
		"effect": "When you come home, materials in your backpack are put away in storage.",
		"cost": {"mechanical_parts": 2, "microcontroller": 1, "relay": 1}},
	"mfg_contracts": {"room": "manufacturing", "name": "Production contracts",
		"effect": "Settlements order batches of modules: bigger rewards on the contract board.",
		"cost": {"pcb_blank": 1, "fm_receiver": 1}},
}

const MAX_PACKS := 4

static func room(id: String) -> Dictionary:
	return ROOMS.get(id, {})

static func equipment(id: String) -> Dictionary:
	return EQUIPMENT.get(id, {})

static func equipment_in(room_id: String) -> Array:
	var out: Array = []
	for k in EQUIPMENT.keys():
		if String(EQUIPMENT[k]["room"]) == room_id:
			out.append(k)
	return out

static func cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost.keys():
		parts.append("%d x %s (%d)" % [int(cost[k]), Data.item_name(String(k)), InventoryManager.total_count(String(k))])
	return ", ".join(parts)

## Items that sorting scrap can yield, with weights.
const SORT_YIELD := {"resistor_10k": 3, "resistor_220": 3, "capacitor_ceramic": 3, "capacitor_electrolytic": 2,
	"rectifier_diode": 2, "zener_diode": 2, "transistor_npn": 2, "led_red": 1, "inductor_coil": 1, "mosfet": 1}
