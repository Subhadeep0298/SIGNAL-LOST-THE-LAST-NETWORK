## Generates every data resource (.tres) under res://data.
## Run: godot --headless --path . --script res://tools/build_data.gd
extends SceneTree

const C = ItemData.Category
const R = ItemData.Rarity

func _init() -> void:
	_items()
	_blueprints()
	_techs()
	_characters()
	_survivors()
	_locations()
	_dialogues()
	_survivor_dialogues()
	_missions()
	_survivor_missions()
	_district_items()
	_districts()
	_district_people()
	_district_missions()
	_lab_items()
	_lab_projects()
	_contracts()
	_rf_content()
	_chapter2()
	_chapter2_part2()
	load("res://tools/story_data.gd").new().build(self)
	print("Data generated.")
	quit()

func _save(res: Resource, dir: String, id: String) -> void:
	DirAccess.make_dir_recursive_absolute("res://data/" + dir)
	var path := "res://data/%s/%s.tres" % [dir, id]
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Failed saving %s: %s" % [path, err])

func _item(id: String, name: String, cat: int, rarity: int, symbol: String, color: Color, desc: String, specs := {}, stack := 10, effects := {}, stats := {}) -> void:
	var it := ItemData.new()
	it.id = id
	it.display_name = name
	it.category = cat
	it.rarity = rarity
	it.symbol = symbol
	it.color = color
	it.description = desc
	it.specs = specs
	it.max_stack = stack
	it.effects = effects
	it.device_stats = stats
	_save(it, "items", id)

func _items() -> void:
	var amber := Color(1.0, 0.7, 0.3)
	var cyan := Color(0.4, 0.9, 1.0)
	var grey := Color(0.7, 0.75, 0.8)
	# Passive
	_item("resistor_220", "Resistor 220 Ω", C.PASSIVE, R.COMMON, "resistor", Color(0.85, 0.7, 0.5), "Limits current. Red-red-brown bands.", {"Resistance": "220 Ω", "Power": "0.25 W"})
	_item("resistor_10k", "Resistor 10 kΩ", C.PASSIVE, R.COMMON, "resistor", Color(0.6, 0.75, 0.95), "High-value resistor, typically used for transistor bias.", {"Resistance": "10 kΩ", "Power": "0.25 W"})
	_item("capacitor_ceramic", "Ceramic Capacitor 100 nF", C.PASSIVE, R.COMMON, "capacitor", Color(0.9, 0.75, 0.3), "Passes audio and RF while blocking DC.", {"Capacitance": "100 nF", "Rating": "50 V"})
	_item("capacitor_variable", "Variable Capacitor", C.PASSIVE, R.UNCOMMON, "varcap", Color(0.75, 0.9, 1.0), "Air-gap tuning capacitor from an old radio. Turn the shaft to change the frequency.", {"Range": "10–365 pF"})
	_item("inductor_coil", "Tuning Coil", C.PASSIVE, R.COMMON, "inductor", Color(0.95, 0.6, 0.3), "Hand-wound copper coil. With a capacitor it forms a resonant tank.", {"Inductance": "0.3 µH"})
	_item("transformer", "Audio Transformer", C.PASSIVE, R.UNCOMMON, "inductor", Color(0.6, 0.6, 0.7), "Couples audio between stages.", {"Ratio": "1:8"})
	_item("diode_germanium", "Germanium Diode 1N34A", C.PASSIVE, R.UNCOMMON, "diode", Color(1.0, 0.45, 0.35), "Low-threshold diode that turns radio waves back into audio.", {"Vf": "0.3 V"})
	_item("led_red", "Red LED", C.PASSIVE, R.COMMON, "led", Color(1.0, 0.3, 0.25), "Light-emitting diode. Polarized: long leg is the anode.", {"Vf": "2.0 V", "If max": "40 mA"})
	# Active
	_item("transistor_npn", "NPN Transistor 2N3904", C.ACTIVE, R.UNCOMMON, "transistor", Color(0.5, 0.55, 0.6), "General-purpose BJT amplifier.", {"hFE": "100–300", "Vce max": "40 V"})
	_item("mosfet", "MOSFET IRF540", C.ACTIVE, R.UNCOMMON, "transistor", Color(0.3, 0.35, 0.4), "Power switching transistor. Needed for transmitter stages.", {"Id": "33 A"})
	_item("opamp", "Op-amp LM358", C.ACTIVE, R.UNCOMMON, "ic", Color(0.2, 0.2, 0.25), "Dual operational amplifier.", {"GBW": "1 MHz"})
	_item("voltage_regulator", "Voltage Regulator 7805", C.ACTIVE, R.UNCOMMON, "ic", Color(0.25, 0.25, 0.3), "Fixed 5 V regulator.", {"Out": "5 V / 1 A"})
	_item("microcontroller", "Microcontroller", C.ACTIVE, R.EPIC, "ic", Color(0.15, 0.4, 0.3), "A small programmable chip. Rare since the collapse.", {"Clock": "16 MHz"})
	_item("rf_module", "RF Transceiver Module", C.ACTIVE, R.RARE, "ic", Color(0.15, 0.3, 0.5), "Digital radio module. Key to future data links.", {"Band": "433 MHz"})
	# Other components
	_item("switch_toggle", "Toggle Switch", C.OTHER_COMPONENT, R.COMMON, "switch", grey, "Simple on/off switch.", {"Rating": "3 A"})
	_item("relay", "Relay 12 V", C.OTHER_COMPONENT, R.COMMON, "switch", Color(0.3, 0.5, 0.9), "Electrically operated switch.")
	_item("battery_9v", "9 V Battery", C.OTHER_COMPONENT, R.COMMON, "battery", Color(0.3, 0.8, 0.5), "Still holds a charge. Polarized: + and −.", {"Voltage": "9 V", "Capacity": "500 mAh"})
	_item("speaker", "Small Speaker", C.OTHER_COMPONENT, R.UNCOMMON, "speaker", Color(0.55, 0.55, 0.6), "8 Ω speaker salvaged from a car door.", {"Impedance": "8 Ω"})
	_item("telescopic_antenna", "Telescopic Antenna", C.OTHER_COMPONENT, R.UNCOMMON, "antenna", cyan, "Extendable whip antenna.", {"Length": "75 cm", "Gain": "0 dBi"})
	_item("coax_cable", "Coaxial Cable", C.OTHER_COMPONENT, R.COMMON, "coax", Color(0.2, 0.2, 0.2), "50 Ω feed line. Carries RF with little loss.", {"Impedance": "50 Ω", "Loss": "1.5 dB"})
	_item("rf_connector", "RF Connector", C.OTHER_COMPONENT, R.COMMON, "material", Color(0.85, 0.85, 0.5), "PL-259 / N-type connectors.")
	_item("pcb_blank", "Blank PCB", C.OTHER_COMPONENT, R.COMMON, "material", Color(0.2, 0.55, 0.3), "Copper-clad board.")
	_item("solar_cell", "Solar Cell", C.OTHER_COMPONENT, R.RARE, "solar", Color(0.2, 0.3, 0.8), "Monocrystalline panel segment.", {"Output": "15 W"})
	_item("aluminum_rod", "Aluminum Rod", C.OTHER_COMPONENT, R.COMMON, "rod", Color(0.8, 0.82, 0.86), "Straight tube, about 1.5 m long. Antenna element material.", {"Length": "1.5 m"})
	_item("fuse_10a", "Fuse 10 A", C.OTHER_COMPONENT, R.UNCOMMON, "material", Color(0.9, 0.9, 0.95), "Automotive blade fuse.")
	# Materials
	_item("copper_wire", "Copper Wire", C.MATERIAL, R.COMMON, "material", amber, "Stripped from cables. Used for coils, repairs and research.", {}, 20)
	_item("aluminum_scrap", "Aluminum Scrap", C.MATERIAL, R.COMMON, "material", Color(0.75, 0.78, 0.82), "Bent sheet and tube.", {}, 20)
	_item("circuit_board_scrap", "Circuit Board Scrap", C.MATERIAL, R.COMMON, "material", Color(0.25, 0.6, 0.35), "Dead boards with salvageable parts.", {}, 20)
	_item("semiconductor_salvage", "Semiconductor Salvage", C.MATERIAL, R.UNCOMMON, "material", Color(0.4, 0.4, 0.5), "Assorted chips desoldered from dead electronics.", {}, 20)
	_item("mechanical_parts", "Mechanical Parts", C.MATERIAL, R.COMMON, "material", Color(0.6, 0.55, 0.5), "Bolts, brackets and clamps.", {}, 20)
	_item("fuel_can", "Fuel Can", C.MATERIAL, R.UNCOMMON, "material", Color(0.85, 0.25, 0.2), "A few litres of petrol. Valuable for trading.", {}, 5)
	_item("toolkit", "Toolkit", C.MATERIAL, R.UNCOMMON, "material", Color(0.9, 0.5, 0.2), "Screwdrivers, pliers, a pry bar. Lets you salvage sealed equipment.", {}, 1)
	# Consumables
	_item("canned_food", "Canned Beans", C.CONSUMABLE, R.COMMON, "food", Color(0.8, 0.55, 0.3), "Restores 35 food.", {}, 5, {"food": 35})
	_item("water_bottle", "Water Bottle", C.CONSUMABLE, R.COMMON, "water", Color(0.4, 0.7, 1.0), "Restores 40 water.", {}, 5, {"water": 40})
	_item("energy_bar", "Energy Bar", C.CONSUMABLE, R.UNCOMMON, "food", Color(0.9, 0.8, 0.3), "Restores 15 food and 40 energy.", {}, 5, {"food": 15, "energy": 40})
	_item("first_aid", "First Aid Kit", C.CONSUMABLE, R.RARE, "medkit", Color(0.95, 0.3, 0.3), "Restores 50 health.", {}, 3, {"health": 50})
	# Devices
	_item("led_tester", "LED Continuity Tester", C.DEVICE, R.COMMON, "device", Color(1.0, 0.35, 0.3), "Your first build since the blackout. Tests wires and fuses.", {"Supply": "9 V"}, 1)
	_item("fm_receiver", "Homebuilt FM Receiver", C.DEVICE, R.RARE, "device", cyan, "Tank circuit, germanium detector and a one-transistor amplifier. Covers 88–108 MHz.", {"Band": "88–108 MHz", "Sensitivity": "−112 dBm"}, 1, {}, {"band_min": 88.0, "band_max": 108.0})
	_item("yagi_antenna", "3-Element Yagi Antenna", C.DEVICE, R.RARE, "device", Color(0.8, 0.9, 1.0), "Directional antenna: reflector, driven element, director.", {"Gain": "9 dBi", "Beamwidth": "60°"}, 1, {}, {"gain_dbi": 9.0, "beamwidth_deg": 60.0})

func _slot(id: String, label: String, accepts: String, pos: Vector2, pins: Dictionary, polarized := false) -> Dictionary:
	return {"id": id, "label": label, "accepts": accepts, "pos": pos, "pins": pins, "polarized": polarized}

func _blueprints() -> void:
	var b := BlueprintData.new()
	b.id = "led_tester"
	b.display_name = "LED Continuity Tester"
	b.level = 1
	b.description = "The simplest useful circuit: battery, switch, current-limiting resistor and an LED. Good practice before anything with radio in it."
	b.output_item = "led_tester"
	b.test_kind = "dc"
	b.slots = [
		_slot("B1", "B1 Battery", "battery_9v", Vector2(200, 300), {"+": Vector2(0, -70), "-": Vector2(0, 70)}, true),
		_slot("S1", "S1 Switch", "switch_toggle", Vector2(450, 130), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		_slot("R1", "R1 Resistor", "resistor_220", Vector2(750, 130), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		_slot("D1", "D1 LED", "led_red", Vector2(980, 300), {"a": Vector2(0, -70), "k": Vector2(0, 70)}, true),
	]
	b.nets = [
		{"name": "Battery +", "pins": ["B1.+", "S1.a"], "volts": 9.0, "symptom": "Nothing happens: no power leaves the battery.", "explain": "Connect the battery's + terminal to the switch."},
		{"name": "Switched supply", "pins": ["S1.b", "R1.a"], "volts": 9.0, "symptom": "Flipping the switch does nothing.", "explain": "The switch output feeds the resistor."},
		{"name": "LED drive", "pins": ["R1.b", "D1.a"], "volts": 2.0, "symptom": "LED stays dark: no current reaches it.", "explain": "The resistor limits current into the LED's anode."},
		{"name": "Return path", "pins": ["D1.k", "B1.-"], "volts": 0.0, "symptom": "LED stays dark: current has no way back to the battery.", "explain": "Current must return from the LED cathode to battery −."},
	]
	b.supply_pos = "B1.+"
	b.supply_neg = "B1.-"
	b.slot_hints = {"B1": "Power source. + on top.", "S1": "Turns the circuit on.", "R1": "220 Ω keeps the LED from burning out.", "D1": "Anode (A) on top, cathode (K) to ground."}
	b.learning_notes = ["Current flows in a loop: + → switch → resistor → LED → −.", "Without the resistor the LED would draw far too much current."]
	b.xp_reward = 40
	_save(b, "blueprints", b.id)

	b = BlueprintData.new()
	b.id = "fm_receiver"
	b.display_name = "Battery-Powered FM Receiver"
	b.level = 2
	b.description = "A tuned LC tank picks one frequency, a germanium diode recovers the audio, and a single transistor amplifies it into a speaker."
	b.output_item = "fm_receiver"
	b.test_kind = "receiver"
	b.slots = [
		_slot("ANT", "ANT Antenna", "telescopic_antenna", Vector2(130, 100), {"out": Vector2(0, 55)}),
		_slot("L1", "L1 Coil", "inductor_coil", Vector2(130, 360), {"a": Vector2(0, -60), "b": Vector2(0, 60)}),
		_slot("C1", "C1 Tuning cap", "capacitor_variable", Vector2(300, 360), {"a": Vector2(0, -60), "b": Vector2(0, 60)}),
		_slot("D1", "D1 Detector", "diode_germanium", Vector2(460, 150), {"a": Vector2(-60, 0), "k": Vector2(60, 0)}, true),
		_slot("C2", "C2 Coupling cap", "capacitor_ceramic", Vector2(640, 150), {"a": Vector2(-55, 0), "b": Vector2(55, 0)}),
		_slot("R1", "R1 Bias", "resistor_10k", Vector2(800, 270), {"a": Vector2(0, -60), "b": Vector2(0, 60)}),
		_slot("Q1", "Q1 Amplifier", "transistor_npn", Vector2(820, 470), {"b": Vector2(-65, 0), "c": Vector2(30, -55), "e": Vector2(30, 60)}),
		_slot("SP1", "SP1 Speaker", "speaker", Vector2(1000, 330), {"a": Vector2(0, -60), "b": Vector2(0, 60)}),
		_slot("S1", "S1 Power", "switch_toggle", Vector2(1000, 90), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		_slot("B1", "B1 Battery", "battery_9v", Vector2(1170, 330), {"+": Vector2(0, -70), "-": Vector2(0, 70)}, true),
	]
	b.nets = [
		{"name": "Antenna / tank", "pins": ["ANT.out", "L1.a", "C1.a", "D1.a"], "volts": 0.0, "symptom": "Only hiss: no radio energy reaches the detector.", "explain": "The antenna feeds the top of the LC tank and the detector."},
		{"name": "Ground", "pins": ["L1.b", "C1.b", "Q1.e", "B1.-"], "volts": 0.0, "symptom": "Nothing works: the circuit has no common ground.", "explain": "Tank bottom, emitter and battery − share ground."},
		{"name": "Detected audio", "pins": ["D1.k", "C2.a"], "volts": 0.2, "symptom": "Static only: the demodulated audio goes nowhere.", "explain": "The detector output passes through C2 to the amplifier."},
		{"name": "Base bias", "pins": ["C2.b", "R1.b", "Q1.b"], "volts": 0.65, "symptom": "Very faint audio: the transistor isn't biased on.", "explain": "R1 biases Q1's base; C2 injects the audio there."},
		{"name": "Switched supply", "pins": ["S1.b", "R1.a", "SP1.a"], "volts": 9.0, "symptom": "Dead silence: the amplifier has no supply.", "explain": "The switch feeds the bias resistor and the speaker."},
		{"name": "Battery +", "pins": ["B1.+", "S1.a"], "volts": 9.0, "symptom": "Dead silence: no power.", "explain": "Battery + goes to the power switch."},
		{"name": "Collector", "pins": ["SP1.b", "Q1.c"], "volts": 4.5, "symptom": "Silent speaker: the amplifier output isn't connected.", "explain": "The speaker is the collector load of Q1."},
	]
	b.supply_pos = "B1.+"
	b.supply_neg = "B1.-"
	b.slot_hints = {"ANT": "Collects the radio waves.", "L1": "With C1, resonates at one frequency.", "C1": "Turn to tune the station.", "D1": "Rectifies RF into audio. Anode faces the tank.", "C2": "Blocks DC, passes audio.", "R1": "Bias current for Q1's base.", "Q1": "Amplifies the weak audio.", "SP1": "Collector load.", "S1": "Power switch.", "B1": "9 V supply."}
	b.learning_notes = ["LC resonance: f = 1 / (2π√LC). Turning C1 changes the station.", "The diode is a detector: it keeps only one half of the RF wave, leaving the audio envelope."]
	b.xp_reward = 80
	_save(b, "blueprints", b.id)

	b = BlueprintData.new()
	b.id = "yagi_antenna"
	b.display_name = "3-Element Yagi Antenna"
	b.level = 5
	b.description = "Three aluminum elements on a boom. The longer reflector behind and the shorter director in front focus energy in one direction: more range, but you must aim it."
	b.output_item = "yagi_antenna"
	b.test_kind = "antenna"
	b.slots = [
		_slot("REF", "Reflector (longest)", "aluminum_rod", Vector2(300, 280), {}),
		_slot("DRV", "Driven element", "aluminum_rod", Vector2(600, 280), {"a": Vector2(-40, 0), "b": Vector2(40, 0)}),
		_slot("DIR", "Director (shortest)", "aluminum_rod", Vector2(900, 280), {}),
		_slot("FEED", "Coax feed", "coax_cable", Vector2(600, 500), {"core": Vector2(-70, 0), "shield": Vector2(70, 0)}),
	]
	b.nets = [
		{"name": "Feed core", "pins": ["DRV.a", "FEED.core"], "volts": 0.0, "symptom": "SWR off the scale: the driven element isn't fed.", "explain": "The coax centre conductor feeds one half of the dipole."},
		{"name": "Feed shield", "pins": ["DRV.b", "FEED.shield"], "volts": 0.0, "symptom": "High SWR: only half the dipole is connected.", "explain": "The coax shield feeds the other half."},
	]
	b.extra_cost = {"mechanical_parts": 1}
	b.slot_hints = {"REF": "Behind the driven element, 5% longer.", "DRV": "The half-wave dipole that is fed by the coax.", "DIR": "In front, 5% shorter. Points at the target.", "FEED": "50 Ω coax to the tower."}
	b.learning_notes = ["A Yagi trades coverage for gain: +6 dB toward the target, much less behind.", "Gain on both ends of a link adds directly to the link budget."]
	b.xp_reward = 70
	_save(b, "blueprints", b.id)

func _tech(id: String, branch: String, tier: int, name: String, desc: String, cost := {}, prereq: Array[String] = [], flag := "", flag_text := "", unlocks: Array[String] = [], effects := {}, chapter := 1) -> void:
	var t := TechData.new()
	t.id = id
	t.branch = branch
	t.tier = tier
	t.display_name = name
	t.description = desc
	t.cost = cost
	t.prerequisites = prereq
	t.requires_flag = flag
	t.requires_text = flag_text
	t.unlocks_blueprints = unlocks
	t.effects = effects
	t.chapter_lock = chapter
	_save(t, "techs", id)

func _techs() -> void:
	_tech("basic_circuits", "Electronics", 1, "Basic Circuits", "Ohm's law, current loops, polarity. Unlocks the LED Continuity Tester.", {}, [], "radio_inspected", "Inspect the old radio first", ["led_tester"])
	_tech("semiconductor_tech", "Electronics", 2, "Semiconductor Technology", "Better transistor matching: every receiver you use gains 1 dB of sensitivity.", {"semiconductor_salvage": 2, "circuit_board_scrap": 2}, ["basic_circuits"], "", "", [], {"receiver_nf_bonus": 1.0})
	_tech("power_electronics", "Electronics", 3, "Power Electronics", "MOSFET switching and DC-DC conversion for transmitter stages.", {"mosfet": 2, "copper_wire": 4}, ["semiconductor_tech"], "", "", [], {}, 2)
	_tech("advanced_circuits", "Electronics", 4, "Advanced Circuit Design", "Op-amp filters and microcontroller control.", {"opamp": 2, "microcontroller": 1}, ["power_electronics"], "", "", [], {}, 3)
	_tech("radio_receivers", "RF Engineering", 1, "Radio Receivers", "LC tanks and diode detectors. Unlocks the Battery-Powered FM Receiver.", {"copper_wire": 2}, ["basic_circuits"], "built_led_tester", "Build the LED tester first", ["fm_receiver"])
	_tech("antenna_theory", "RF Engineering", 2, "Antenna Theory", "Dipoles, gain and directivity. Unlocks the 3-Element Yagi.", {"aluminum_scrap": 2}, ["radio_receivers"], "tower_online", "Bring the tower online first", ["yagi_antenna"])
	_tech("rf_transmitters", "RF Engineering", 3, "RF Transmitters", "Oscillators and power amplifiers.", {"mosfet": 1, "transistor_npn": 2}, ["antenna_theory"], "", "", [], {}, 2)
	_tech("signal_amplification", "RF Engineering", 4, "Signal Amplification", "Low-noise preamps and linear PAs. Unlocks the Low-Noise Preamplifier.", {"semiconductor_salvage": 4}, ["rf_transmitters"], "", "", ["lna_preamp"], {}, 3)
	_tech("digital_modulation", "RF Engineering", 5, "Digital Modulation", "FSK and PSK data over radio.", {"rf_module": 1, "microcontroller": 1}, ["signal_amplification"], "", "", [], {}, 4)
	_tech("battery_tech", "Energy", 1, "Battery Technology", "Rebalance and recondition the battery bank: +50% capacity.", {"semiconductor_salvage": 1, "copper_wire": 2}, [], "workshop_powered", "Restore workshop power first", [], {"battery_capacity_mult": 1.5})
	_tech("solar_energy", "Energy", 2, "Solar Energy", "MPPT tracking for the roof array: +40% solar output.", {"solar_cell": 1, "copper_wire": 1}, ["battery_tech"], "", "", [], {"solar_mult": 1.4})
	_tech("power_management", "Energy", 3, "Power Management", "Smart load scheduling for remote sites.", {"voltage_regulator": 2, "relay": 2}, ["solar_energy"], "", "", [], {}, 2)
	_tech("grid_restoration", "Energy", 4, "Grid Restoration", "Bring a substation back online.", {"fuel_can": 3, "copper_wire": 10}, ["power_management"], "", "", [], {}, 4)
	_tech("radio_repeaters", "Networking", 1, "Radio Repeaters", "Receive and retransmit to bridge long distances.", {"transistor_npn": 2, "coax_cable": 2}, ["antenna_theory"], "", "", [], {}, 2)
	_tech("network_protocols", "Networking", 2, "Network Protocols", "Scheduling and addressing for shared channels.", {"microcontroller": 1}, ["radio_repeaters"], "", "", [], {}, 3)
	_tech("digital_comm", "Networking", 3, "Digital Communication", "Data and voice between distant cities. Unlocks the Short Wave Transceiver.", {"rf_module": 2}, ["network_protocols"], "", "", ["hf_transceiver"], {}, 4)
	_tech("advanced_networking", "Networking", 4, "Advanced Networking", "Mesh routing across the city.", {"rf_module": 4}, ["digital_comm"], "", "", [], {}, 5)
	_tech("tower_construction", "Infrastructure", 1, "Tower Construction", "Erect new masts on rooftops.", {"aluminum_rod": 6, "mechanical_parts": 6}, ["antenna_theory"], "", "", [], {}, 2)
	_tech("automated_maintenance", "Infrastructure", 2, "Automated Maintenance", "Self-test and remote reboot for nodes.", {"microcontroller": 2}, ["tower_construction"], "", "", [], {}, 4)
	_tech("advanced_stations", "Infrastructure", 3, "Advanced Communication Stations", "Satellite ground terminals. Unlocks the Lantern Uplink.", {"rf_module": 4, "solar_cell": 4}, ["automated_maintenance"], "", "", ["lantern_uplink"], {}, 5)

func _characters() -> void:
	var data := [
		["player", "You", "Electronics engineer", Color(1.0, 0.75, 0.35), "", "Ran a repair workshop before the Silence."],
		["mara", "Mara Okafor", "Harbor Settlement radio operator", Color(0.4, 0.9, 1.0), "HARBOR-1", "Former coast guard dispatcher. Has kept Harbor's old marine set running on car batteries."],
		["narrator", "", "", Color(0.75, 0.8, 0.9), "", ""],
		["carrier", "UNKNOWN", "Source unknown", Color(1.0, 0.35, 0.3), "104.3", "A transmission with no bearing."],
		["radio", "Radio", "", Color(0.6, 0.95, 0.7), "", ""],
	]
	for d in data:
		var c := CharacterData.new()
		c.id = d[0]
		c.display_name = d[1]
		c.role = d[2]
		c.color = d[3]
		c.callsign = d[4]
		c.bio = d[5]
		_save(c, "characters", c.id)

func _loc(id: String, name: String, kind: String, pos: Vector2, h: float, w: float, g: float, f: float, desc: String, flag := "") -> void:
	var l := LocationData.new()
	l.id = id
	l.display_name = name
	l.kind = kind
	l.map_pos = pos
	l.antenna_height = h
	l.tx_power_w = w
	l.gain_dbi = g
	l.frequency_mhz = f
	l.description = desc
	l.discovered_flag = flag
	_save(l, "locations", id)

func _locations() -> void:
	_loc("harbor", "Harbor Settlement", "settlement", Vector2(1700, 380), 14.0, 25.0, 3.0, 98.6, "41 survivors in the old ferry terminal. Marine radio on car batteries.", "heard_harbor")
	_loc("eas", "City Hall Emergency Beacon", "beacon", Vector2(1460, 1380), 12.0, 0.01, 2.0, 91.5, "An automated emergency broadcast still looping on a backup generator.", "")
	_loc("clinic", "Old Town Clinic", "settlement", Vector2(300, 590), 8.0, 0.0, 2.0, 0.0, "Went silent when the storms started.", "")
	_loc("railyard", "Rail Workers' Camp", "settlement", Vector2(1360, 1820), 8.0, 0.0, 2.0, 0.0, "Rumoured to have a diesel generator.", "")
	_loc("university", "Abandoned University", "landmark", Vector2(920, 500), 30.0, 0.0, 0.0, 0.0, "Its physics department ran a radio telescope.", "")

func _dlg(id: String, lines: Array, radio := false) -> void:
	var d := DialogueData.new()
	d.id = id
	d.lines = lines
	d.over_radio = radio
	_save(d, "dialogues", id)

func L(speaker: String, text: String, extra := {}) -> Dictionary:
	var d := {"speaker": speaker, "text": text}
	d.merge(extra)
	return d

func _dialogues() -> void:
	_dlg("intro", [
		L("narrator", "Nine days ago, at 03:12, every phone on Earth went silent."),
		L("narrator", "Then the internet. Then GPS. Then the emergency channels. No warning, no explanation. Just static."),
		L("narrator", "Cities became islands. Nobody knows who else is out there."),
		L("player", "Battery bank's almost flat again. The storm knocked the solar array offline."),
		L("player", "First things first: get the power station back up. Then I can think.", {"flag": "intro_done"}),
	])
	_dlg("power_on", [
		L("player", "Lights. Okay. Small victories."),
		L("player", "On night three, before it died, the old radio in the comm lab picked something up. A pattern, not noise."),
		L("player", "If anything is still transmitting, I want to hear it."),
	])
	_dlg("old_radio", [
		L("player", "Front-end transistor cracked, tank coil scorched. Something hit this set with far more energy than a station should."),
		L("player", "Not worth repairing. I'll build a receiver from scratch."),
		L("player", "Start simple. The research desk has my old notes on basic circuits.", {"flag": "radio_inspected", "journal": {"id": "j_old_radio", "title": "The burned receiver", "body": "The old receiver's front end was burned out by a strong RF pulse. Whatever I heard on night three was powerful.", "kind": "clue"}}),
	])
	_dlg("led_done", [
		L("player", "It glows. My hands still remember how to do this."),
		L("player", "A real receiver needs parts I don't have: an antenna, a tuning capacitor, a detector diode, a transistor, a speaker."),
		L("player", "The van outside, the electronics store across the street, that wrecked car. Time to go shopping."),
	])
	_dlg("parts_ready", [
		L("player", "That's everything on the list. Back to the bench."),
	])
	_dlg("carrier", [
		L("carrier", "· · ·   — — —   · · ·      7 ·· 3 ·· 1 ·· 2", {"sfx": "signal_lock"}),
		L("player", "It's the same strength no matter where the antenna points. No fading, no bearing."),
		L("player", "That's not how radio works. A transmitter is somewhere. This acts like it's everywhere."),
		L("player", "Seven, three, one, two. 03:12. The minute everything died.", {"journal": {"id": "rec_carrier_1", "title": "Recording #1: Carrier at 104.3 MHz", "body": "Repeating tones followed by '7 3 1 2'. Constant −97 dBm from every direction. Matches the time of the blackout: 03:12.", "kind": "recording"}}),
		L("player", "Keep scanning. If this thing is out there, maybe people are too."),
	])
	_dlg("voice_found", [
		L("radio", "...anyone... ...arbor settle... ...need... water purif... ...if you hear... 98.6...", {"sfx": "scan_tick"}),
		L("player", "A voice. A real person!"),
		L("player", "Barely above the noise though. My rooftop whip is too low and too weak."),
		L("player", "The old cell tower across the street. If I can get it working and run the feed line here, I gain thirty metres of height.", {"journal": {"id": "rec_harbor_1", "title": "Recording #2: Harbor, 98.6 MHz", "body": "A survivor calling from 'Harbor Settlement'. Signal garbled. Needs a better antenna, more height, or both.", "kind": "recording"}}),
	])
	_dlg("tower_online", [
		L("player", "Tower's alive. Feed line is carrying signal to the comm lab."),
		L("player", "Better, but the omni antenna spreads my power in every direction, including into the sea."),
		L("player", "A directional antenna would focus it toward Harbor. I need to brush up on antenna theory."),
	])
	_dlg("harbor_contact", [
		L("mara", "...this is Harbor Settlement, Mara speaking. Is... is someone actually there?"),
		L("mara", "", {"choices": [
			{"text": "Loud and clear, Mara. I'm an engineer, working out of the old workshop district.", "trust": 10, "reply": "Oh thank God. Nine days of calling into static. You're the first answer."},
			{"text": "I hear you. How many of you are there, and what do you need?", "trust": 5, "reply": "Forty-one. Fishermen, a nurse, six kids. We need water filters most, and medicine. But mostly we needed to know we're not alone."},
		]}),
		L("mara", "Listen. You hear the other one too? The tones and the numbers?"),
		L("player", "104.3. Seven, three, one, two."),
		L("mara", "It's on every band we have. The marine set, CB, even the weather radio. Same strength everywhere."),
		L("mara", "And our harbour master swears it started three seconds before the lights went out. Before.", {"journal": {"id": "clue_before", "title": "It started before", "body": "Mara: the carrier began three seconds BEFORE the blackout. Something caused it, or announced it.", "kind": "clue"}}),
		L("mara", "", {"choices": [
			{"text": "Then we find out who's sending it. Together. Keep this channel open.", "trust": 10, "reply": "We'll listen in shifts. Harbor-1 standing by, always."},
			{"text": "I need parts to build more equipment. Can Harbor trade?", "trust": 3, "flag": "harbor_trade_hint", "reply": "There's a drowned cargo ship at the pier full of electronics. Help us reach the other settlements and it's yours."},
		]}),
		L("mara", "There were others. The clinic in Old Town and the rail workers. They went quiet when the storms came. If your tower can reach us, maybe more towers can reach them."),
		L("narrator", "CHAPTER 1 COMPLETE: THE SILENCE IS BROKEN", {"flag": "chapter1_complete", "sfx": "quest_complete"}),
		L("narrator", "Two points on a map, connected. Somewhere, the carrier keeps counting."),
	], true)

func _mission(id: String, title: String, desc: String, objectives: Array, next: Array[String] = [], start_dlg := "", end_dlg := "", rewards := {}, side := false) -> void:
	var m := MissionData.new()
	m.id = id
	m.title = title
	m.description = desc
	m.objectives = objectives
	m.next_missions = next
	m.start_dialogue = start_dlg
	m.complete_dialogue = end_dlg
	m.rewards = rewards
	m.is_side = side
	_save(m, "missions", id)

func O(id: String, text: String, type: String, target: String, markers: Array = [], count := 1) -> Dictionary:
	return {"id": id, "text": text, "type": type, "target": target, "markers": markers, "count": count}

func _missions() -> void:
	_mission("m01_silence", "The Silence", "Restore power to the workshop so you can work.", [
		O("power", "Restore power at the power station (connect solar, close the main breaker)", "flag", "workshop_powered", ["power_station"]),
	], ["m02_dead_air"], "", "power_on", {"xp": {"engineering": 20}})
	_mission("m02_dead_air", "Dead Air", "The old receiver caught something before it died. Find out what is left of it, then relearn the basics.", [
		O("inspect", "Inspect the old radio in the communication lab", "flag", "radio_inspected", ["comm_lab"]),
		O("study", "Research Basic Circuits at the research station", "research", "basic_circuits", ["research_station"]),
		O("build_led", "Build the LED Continuity Tester at the electronics bench", "build", "led_tester", ["electronics_bench"]),
	], ["m03_parts_run", "s01_supplies", "s02_recordings"], "", "led_done", {"xp": {"engineering": 30}})
	_mission("m03_parts_run", "Parts Run", "Research radio receivers and scavenge the parts you don't have.", [
		O("research", "Research Radio Receivers at the research station", "research", "radio_receivers", ["research_station"]),
		O("antenna", "Find a telescopic antenna (abandoned van outside)", "item", "telescopic_antenna", ["van"]),
		O("varcap", "Find a variable capacitor (electronics store shelves)", "item", "capacitor_variable", ["store_shelf"]),
		O("diode", "Find a germanium diode (electronics store counter)", "item", "diode_germanium", ["store_counter"]),
		O("salvage", "Salvage the wrecked car's radio for a transistor and speaker (needs the toolkit)", "flag", "car_salvaged", ["car"]),
	], ["m04_receiver"], "", "parts_ready", {"xp": {"exploration": 60}})
	_mission("m04_receiver", "Second Ear", "Build a receiver and listen to what is still out there.", [
		O("build", "Build the FM Receiver at the electronics bench", "build", "fm_receiver", ["electronics_bench"]),
		O("install", "Install the receiver in the communication lab", "flag", "installed_receiver", ["comm_lab"]),
		O("scan", "Scan the band for the strange transmission", "flag", "heard_carrier", ["comm_lab"]),
	], ["m05_voices"], "", "carrier", {"xp": {"communication": 40}})
	_mission("m05_voices", "Voices in the Static", "Something else is on the band. Something human.", [
		O("voice", "Find the faint voice on the band (try between 95 and 102 MHz)", "flag", "heard_harbor", ["comm_lab"]),
	], ["m06_height"], "", "voice_found", {"xp": {"communication": 30}})
	_mission("m06_height", "Height Advantage", "Get the old cell tower working and feed its antenna into the workshop.", [
		O("repair", "Repair the tower junction box (fuse + 2 copper wire)", "flag", "tower_repaired", ["tower"]),
		O("power", "Switch on the TOWER circuit at the power station", "flag", "tower_online", ["power_station"]),
	], ["m07_first_connection"], "", "tower_online", {"xp": {"engineering": 40}})
	_mission("m07_first_connection", "First Connection", "Focus your signal and reach Harbor Settlement.", [
		O("theory", "Research Antenna Theory", "research", "antenna_theory", ["research_station"]),
		O("build", "Build the 3-Element Yagi at the electronics bench (rods in the dumpster)", "build", "yagi_antenna", ["electronics_bench", "dumpster"]),
		O("mount", "Mount the Yagi on the tower", "flag", "yagi_mounted", ["tower"]),
		O("link", "At the network console, aim and power the tower to link with Harbor (SNR ≥ 10 dB)", "link", "harbor", ["network_console"]),
		O("talk", "Call Harbor from the radio in the communication lab", "flag", "dlg_harbor_contact", ["comm_lab"]),
	], [], "", "", {"xp": {"communication": 80}, "items": {"first_aid": 1}})
	_mission("s01_supplies", "Stock Up", "Side mission: you can't build on an empty stomach. Gather supplies.", [
		O("food", "Have 3 cans of food", "item", "canned_food", [], 3),
		O("water", "Have 3 water bottles", "item", "water_bottle", [], 3),
	], [], "", "", {"xp": {"exploration": 30}, "items": {"energy_bar": 2}}, true)
	_mission("s02_recordings", "What the City Remembers", "Side mission: find the three notes that explain what happened at 03:12.", [
		O("n1", "Read your own notes on the research desk", "flag", "note_workshop", ["research_station"]),
		O("n2", "Find the tower maintenance log", "flag", "note_tower", ["tower_cabinet"]),
		O("n3", "Find the store owner's note", "flag", "note_store", ["store_counter"]),
	], [], "", "", {"xp": {"exploration": 50}, "items": {"semiconductor_salvage": 2}}, true)

# ======================================================================
# Survivors (v0.4, Milestone 1)
# ======================================================================

func _npc(d: Dictionary) -> void:
	var c := CharacterData.new()
	c.id = d["id"]
	c.display_name = d["name"]
	c.role = d["role"]
	c.color = d["color"]
	c.bio = d.get("bio", "")
	c.callsign = d.get("callsign", "")
	c.category = d["category"]
	c.personality = d["personality"]
	c.background = d["background"]
	c.skills = d.get("skills", {})
	c.home = d.get("home", "street")
	c.spot = d.get("spot", Vector3.ZERO)
	c.facing = d.get("facing", 0.0)
	c.appear_if = d.get("appear_if", {})
	c.talks = d.get("talks", [])
	c.barks = d.get("barks", [])
	c.recruitable = d.get("recruitable", false)
	c.recruit_if = d.get("recruit_if", {})
	c.perk = d.get("perk", "")
	c.work_spot = d.get("work_spot", Vector3.ZERO)
	c.likes = d.get("likes", [])
	c.stock = d.get("stock", {})
	c.look = d.get("look", {})
	_save(c, "characters", c.id)

func _survivors() -> void:
	_npc({
		"id": "ravi", "name": "Ravi Menon", "role": "Trader, owner of the electronics store",
		"color": Color(1.0, 0.78, 0.35), "category": "trader",
		"personality": "Shrewd and warm. Talks in prices, remembers every favour.",
		"background": "Ran the electronics store across the street for twenty years. On day two he drove the shop's generators to Harbor. Every few days he walks back to salvage stock and trade with whoever is still around.",
		"bio": "The 'R.' who left the note on the till.",
		"skills": {"Trading": 5, "Scavenging": 3, "Electronics": 2},
		"spot": Vector3(-2.2, 0, -13.7), "facing": 2.3,
		"talks": [
			{"if": {"not_flag": "dlg_ravi_intro"}, "dialogue": "ravi_intro"},
			{"dialogue": "ravi_talk"},
		],
		"barks": [
			{"text": "Warm hands, cold prices. Come and see."},
			{"if": {"flag": "tower_online"}, "text": "Your tower woke the whole street. Good for business."},
			{"if": {"not_flag": "workshop_powered"}, "text": "No lights in your workshop yet? Batteries, my friend. Batteries."},
		],
		"likes": ["canned_food", "fuel_can", "water_bottle"],
		"stock": {"canned_food": 2, "water_bottle": 2, "copper_wire": 4, "resistor_220": 3, "capacitor_ceramic": 3,
			"zener_diode": 2, "rectifier_diode": 3, "capacitor_electrolytic": 2, "battery_9v": 1, "coax_cable": 1, "mechanical_parts": 3, "semiconductor_salvage": 2, "aluminum_rod": 2, "relay": 1},
		"look": {"jacket": Color(0.45, 0.3, 0.2), "pants": Color(0.25, 0.22, 0.2), "skin": Color(0.55, 0.38, 0.27),
			"scarf": Color(0.8, 0.6, 0.2), "hat": "wide", "hat_color": Color(0.3, 0.24, 0.17), "height": 0.97, "extra": "satchel"},
	})
	_npc({
		"id": "bill", "name": "Bill Okoye", "role": "Retired bus driver",
		"color": Color(0.7, 0.85, 1.0), "category": "survivor",
		"personality": "Patient and funny. Stubborn about his routines.",
		"background": "Drove the number 14 bus for thirty-one years. He still waits at the stop every morning, because his daughter Leila, a nurse, used to take that bus home from the hospital.",
		"skills": {"City knowledge": 5, "Driving": 5, "Patience": 4},
		"spot": Vector3(-15.4, 0, -10.4), "facing": -1.2,
		"talks": [
			{"if": {"not_flag": "dlg_bill_intro"}, "dialogue": "bill_intro"},
			{"if": {"mission_active": "s04_bill_battery", "item": ["battery_9v", 1]}, "dialogue": "bill_battery_done"},
			{"if": {"flag": "met_leila", "not_flag": "told_bill_leila"}, "dialogue": "bill_leila"},
			{"dialogue": "bill_talk"},
		],
		"barks": [
			{"text": "Number 14 is running late. Nine days late."},
			{"if": {"flag": "bill_radio_working"}, "text": "Still looping, that beacon. Nice to hear a voice, even a recorded one."},
			{"if": {"flag": "chapter1_complete"}, "text": "They say you reached the Harbor. Leila might hear about it."},
		],
		"likes": ["canned_food", "energy_bar", "first_aid"],
		"look": {"jacket": Color(0.2, 0.3, 0.45), "pants": Color(0.3, 0.3, 0.32), "skin": Color(0.36, 0.24, 0.17),
			"scarf": Color(0.7, 0.2, 0.15), "hat": "cap", "hat_color": Color(0.18, 0.22, 0.35), "height": 0.95, "extra": "cane"},
	})
	_npc({
		"id": "tomas", "name": "Tomas Varga", "role": "Bus depot mechanic",
		"color": Color(0.95, 0.6, 0.3), "category": "mechanic",
		"personality": "Gruff and practical. Hates waste, loves a good tool.",
		"background": "Kept the city's buses running for fifteen years. A fire took his garage on day four. He followed the sound of your inverter humming.",
		"skills": {"Mechanics": 5, "Welding": 4, "Electrical": 3},
		"spot": Vector3(-7.4, 0, -22.6), "facing": 0.6,
		"appear_if": {"flag": "workshop_powered"},
		"talks": [
			{"if": {"not_flag": "dlg_tomas_intro"}, "dialogue": "tomas_intro"},
			{"if": {"flag": "s12_asked_ines", "not_flag": "s12_done"}, "dialogue": "s12_tell"},
			{"if": {"flag": "chapter2_complete", "mission_not_started": "s12_the_other_varga"}, "dialogue": "s12_start"},
			{"if": {"recruited": "tomas"}, "dialogue": "tomas_crew"},
			{"dialogue": "tomas_talk"},
		],
		"barks": [
			{"if": {"not_recruited": "tomas"}, "text": "This van's alternator is still good. Shame about everything else."},
			{"if": {"recruited": "tomas", "not_flag": "power_line_repaired"}, "text": "That fallen line on the corner. I could make it carry current again."},
			{"if": {"flag": "power_line_repaired"}, "text": "Hear that? Current in the street again."},
		],
		"recruitable": true,
		"recruit_if": {"trust": ["tomas", 25], "mission_done": "s05_tomas_tools"},
		"perk": "infrastructure_repair",
		"work_spot": Vector3(2.6, 0, 2.8),
		"likes": ["mechanical_parts", "toolkit", "fuel_can"],
		"look": {"jacket": Color(0.18, 0.25, 0.38), "pants": Color(0.18, 0.25, 0.38), "skin": Color(0.82, 0.66, 0.54),
			"scarf": Color(0.2, 0.2, 0.2), "hat": "cap", "hat_color": Color(0.6, 0.15, 0.1), "height": 1.06, "extra": "vest"},
	})
	_npc({
		"id": "asha", "name": "Asha Rao", "role": "Electrical engineering student",
		"color": Color(0.45, 1.0, 0.8), "category": "engineer",
		"personality": "Curious, precise and a little reckless. Asks why before how.",
		"background": "Final-year electrical engineering student at the university. She saw your workshop lights from a rooftop three streets away and came to see who still knew how to solder.",
		"skills": {"Electronics": 4, "Programming": 4, "RF": 2},
		"spot": Vector3(2.8, 0, -8.8), "facing": 2.6,
		"appear_if": {"built": "led_tester"},
		"talks": [
			{"if": {"not_flag": "dlg_asha_intro"}, "dialogue": "asha_intro"},
			{"if": {"recruited": "asha"}, "dialogue": "asha_crew"},
			{"dialogue": "asha_talk"},
		],
		"barks": [
			{"if": {"not_recruited": "asha"}, "text": "Is that a germanium detector? Old school. I love it."},
			{"if": {"recruited": "asha"}, "text": "Hand me the scrap boards. There are parts in there."},
			{"if": {"flag": "heard_carrier"}, "text": "Same strength from every direction. That should be impossible."},
		],
		"recruitable": true,
		"recruit_if": {"trust": ["asha", 30], "researched": "semiconductor_tech"},
		"perk": "bench_assist",
		"work_spot": Vector3(-1.4, 0, 2.9),
		"likes": ["opamp", "microcontroller", "semiconductor_salvage", "energy_bar"],
		"look": {"jacket": Color(0.15, 0.45, 0.45), "pants": Color(0.2, 0.2, 0.25), "skin": Color(0.6, 0.42, 0.3),
			"scarf": Color(0.85, 0.75, 0.3), "hat": "none", "height": 0.94, "extra": "goggles"},
	})
	_npc({
		"id": "sam", "name": "Sam Achebe", "role": "Amateur radio operator",
		"color": Color(0.55, 0.85, 1.0), "category": "radio_operator", "callsign": "5N-SAM",
		"personality": "Calm and methodical. Speaks in call signs and signal reports.",
		"background": "Licensed amateur radio operator for twenty years. When your tower came on the air he packed his handheld and walked across the city to find the station.",
		"skills": {"RF": 5, "Morse": 5, "Antennas": 3},
		"spot": Vector3(17.0, 0, -28.2), "facing": -2.0,
		"appear_if": {"flag": "chapter1_complete"},
		"talks": [
			{"if": {"not_flag": "dlg_sam_intro"}, "dialogue": "sam_intro"},
			{"if": {"recruited": "sam"}, "dialogue": "sam_crew"},
			{"dialogue": "sam_talk"},
		],
		"barks": [
			{"text": "Your tower is putting out a clean signal. Five by nine."},
			{"if": {"recruited": "sam"}, "text": "I'll keep a log of everything on the band."},
		],
		"recruitable": true,
		"recruit_if": {"trust": ["sam", 20]},
		"perk": "channel_monitor",
		"work_spot": Vector3(0.6, 0, 3.4),
		"likes": ["coax_cable", "rf_connector", "battery_9v"],
		"look": {"jacket": Color(0.32, 0.36, 0.2), "pants": Color(0.2, 0.2, 0.2), "skin": Color(0.3, 0.2, 0.14),
			"scarf": Color(0.2, 0.5, 0.7), "hat": "headphones", "height": 1.02, "extra": "satchel"},
	})

func _survivor_dialogues() -> void:
	# ---------------- Ravi, trader
	_dlg("ravi_intro", [
		L("ravi", "Easy, easy. I'm only warming my hands. You must be the one with the lights."),
		L("player", "And you are?"),
		L("ravi", "Ravi Menon. That store with the broken window was mine. Still is, if anyone asks."),
		L("ravi", "", {"choices": [
			{"text": "You're 'R.' from the note on the till.", "trust": 6, "reply": "Ha! You read it. I took the generators to Harbor. They needed them more than my stock did."},
			{"text": "That store saved my life. I took parts from it.", "trust": 3, "reply": "Good. Better they work in your hands than rot on a shelf. Next time, you pay. In trade."},
		]}),
		L("ravi", "I come back every few days for salvage. Food, wire, components. Bring me things I can sell at Harbor and I'll give you things you can build with."),
		L("ravi", "Fair prices. Fairer for friends.", {"journal": {"id": "people_ravi", "title": "Ravi Menon, trader", "body": "The store owner, 'R.' from the note. Trades food, wire and components at the burn barrel on my street. Prices improve as he trusts me.", "kind": "note"}}),
	])
	_dlg("ravi_talk", [
		L("ravi", "My favourite customer. What do you need?", {"if": {"trust": ["ravi", 30]}, "goto": "hub"}),
		L("ravi", "Back again. What do you need?"),
		L("ravi", "", {"label": "hub", "choices": [
			{"text": "Let's trade.", "actions": ["open:trade:ravi"], "end": true, "reply": "Show me what you've got."},
			{"text": "Need any help?", "if": {"mission_not_started": "s03_ravi_ledger"}, "goto": "ledger_offer", "reply": "Help? Hmm. Maybe."},
			{"text": "Here are the chips you wanted.", "if": {"mission_active": "s03_ravi_ledger", "item": ["semiconductor_salvage", 3]}, "goto": "ledger_done"},
			{"text": "What's the word in the city?", "goto": "news", "reply": "Let me think."},
			{"text": "That signal on 104.3. Is it a message or a weapon?", "if": {"flag": "heard_carrier", "undecided": "signal_view"}, "goto": "signal_q"},
			{"text": "See you around, Ravi.", "end": true, "reply": "Keep your feet dry."},
		]}),
		{"label": "ledger_offer"},
		L("ravi", "Harbor wants chips. Salvaged semiconductors, any kind. Three of them and I'll owe you, and I always pay my debts."),
		L("ravi", "", {"choices": [
			{"text": "Three chips. I'll find them.", "actions": ["start_mission:s03_ravi_ledger"], "trust": 3, "reply": "Rubble piles, dead electronics, scrap boards. They're around.", "goto": "hub"},
			{"text": "Not right now.", "reply": "The offer stays open.", "goto": "hub"},
		]}),
		{"label": "ledger_done"},
		L("ravi", "Let me see. Good, good, these are still alive.", {"actions": ["take:semiconductor_salvage:3", "flag:ravi_ledger_done", "trust:ravi:15"]}),
		L("ravi", "As promised: connectors for your antennas, and better prices from now on.", {"goto": "hub"}),
		{"label": "news"},
		L("ravi", "Harbor is nervous. Forty-one people and one marine radio. They think nobody else made it.", {"if": {"not_flag": "chapter1_complete"}, "goto": "hub"}),
		L("ravi", "Since your call reached them, Harbor talks about you like a saint. Don't let it go to your head.", {"if": {"flag": "chapter1_complete"}, "goto": "hub"}),
		{"label": "signal_q"},
		L("ravi", "I hear people arguing about it at Harbor. What do you think it is?"),
		L("ravi", "", {"choices": [
			{"text": "A message. Someone wants to be found.", "actions": ["decision:signal_view:message"], "reply": "Hopeful. I like that. Most people are scared of it.", "goto": "hub"},
			{"text": "A weapon, or a warning. It came before the blackout.", "actions": ["decision:signal_view:weapon"], "reply": "Then be careful who you answer, my friend.", "goto": "hub"},
		]}),
	])
	# ---------------- Bill, survivor
	_dlg("bill_intro", [
		L("bill", "Morning. Or evening. I've stopped checking."),
		L("player", "Are you waiting for something?"),
		L("bill", "The number 14. Thirty-one years I drove it. My daughter Leila took it home from the hospital every night."),
		L("bill", "", {"choices": [
			{"text": "Have you heard from her?", "trust": 8, "reply": "Not since the lights went out. The hospital is across the river. Too far for these knees."},
			{"text": "You shouldn't sit out in the rain.", "trust": 3, "reply": "I've sat in worse. The bus shelter keeps most of it off."},
		]}),
		L("bill", "My pocket radio would keep me company, but the battery's flat. Nine volts. You wouldn't have one?", {"actions": ["start_mission:s04_bill_battery"]}),
	])
	_dlg("bill_battery_done", [
		L("player", "Here. A nine-volt battery for your radio."),
		L("bill", "Bless you.", {"actions": ["take:battery_9v:1", "flag:bill_radio_working", "trust:bill:15"], "sfx": "radio_static"}),
		L("radio", "...this is the city emergency broadcast system. Remain indoors. Boil water. Shelters at the hospital and the university..."),
		L("bill", "The hospital is a shelter! Then Leila might still be there.", {"journal": {"id": "clue_hospital", "title": "The hospital was a shelter", "body": "Bill's radio picked up the looping emergency broadcast: shelters were set up at the hospital and the university. His daughter Leila is a nurse at the hospital.", "kind": "clue"}}),
		L("bill", "Take this. I kept it for an emergency, and you're the closest thing to one I've met.", {"actions": ["give:first_aid:1"]}),
	])
	_dlg("bill_talk", [
		L("bill", "Still here. Still waiting.", {"if": {"not_flag": "bill_radio_working"}, "goto": "hub"}),
		L("bill", "Listening to the beacon. Same message every four minutes. It's company."),
		L("bill", "", {"label": "hub", "choices": [
			{"text": "Tell me about the city.", "goto": "city", "reply": "What do you want to know?"},
			{"text": "If I can reach the hospital, I'll look for Leila.", "if": {"flag": "bill_radio_working", "not_flag": "promised_bill"}, "trust": 10, "flag": "promised_bill", "actions": ["start_mission:s06_leila"], "reply": "Leila Okoye. Short, loud, always laughing. Tell her the old man is fine.", "goto": "hub"},
			{"text": "Take care, Bill.", "end": true, "reply": "You too. Mind the puddles."},
		]}),
		{"label": "city"},
		L("bill", "The 14 ran from here past the electronics market, over the bridge to the hospital, then up the hill to the university."),
		L("bill", "The substation by the railway fed this whole side of town. When it blew, everything went dark at once.", {"journal": {"id": "clue_bus_route", "title": "Bus route 14", "body": "Bill's old route: the electronics market, the bridge, the hospital, the university on the hill. The substation by the railway fed this side of town.", "kind": "note"}, "goto": "hub"}),
	])
	# ---------------- Tomas, mechanic
	_dlg("tomas_intro", [
		L("tomas", "You're the one with the inverter. I could hear it humming from two blocks away."),
		L("player", "And you are?"),
		L("tomas", "Tomas. I fixed buses at the depot until the fire took it. Now I fix whatever is left."),
		L("tomas", "", {"choices": [
			{"text": "I could use a mechanic. Want to work with me?", "trust": 5, "reply": "Maybe. I don't work without tools, and mine burned."},
			{"text": "Sorry about your garage.", "trust": 8, "reply": "Thanks. Fifteen years of tools. Gone in one night."},
		]}),
		L("tomas", "Bring me three sets of mechanical parts and two lengths of copper wire. I'll make a kit, and then we'll see what we can fix together.", {"actions": ["start_mission:s05_tomas_tools"]}),
	])
	_dlg("tomas_talk", [
		L("tomas", "Got my parts?", {"if": {"mission_active": "s05_tomas_tools"}}),
		L("tomas", "Good to see you.", {"if": {"not_flag": "tomas_tools_done", "mission_not_started": "s05_tomas_tools"}}),
		L("tomas", "The new kit works. Best tools I've had in years.", {"if": {"flag": "tomas_tools_done"}}),
		L("tomas", "", {"label": "hub", "choices": [
			{"text": "Here are the parts and the wire.", "if": {"mission_active": "s05_tomas_tools", "items": {"mechanical_parts": 3, "copper_wire": 2}, "not_flag": "tomas_tools_done"}, "show_locked": true, "goto": "tools_done"},
			{"text": "Come and work at my workshop.", "if": {"trust": ["tomas", 25], "mission_done": "s05_tomas_tools"}, "show_locked": true, "goto": "join"},
			{"text": "What could we fix around here?", "goto": "fix", "reply": "Plenty."},
			{"text": "Later, Tomas.", "end": true, "reply": "Mm."},
		]}),
		{"label": "tools_done"},
		L("tomas", "Bolts, brackets, good copper. Give me a minute.", {"actions": ["take:mechanical_parts:3", "take:copper_wire:2", "flag:tomas_tools_done", "trust:tomas:20"], "sfx": "solder"}),
		L("tomas", "There. A proper kit. I owe you.", {"goto": "hub"}),
		{"label": "fix"},
		L("tomas", "That power line on the corner, for a start. The street feed from the substation still has a little current in it. Splice it into your battery bank and you charge at night too."),
		L("tomas", "I'd need a fuse and some copper, and a reason to stay.", {"goto": "hub"}),
		{"label": "join"},
		L("tomas", "A roof, a bench and people who don't waste things. All right. I'm in.", {"actions": ["recruit:tomas"]}),
		L("tomas", "Talk to me at the workshop when you want that line fixed.", {"end": true}),
	])
	_dlg("tomas_crew", [
		L("tomas", "Boss.", {"if": {"not_flag": "power_line_repaired"}}),
		L("tomas", "The line's holding. Battery's never been happier.", {"if": {"flag": "power_line_repaired"}}),
		L("tomas", "", {"label": "hub", "choices": [
			{"text": "Fix the fallen power line. (1 fuse, 3 copper wire)", "if": {"not_flag": "power_line_repaired", "items": {"copper_wire": 3, "fuse_10a": 1}}, "show_locked": true, "goto": "line"},
			{"text": "How are you settling in?", "goto": "chat", "reply": "Better than the depot floor."},
			{"text": "Carry on.", "end": true, "reply": "Always."},
		]}),
		{"label": "line"},
		L("tomas", "Right. Stay off the wet tarmac while I work.", {"if": {"item": ["fuse_10a", 1]}, "actions": ["take:fuse_10a:1", "take:copper_wire:3", "repair_power_line", "xp:engineering:40"], "sfx": "spark", "goto": "line_ok"}),
		L("tomas", "I need a fuse too. Ten amps. Find one and come back.", {"goto": "hub"}),
		{"label": "line_ok"},
		L("tomas", "Done. Forty-five watts, day and night, as long as the substation holds.", {"goto": "hub"}),
		{"label": "chat"},
		L("tomas", "Asha talks too much and Ravi overcharges. I like it here.", {"if": {"recruited": "asha"}, "goto": "hub"}),
		L("tomas", "It's quiet. I like quiet.", {"goto": "hub"}),
	])
	# ---------------- Asha, engineer
	_dlg("asha_intro", [
		L("asha", "Hi! Sorry. I saw your lights from the roof of the dorms. Nobody else has lights."),
		L("player", "Who are you?"),
		L("asha", "Asha. Electrical engineering, final year. Well. It was final year."),
		L("asha", "", {"choices": [
			{"text": "An engineer! I could use help at the bench.", "trust": 8, "reply": "Really? I mean, yes. If you'll have me."},
			{"text": "It isn't safe to walk around at night.", "trust": 4, "reply": "Neither is sitting in a dark dorm listening to static."},
		]}),
		L("asha", "Can I ask what you're building? That LED tester was neat, but it isn't why you have an antenna on the roof."),
		L("player", "A receiver. Something is transmitting, and I want to hear it."),
		L("asha", "Okay, I'm hooked. Show me your semiconductor work sometime. If you can match transistors properly, I'll help with everything else.", {"journal": {"id": "people_asha", "title": "Asha Rao, engineer", "body": "An engineering student from the university. She'll join me if she trusts me and sees I've researched Semiconductor Technology.", "kind": "note"}}),
	])
	_dlg("asha_talk", [
		L("asha", "Hey! What are we building today?"),
		L("asha", "", {"label": "hub", "choices": [
			{"text": "Join me at the workshop. We'd build more together.", "if": {"trust": ["asha", 30], "researched": "semiconductor_tech"}, "show_locked": true, "goto": "join"},
			{"text": "Explain LC resonance to me like I'm tired.", "trust": 3, "goto": "lc"},
			{"text": "What's the university like now?", "goto": "uni", "reply": "Weird."},
			{"text": "See you, Asha.", "end": true, "reply": "Bye! Don't touch the high-voltage side without me."},
		]}),
		{"label": "lc"},
		L("asha", "A coil stores energy in a magnetic field, a capacitor stores it in an electric field. They pass it back and forth like a swing."),
		L("asha", "The swing has one natural speed: f equals one over two pi root LC. Change C and you change the station.", {"goto": "hub"}),
		{"label": "uni"},
		L("asha", "Empty halls, a few students camping in the library. The physics department had a radio telescope on the roof. Nobody has been up there since the blackout.", {"journal": {"id": "clue_telescope", "title": "Radio telescope", "body": "Asha says the university's physics department had a radio telescope on the roof. Nobody has checked it since the blackout.", "kind": "clue"}, "goto": "hub"}),
		{"label": "join"},
		L("asha", "Yes! Okay. I'm bringing my multimeter. It's better than yours.", {"actions": ["recruit:asha"]}),
		L("asha", "Bring me circuit board scrap and I'll strip it for parts. Two boards per part, usually.", {"end": true}),
	])
	_dlg("asha_crew", [
		L("asha", "Bench is warm, soldering iron is hot. What do you need?"),
		L("asha", "", {"label": "hub", "choices": [
			{"text": "Strip some scrap boards for parts. (2 circuit board scrap)", "if": {"item": ["circuit_board_scrap", 2]}, "show_locked": true, "actions": ["salvage"], "reply": "Desoldering. Give me a second... there.", "goto": "hub"},
			{"text": "What do you make of the carrier?", "if": {"flag": "heard_carrier"}, "goto": "carrier", "reply": "Honestly? It scares me a bit."},
			{"text": "Thanks, Asha.", "end": true, "reply": "Anytime."},
		]}),
		{"label": "carrier"},
		L("asha", "A real transmitter has a direction. Signal strength falls with distance. This doesn't. Either there are thousands of transmitters, or it isn't coming through the air the way ours do.", {"goto": "hub"}),
	])
	# ---------------- Sam, radio operator
	_dlg("sam_intro", [
		L("sam", "Station on 98.6, this is 5N-SAM, portable. I think I found you."),
		L("player", "You walked here? Across the city?"),
		L("sam", "Two days. I heard your carrier come up, clean as a bell, and thought: that's an operator who knows what they're doing."),
		L("sam", "", {"choices": [
			{"text": "Welcome. We could use an experienced operator.", "trust": 10, "reply": "Twenty years on the air. I'd like to be useful again."},
			{"text": "How do I know I can trust you?", "trust": 2, "reply": "Fair question. Check my log. Every contact, every frequency, since the blackout."},
		]}),
		L("sam", "I've logged the 104.3 carrier from four different places. Same strength in every one. It shouldn't be possible.", {"journal": {"id": "people_sam", "title": "Sam Achebe, 5N-SAM", "body": "An amateur radio operator who walked across the city to find my station. His log shows the 104.3 carrier at identical strength from four places.", "kind": "clue"}}),
	])
	_dlg("sam_talk", [
		L("sam", "5N-SAM, listening."),
		L("sam", "", {"label": "hub", "choices": [
			{"text": "Join the station. Keep watch on the band with me.", "if": {"trust": ["sam", 20]}, "show_locked": true, "goto": "join"},
			{"text": "Should we answer the carrier?", "if": {"undecided": "answer_carrier"}, "goto": "answer", "reply": "Good question."},
			{"text": "Anything odd on the bands besides the carrier?", "if": {"mission_not_started": "s08_hunt_voice"}, "goto": "hunt1"},
			{"text": "I found the voice. What else is out there?", "if": {"mission_done": "s08_hunt_voice", "mission_not_started": "s09_hunt_hash"}, "goto": "hunt2"},
			{"text": "The hash is gone. Anything left?", "if": {"mission_done": "s09_hunt_hash", "mission_not_started": "s10_hunt_bursts", "flag": "read_dn_university_telescope"}, "show_locked": true, "goto": "hunt3"},
			{"text": "There's something riding on the carrier now.", "if": {"flag": "chapter1_complete", "mission_not_started": "c2_01_echoes"}, "goto": "c2"},
			{"text": "Seventy-three, Sam.", "end": true, "reply": "Seventy-three. Best regards."},
		]}),
		{"label": "answer"},
		L("sam", "Transmitting back tells whoever runs it exactly where we are. Not answering means we never learn who they are."),
		L("sam", "", {"choices": [
			{"text": "We listen first. Nobody transmits on 104.3 yet.", "actions": ["decision:answer_carrier:wait"], "trust": 5, "reply": "Agreed. Listen, log, learn.", "goto": "hub"},
			{"text": "When we're ready, we answer.", "actions": ["decision:answer_carrier:answer"], "trust": 5, "reply": "Then let's be ready.", "goto": "hub"},
		]}),
		{"label": "hunt1"},
		L("sam", "There's a voice on 106.7. Weak, someone counting names. It comes and goes."),
		L("sam", "Take my field scanner. It has a little Yagi. Point it, find the loudest direction, write the bearing down, then do it again from another district. Where the lines cross, that's your transmitter.", {"actions": ["give:df_kit:1", "start_mission:s08_hunt_voice"], "goto": "hub"}),
		{"label": "hunt2"},
		L("sam", "Up on two metres, around 145, there's a wide hash across half the band. Something electrical, not a transmitter. Find it and switch it off and the band goes quiet again.", {"actions": ["start_mission:s09_hunt_hash"], "goto": "hub"}),
		{"label": "hunt3"},
		L("sam", "Short data bursts on 433.92. Somebody's key fob sits right next to it, so a wide filter mixes them up. Use the narrow filter, and step a few kilohertz off if you have to.", {"actions": ["start_mission:s10_hunt_bursts"], "goto": "hub"}),
		{"label": "c2"},
		L("sam", "Bursts. Between the numbers, ever since your link to Harbor went up. Short, regular, and never quite the same twice."),
		L("sam", "I think something heard us. Let's find out what it's saying.", {"actions": ["story:begin"], "goto": "hub"}),
		{"label": "join"},
		L("sam", "I'd be honoured. I'll set up my log by the comm lab.", {"actions": ["recruit:sam"]}),
		L("sam", "I'll keep a watch on every frequency. You'll hear things you'd have missed.", {"end": true}),
	])
	_dlg("sam_crew", [
		L("sam", "Band's quiet apart from the carrier. Still counting."),
		L("sam", "", {"label": "hub", "choices": [
			{"text": "Any tips for longer links?", "goto": "tips", "reply": "Always."},
			{"text": "Anything odd on the bands besides the carrier?", "if": {"mission_not_started": "s08_hunt_voice"}, "goto": "hunt1"},
			{"text": "I found the voice. What else is out there?", "if": {"mission_done": "s08_hunt_voice", "mission_not_started": "s09_hunt_hash"}, "goto": "hunt2"},
			{"text": "The hash is gone. Anything left?", "if": {"mission_done": "s09_hunt_hash", "mission_not_started": "s10_hunt_bursts", "flag": "read_dn_university_telescope"}, "show_locked": true, "goto": "hunt3"},
			{"text": "There's something riding on the carrier now.", "if": {"flag": "chapter1_complete", "mission_not_started": "c2_01_echoes"}, "goto": "c2"},
			{"text": "How do I take a good bearing?", "if": {"item": "df_kit"}, "goto": "df_tips"},
			{"text": "Carry on, Sam.", "end": true, "reply": "Roger."},
		]}),
		{"label": "tips"},
		L("sam", "Height beats power. Doubling your transmit power buys three decibels. Getting above the rooftops can buy twenty."),
		L("sam", "And aim. A Yagi pointed ten degrees off loses more than you'd think.", {"goto": "hub"}),
		{"label": "df_tips"},
		L("sam", "Sweep all the way round first. The peak is the transmitter; a smaller bump is usually a reflection off a building."),
		L("sam", "Take bearings from places far apart, so the lines cross steeply. Two lines nearly parallel tell you almost nothing.", {"goto": "hub"}),
		{"label": "hunt1"},
		L("sam", "There's a voice on 106.7. Weak, someone counting names. It comes and goes."),
		L("sam", "Take my field scanner. It has a little Yagi. Point it, find the loudest direction, write the bearing down, then do it again from another district. Where the lines cross, that's your transmitter.", {"actions": ["give:df_kit:1", "start_mission:s08_hunt_voice"], "goto": "hub"}),
		{"label": "hunt2"},
		L("sam", "Up on two metres, around 145, there's a wide hash across half the band. Something electrical, not a transmitter. Find it and switch it off and the band goes quiet again.", {"actions": ["start_mission:s09_hunt_hash"], "goto": "hub"}),
		{"label": "hunt3"},
		L("sam", "Short data bursts on 433.92. Somebody's key fob sits right next to it, so a wide filter mixes them up. Use the narrow filter, and step a few kilohertz off if you have to.", {"actions": ["start_mission:s10_hunt_bursts"], "goto": "hub"}),
		{"label": "c2"},
		L("sam", "Bursts. Between the numbers, ever since your link to Harbor went up. Short, regular, and never quite the same twice."),
		L("sam", "I think something heard us. Let's find out what it's saying.", {"actions": ["story:begin"], "goto": "hub"}),
	])

func _survivor_missions() -> void:
	var m := _side_mission("s03_ravi_ledger", "Chips for Harbor", "Ravi needs salvaged semiconductors to trade at Harbor.", "ravi", [
		O("chips", "Collect 3 semiconductor salvage", "item", "semiconductor_salvage", [], 3),
		O("give", "Give them to Ravi at the burn barrel", "flag", "ravi_ledger_done", ["npc_ravi"]),
	], {"xp": {"exploration": 30}, "items": {"rf_connector": 2}})
	m = _side_mission("s04_bill_battery", "Batteries for Bill", "Bill's pocket radio needs a 9 V battery.", "bill", [
		O("battery", "Bring Bill a 9 V battery (bus stop)", "flag", "bill_radio_working", ["npc_bill"]),
	], {"xp": {"communication": 20}})
	m = _side_mission("s05_tomas_tools", "Tools of the Trade", "Tomas lost his tools in a fire. Help him put together a new kit.", "tomas", [
		O("parts", "Collect 3 mechanical parts", "item", "mechanical_parts", [], 3),
		O("wire", "Collect 2 copper wire", "item", "copper_wire", [], 2),
		O("give", "Give them to Tomas by the van", "flag", "tomas_tools_done", ["npc_tomas"]),
	], {"xp": {"engineering": 30}})

func _side_mission(id: String, title: String, desc: String, giver: String, objectives: Array, rewards: Dictionary) -> MissionData:
	var m := MissionData.new()
	m.id = id
	m.title = title
	m.description = desc
	m.objectives = objectives
	m.rewards = rewards
	m.is_side = true
	m.giver = giver
	_save(m, "missions", id)
	return m


# ======================================================================
# Districts (v0.5, Milestone 2)
# ======================================================================

func _district_items() -> void:
	_item("keycard_bunker", "Civil Defence Keycard", C.NOTE, R.EPIC, "ic", Color(0.9, 0.75, 0.2), "A worn access card stamped CIVIL DEFENCE · LEVEL B. Opens the bunker under Kestrel Ridge.", {}, 1)
	_item("antibiotics", "Antibiotics", C.CONSUMABLE, R.RARE, "medkit", Color(0.95, 0.95, 0.95), "A strip of tablets. Restores 30 health and is worth a lot in trade.", {}, 5, {"health": 30})
	_item("li_battery_pack", "Lithium Battery Pack", C.MATERIAL, R.RARE, "battery", Color(0.3, 0.75, 0.95), "18650 cells in a pack. Future battery bank upgrades need these.", {"Capacity": "120 Wh"}, 4)
	_item("military_radio_board", "Military Radio Board", C.ACTIVE, R.EPIC, "ic", Color(0.3, 0.45, 0.25), "A frequency-hopping transceiver board with a hardened front end. It survived whatever burned everything else.", {"Band": "30-512 MHz"}, 1)
	_item("medical_supplies", "Medical Supplies", C.MATERIAL, R.UNCOMMON, "medkit", Color(0.85, 0.4, 0.4), "Bandages, saline and gloves. The hospital and settlements always need them.", {}, 6)

func _district(d: Dictionary) -> void:
	var x := DistrictData.new()
	x.id = d["id"]
	x.display_name = d["name"]
	x.theme = d["theme"]
	x.map_pos = d["map"]
	x.description = d["desc"]
	x.locked_hint = d.get("locked", "")
	x.unlock_if = d.get("unlock", {})
	x.hazard = d.get("hazard", "")
	x.ground = d.get("ground", Color(0.2, 0.2, 0.22))
	x.accent = d.get("accent", Color(1.0, 0.7, 0.3))
	x.facade = d.get("facade", [Color(0.45, 0.42, 0.4), Color(0.38, 0.36, 0.35)])
	x.containers = d.get("containers", [])
	x.notes = d.get("notes", [])
	x.cache = d.get("cache", {})
	x.missions = d.get("missions", [])
	_save(x, "districts", x.id)

func _districts() -> void:
	_district({"id": "residential", "name": "Maple Row", "theme": "residential", "map": Vector2(440, 1700),
		"desc": "Terraced houses south of the workshop. Doors left open, washing still on the lines.",
		"ground": Color(0.2, 0.22, 0.2), "accent": Color(1.0, 0.8, 0.5),
		"facade": [Color(0.62, 0.5, 0.42), Color(0.5, 0.52, 0.56), Color(0.66, 0.6, 0.48)],
		"containers": [
			{"key": "kitchen", "name": "Kitchen cupboards", "pos": Vector3(-12.5, 0, -6), "items": {"canned_food": 3, "water_bottle": 2}},
			{"key": "garage", "name": "Garage shelves", "pos": Vector3(12.5, 0, -10), "items": {"battery_9v": 2, "battery_9v_flat": 3, "copper_wire": 3, "toolkit": 1, "fuse_10a": 1}},
			{"key": "shed", "name": "Garden shed", "pos": Vector3(-11, 0, -18), "items": {"solar_cell": 1, "aluminum_rod": 2, "mechanical_parts": 2}},
			{"key": "car", "name": "Abandoned hatchback", "pos": Vector3(4.5, 0, -3), "items": {"speaker": 1, "fuel_can": 1, "first_aid": 1}},
		],
		"notes": [{"key": "fridge", "pos": Vector3(-6, 0, -20), "title": "Note on a fridge door", "body": "Gone to the university shelter with the kids. The radio said the hospital is full. Please feed the cat if you're reading this. - Flat 4B"}],
		"cache": {"pos": Vector3(15.5, 0, -21.5), "name": "Loose floorboard", "items": {"li_battery_pack": 1, "energy_bar": 2}, "hint": "Somebody hid their emergency kit under the floor."},
	})
	_district({"id": "electronics_market", "name": "Lamington Electronics Market", "theme": "market", "map": Vector2(590, 1420),
		"desc": "Two hundred stalls of phones, radios and spare parts under tin roofs. Looted, but not by engineers.",
		"ground": Color(0.18, 0.18, 0.2), "accent": Color(0.3, 0.9, 1.0),
		"facade": [Color(0.3, 0.32, 0.38), Color(0.42, 0.36, 0.3)],
		"containers": [
			{"key": "stall1", "name": "Component stall", "pos": Vector3(-9, 0, -4), "items": {"resistor_220": 6, "resistor_10k": 4, "capacitor_ceramic": 6, "led_red": 4, "zener_diode": 3, "rectifier_diode": 4, "capacitor_electrolytic": 3}},
			{"key": "stall2", "name": "Radio repair stall", "pos": Vector3(9, 0, -8), "items": {"capacitor_variable": 1, "inductor_coil": 2, "diode_germanium": 2, "coax_cable": 2}},
			{"key": "stall3", "name": "Chip vendor's lockbox", "pos": Vector3(-9, 0, -14), "items": {"opamp": 2, "microcontroller": 1, "voltage_regulator": 2, "mosfet": 2}, "rare": true},
			{"key": "backroom", "name": "Wholesaler's back room", "pos": Vector3(6, 0, -21), "items": {"pcb_blank": 3, "transformer": 1, "relay": 2, "rf_connector": 3}},
		],
		"notes": [{"key": "ledger", "pos": Vector3(0, 0, -11), "title": "Stall-holders' notice board", "body": "MARKET CLOSED UNTIL POWER RESTORED. Traders: the Harbor will pay in fuel for working radios. Ravi M. says he'll take anything with a chip in it."}],
		"cache": {"pos": Vector3(-15.5, 0, -22), "name": "Taped-up box under a counter", "items": {"rf_module": 1, "semiconductor_salvage": 3}, "hint": "Someone hid their best stock before the looters came."},
	})
	_district({"id": "industrial", "name": "Cannery Industrial Estate", "theme": "industrial", "map": Vector2(1570, 1260),
		"desc": "Warehouses, loading bays and a fish cannery by the water. Heavy equipment, fuel and scrap metal.",
		"locked": "Restore power to the workshop first; you need tools that run on it.",
		"unlock": {"flag": "workshop_powered"},
		"ground": Color(0.24, 0.23, 0.22), "accent": Color(1.0, 0.55, 0.2),
		"facade": [Color(0.4, 0.42, 0.44), Color(0.5, 0.38, 0.3), Color(0.32, 0.36, 0.4)],
		"containers": [
			{"key": "bay", "name": "Loading bay crates", "pos": Vector3(-10, 0, -6), "items": {"mechanical_parts": 4, "aluminum_rod": 4, "aluminum_scrap": 3}},
			{"key": "office", "name": "Site office", "pos": Vector3(11, 0, -5), "items": {"fuse_10a": 2, "relay": 2, "copper_wire": 4, "rectifier_diode": 4, "zener_diode": 2}},
			{"key": "fuel", "name": "Forklift fuel store", "pos": Vector3(12, 0, -18), "items": {"fuel_can": 3}},
			{"key": "workshop", "name": "Maintenance workshop", "pos": Vector3(-11, 0, -19), "items": {"transformer": 1, "toolkit": 1, "mosfet": 2, "voltage_regulator": 1}},
		],
		"notes": [{"key": "shift", "pos": Vector3(1, 0, -13), "title": "Shift log, night of the blackout", "body": "03:12 all PLCs faulted at once. Not a power cut: the mains stayed up for another forty seconds. Every controller rebooted into a screen none of us had seen. Then the substation went."}],
		"cache": {"pos": Vector3(16, 0, -23), "name": "Locked tool chest", "items": {"li_battery_pack": 2, "solar_cell": 1}, "hint": "The foreman's private stash."},
	})
	_district({"id": "hospital", "name": "St. Agnes Hospital", "theme": "hospital", "map": Vector2(1365, 930),
		"desc": "The city's emergency shelter. Tents in the car park, a generator that died on day five, and a few staff still working.",
		"locked": "Find out whether the hospital is still a shelter (Bill's radio might know).",
		"unlock": {"flag": "bill_radio_working"},
		"ground": Color(0.22, 0.24, 0.26), "accent": Color(1.0, 0.3, 0.3),
		"facade": [Color(0.72, 0.72, 0.7), Color(0.62, 0.66, 0.68)],
		"containers": [
			{"key": "pharmacy", "name": "Pharmacy cabinet", "pos": Vector3(-10, 0, -9), "items": {"antibiotics": 2, "first_aid": 1, "medical_supplies": 2}, "rare": true},
			{"key": "ambulance", "name": "Ambulance", "pos": Vector3(10.5, 0, -2), "items": {"medical_supplies": 2, "battery_9v": 2, "coax_cable": 1, "rf_connector": 2}},
			{"key": "generator", "name": "Dead backup generator", "pos": Vector3(12, 0, -19), "items": {"copper_wire": 5, "relay": 2, "fuse_10a": 1}},
		],
		"notes": [{"key": "triage", "pos": Vector3(-3, 0, -14), "title": "Triage board", "body": "Day 9. 63 patients, 4 staff. Generator dead since day 5. Insulin and oxygen are the priorities. Dr. L. Okoye on nights. If anyone can get word to the Harbor: we need fuel."}],
		"cache": {"pos": Vector3(-15.5, 0, -22), "name": "Staff locker", "items": {"antibiotics": 1, "energy_bar": 2, "water_bottle": 2}, "hint": "A nurse's locker with a spare key taped behind it."},
		"missions": ["s06_leila"],
	})
	_district({"id": "university", "name": "Kestrel University", "theme": "university", "map": Vector2(920, 500),
		"desc": "Lecture halls on the hill, a library full of students camping out, and a radio telescope on the physics roof.",
		"locked": "Someone from the university might tell you how to get in safely.",
		"unlock": {"any": [{"flag": "met_asha"}, {"flag": "chapter1_complete"}]},
		"ground": Color(0.2, 0.23, 0.2), "accent": Color(0.6, 0.85, 1.0),
		"facade": [Color(0.6, 0.5, 0.4), Color(0.55, 0.48, 0.42)],
		"containers": [
			{"key": "lab", "name": "Teaching lab drawers", "pos": Vector3(-10, 0, -7), "items": {"opamp": 2, "transistor_npn": 3, "pcb_blank": 2, "led_red": 4, "capacitor_electrolytic": 2}},
			{"key": "store", "name": "Physics stores", "pos": Vector3(10, 0, -7), "items": {"inductor_coil": 2, "capacitor_variable": 1, "coax_cable": 2, "rf_connector": 2}},
			{"key": "library", "name": "Library help desk", "pos": Vector3(-8, 0, -19), "items": {"canned_food": 2, "water_bottle": 2, "energy_bar": 1}},
		],
		"notes": [{"key": "telescope", "pos": Vector3(6, 0, -20), "title": "Telescope observation log", "body": "Night of the blackout, 03:11:57. Dish pointed at zenith for a hydrogen-line survey. Carrier appeared at 104.3 MHz with full strength straight overhead, then on every sidelobe at once. Whatever sent it was ABOVE us. Not one source. Many. Moving."}],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Professor's filing cabinet", "items": {"microcontroller": 1, "rf_module": 1}, "hint": "Grant paperwork and a few very expensive parts."},
		"missions": ["s07_telescope"],
	})
	_district({"id": "research_lab", "name": "Meridian Research Annex", "theme": "lab", "map": Vector2(1080, 360),
		"desc": "A fenced government lab behind the university. Its own antenna farm, and doors that were locked from the inside.",
		"locked": "The telescope log mentions the annex behind the university.",
		"unlock": {"flag": "read_dn_university_telescope"},
		"ground": Color(0.24, 0.26, 0.28), "accent": Color(0.4, 1.0, 0.7),
		"facade": [Color(0.8, 0.82, 0.84), Color(0.7, 0.74, 0.78)],
		"containers": [
			{"key": "clean", "name": "Clean room trolley", "pos": Vector3(-10, 0, -8), "items": {"microcontroller": 2, "opamp": 2, "voltage_regulator": 2}, "rare": true},
			{"key": "rf", "name": "RF test bench", "pos": Vector3(10, 0, -8), "items": {"rf_module": 1, "coax_cable": 3, "rf_connector": 4, "military_radio_board": 1}, "rare": true},
			{"key": "security", "name": "Security office", "pos": Vector3(-11, 0, -19), "items": {"battery_9v": 3, "battery_9v_flat": 2, "first_aid": 1}},
		],
		"notes": [{"key": "memo", "pos": Vector3(3, 0, -16), "title": "Internal memo: PROJECT LANTERN", "body": "Constellation handshake scheduled 03:12 local. All regional nodes will accept the signed firmware push. Do not discuss outside Level B. Backup coordination from the civil defence bunker under Kestrel Ridge."}],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Coat in the airlock", "items": {"keycard_bunker": 1, "li_battery_pack": 1}, "hint": "Someone left in a hurry and forgot their coat."},
	})
	_district({"id": "substation", "name": "Eastside Substation", "theme": "substation", "map": Vector2(1235, 1045),
		"desc": "The transformers that fed this side of the city. Scorched bushings, humming that comes and goes, and a lot of copper.",
		"locked": "You need a working tower to monitor the grid before going near live gear.",
		"unlock": {"flag": "tower_online"}, "hazard": "electric",
		"ground": Color(0.2, 0.2, 0.18), "accent": Color(0.5, 0.75, 1.0),
		"facade": [Color(0.42, 0.42, 0.4), Color(0.36, 0.38, 0.36)],
		"containers": [
			{"key": "control", "name": "Control room", "pos": Vector3(-10, 0, -5), "items": {"relay": 3, "fuse_10a": 2, "voltage_regulator": 1}},
			{"key": "spares", "name": "Spares container", "pos": Vector3(11, 0, -6), "items": {"copper_wire": 8, "transformer": 1, "mechanical_parts": 3}},
			{"key": "yard", "name": "Cable drum yard", "pos": Vector3(-12, 0, -20), "items": {"copper_wire": 6, "aluminum_rod": 3}},
		],
		"notes": [{"key": "fault", "pos": Vector3(2, 0, -9), "title": "Protection relay printout", "body": "03:12:02 REMOTE TRIP via SCADA. Authorised by key 7312. 03:12:40 TRANSFORMER T2 FLASHOVER. Engineer's note: nobody here sent that trip. It came in over the comms link."}],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Engineer's van", "items": {"li_battery_pack": 1, "toolkit": 1, "solar_cell": 1}, "hint": "The on-call engineer's van, still locked."},
	})
	_district({"id": "comm_tower", "name": "Kestrel Ridge Relay", "theme": "tower", "map": Vector2(1030, 800),
		"desc": "A 60 m broadcast mast on the ridge between you and the harbour. If it ever worked again, half the city would hear you.",
		"locked": "Reach the Harbor first; Mara says the ridge relay is the key to the rest of the city.",
		"unlock": {"flag": "chapter1_complete"}, "hazard": "wind",
		"ground": Color(0.22, 0.26, 0.2), "accent": Color(1.0, 0.25, 0.2),
		"facade": [Color(0.5, 0.5, 0.48)],
		"containers": [
			{"key": "shed", "name": "Equipment shed", "pos": Vector3(-9, 0, -6), "items": {"coax_cable": 3, "rf_connector": 4, "relay": 1}},
			{"key": "rack", "name": "Transmitter rack", "pos": Vector3(8, 0, -12), "items": {"rf_module": 1, "mosfet": 2, "transformer": 1}, "rare": true},
			{"key": "genset", "name": "Generator housing", "pos": Vector3(-10, 0, -18), "items": {"fuel_can": 2, "mechanical_parts": 2}},
		],
		"notes": [{"key": "logbook", "pos": Vector3(3, 0, -5), "title": "Relay site logbook", "body": "Day 2: power out, mast fine. Day 4: lightning took the feeder. Day 6: heard the 104.3 carrier on the mast's own monitor even with the antennas disconnected. Leaving for the Harbor."}],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Climber's bag", "items": {"aluminum_rod": 4, "first_aid": 1, "military_radio_board": 1}, "hint": "Hanging from the first platform of the mast."},
	})
	_district({"id": "underground", "name": "Civil Defence Bunker", "theme": "bunker", "map": Vector2(760, 1000),
		"desc": "A Cold War shelter dug into Kestrel Ridge. Concrete, blast doors and a communications room that was never meant to go dark.",
		"locked": "The blast door needs a civil defence keycard.",
		"unlock": {"any": [{"item": ["keycard_bunker", 1]}, {"flag": "visited_underground"}]}, "hazard": "dark",
		"ground": Color(0.16, 0.16, 0.17), "accent": Color(1.0, 0.85, 0.3),
		"facade": [Color(0.34, 0.34, 0.33)],
		"containers": [
			{"key": "stores", "name": "Ration stores", "pos": Vector3(-10, 0, -6), "items": {"canned_food": 4, "water_bottle": 4, "first_aid": 1}},
			{"key": "comms", "name": "Communications room", "pos": Vector3(10, 0, -10), "items": {"military_radio_board": 1, "rf_module": 1, "coax_cable": 2}, "rare": true},
			{"key": "power", "name": "Battery room", "pos": Vector3(-10, 0, -19), "items": {"li_battery_pack": 2, "li_ion_cell": 6, "copper_wire": 4}},
		],
		"notes": [{"key": "orders", "pos": Vector3(2, 0, -21), "title": "Standing orders, Level B", "body": "IN THE EVENT OF LANTERN ACTIVATION: maintain silence on all bands. Do not answer 104.3 under any circumstances. The constellation listens for replies. Await authenticated voice contact only."}],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Officer's desk safe", "items": {"antibiotics": 2, "solar_cell": 2}, "hint": "The combination is written under the desk. Of course it is."},
	})
	_district({"id": "settlement", "name": "Railyard Camp", "theme": "settlement", "map": Vector2(1310, 1640),
		"desc": "Rail workers and their families living in carriages around a diesel generator. Organised, armed with spanners, and cautious of strangers.",
		"locked": "Reach the Harbor first; Mara knows how to make contact with the rail workers.",
		"unlock": {"flag": "chapter1_complete"},
		"ground": Color(0.25, 0.22, 0.18), "accent": Color(1.0, 0.65, 0.3),
		"facade": [Color(0.55, 0.3, 0.2), Color(0.3, 0.38, 0.45), Color(0.45, 0.45, 0.3)],
		"containers": [
			{"key": "depot", "name": "Depot workbench", "pos": Vector3(-11, 0, -8), "items": {"mechanical_parts": 3, "toolkit": 1, "copper_wire": 3}},
			{"key": "wagon", "name": "Goods wagon", "pos": Vector3(11, 0, -10), "items": {"canned_food": 2, "fuel_can": 1, "aluminum_scrap": 4}},
		],
		"notes": [{"key": "rota", "pos": Vector3(0, 0, -6), "title": "Camp rota", "body": "Generator: 2 hours morning, 2 hours evening. Water run Tuesdays. Radio watch: NOBODY, since Arjun left. If anyone can fix the old railway radio, Elena will owe them."}],
		"cache": {"pos": Vector3(-16, 0, -22), "name": "Signal box drawer", "items": {"relay": 2, "switch_toggle": 3, "copper_wire": 4, "speaker": 1}, "hint": "The old signal box still has its spare relays."},
	})
	_district({"id": "harbor", "name": "Harbor Docks", "theme": "harbor", "map": Vector2(1700, 380),
		"desc": "Container cranes, a fishing fleet tied up for good and the long pier out to Harbor Settlement. Mara's people fish here at dawn.",
		"locked": "The road to the docks is long and blind. Build a regional network (four settlements and the ridge relay) so Mara can guide you in.",
		"unlock": {"flag": "net_regional"}, "hazard": "wind",
		"ground": Color(0.2, 0.22, 0.24), "accent": Color(0.4, 0.85, 1.0),
		"facade": [Color(0.36, 0.42, 0.46), Color(0.5, 0.36, 0.28), Color(0.42, 0.44, 0.4)],
		"containers": [
			{"key": "harbormaster", "name": "Harbormaster's office", "pos": Vector3(-12, 0, -7), "items": {"military_radio_board": 1, "coax_cable": 2, "rf_connector": 2}, "rare": true},
			{"key": "chandlery", "name": "Ship chandlery", "pos": Vector3(12, 0, -9), "items": {"aluminum_rod": 3, "copper_wire": 4, "fuse_10a": 2, "li_ion_cell": 4}},
			{"key": "trawler", "name": "Trawler wheelhouse", "pos": Vector3(-11, 0, -20), "items": {"speaker": 1, "rf_module": 1, "canned_food": 3}},
		],
		"notes": [
			{"key": "logbook", "pos": Vector3(3, 0, -15), "title": "Coastguard watch log", "body": "Day 3: the carrier on 104.3 is strongest out at sea, not in the city. Bearing from the pier head is due east, toward the old weather platform. Mara says not to answer it. I've stopped writing down the numbers. - Watch officer"},
		],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Net locker under the pier", "items": {"li_battery_pack": 1, "solar_cell": 2, "antibiotics": 1}, "hint": "Fishermen keep their best kit where the tide can't take it."},
	})

func _district_people() -> void:
	_npc({
		"id": "leila", "name": "Dr. Leila Okoye", "role": "Night doctor at St. Agnes", "home": "hospital",
		"color": Color(1.0, 0.55, 0.55), "category": "medic",
		"personality": "Loud, warm and exhausted. Laughs at the worst moments, works through all of them.",
		"background": "Bill's daughter. A junior doctor who has run the hospital's night shift since the blackout, with four staff and no power.",
		"skills": {"Medicine": 5, "Triage": 5, "Logistics": 3},
		"spot": Vector3(-2.5, 0, -6.5), "facing": 0.4,
		"talks": [
			{"if": {"not_flag": "dlg_leila_intro"}, "dialogue": "leila_intro"},
			{"if": {"recruited": "leila"}, "dialogue": "leila_crew"},
			{"dialogue": "leila_talk"},
		],
		"barks": [
			{"if": {"not_recruited": "leila"}, "text": "Sixty-three patients and one torch. Mind the cables."},
			{"if": {"flag": "told_bill_leila"}, "text": "Dad's really all right? Bless that stubborn man."},
		],
		"recruitable": true,
		"recruit_if": {"trust": ["leila", 30], "flag": "told_bill_leila"},
		"perk": "field_medic",
		"work_spot": Vector3(4.2, 0, 3.2),
		"likes": ["medical_supplies", "antibiotics", "first_aid", "energy_bar"],
		"look": {"jacket": Color(0.85, 0.88, 0.9), "pants": Color(0.25, 0.4, 0.55), "skin": Color(0.38, 0.25, 0.18),
			"scarf": Color(0.3, 0.6, 0.65), "hat": "none", "height": 0.93, "extra": "coat"},
	})
	_npc({
		"id": "noor", "name": "Noor Haddad", "role": "Urban explorer and climber", "home": "university",
		"color": Color(0.75, 0.95, 0.45), "category": "explorer",
		"personality": "Quick, curious and fearless about heights. Bored by anything with a fence around it.",
		"background": "Geography postgraduate who mapped the city's rooftops for fun. She knows every shortcut, every service tunnel and every unlocked fire door.",
		"skills": {"Climbing": 5, "Navigation": 5, "Scavenging": 4},
		"spot": Vector3(2.2, 0, -4.5), "facing": 2.8,
		"talks": [
			{"if": {"not_flag": "dlg_noor_intro"}, "dialogue": "noor_intro"},
			{"if": {"recruited": "noor"}, "dialogue": "noor_crew"},
			{"dialogue": "noor_talk"},
		],
		"barks": [
			{"text": "There's a way onto the physics roof if you don't mind ladders."},
			{"if": {"recruited": "noor"}, "text": "I marked a few hiding places on your map."},
		],
		"recruitable": true,
		"recruit_if": {"trust": ["noor", 25], "mission_done": "s07_telescope"},
		"perk": "scout",
		"work_spot": Vector3(-3.4, 0, 2.6),
		"likes": ["energy_bar", "aluminum_rod", "first_aid"],
		"look": {"jacket": Color(0.55, 0.65, 0.2), "pants": Color(0.25, 0.25, 0.28), "skin": Color(0.68, 0.5, 0.38),
			"scarf": Color(0.15, 0.15, 0.15), "hat": "beanie", "hat_color": Color(0.2, 0.2, 0.22), "height": 0.98, "extra": "satchel"},
	})
	_npc({
		"id": "elena", "name": "Elena Cruz", "role": "Leader of the Railyard Camp", "home": "settlement",
		"color": Color(1.0, 0.7, 0.4), "category": "leader",
		"personality": "Firm, fair and hard to impress. Keeps promises and expects the same.",
		"background": "Signalling supervisor for the railway for twenty years. When the lights went out she gathered the crews and their families into the yard and kept them fed.",
		"skills": {"Leadership": 5, "Signalling": 4, "Logistics": 4},
		"spot": Vector3(-1.8, 0, -9.0), "facing": 0.2,
		"talks": [
			{"if": {"not_flag": "dlg_elena_intro"}, "dialogue": "elena_intro"},
			{"if": {"flag": "dlg_arjun_intro", "not_flag": "s13_told_elena", "mission_active": "s13_arjun"}, "dialogue": "s13_tell"},
			{"if": {"flag": "c3_started", "mission_not_started": "s13_arjun"}, "dialogue": "s13_start"},
			{"if": {"recruited": "elena"}, "dialogue": "elena_crew"},
			{"dialogue": "elena_talk"},
		],
		"barks": [
			{"if": {"not_recruited": "elena"}, "text": "You're the radio engineer. Prove it."},
			{"if": {"flag": "railyard_radio_fixed"}, "text": "First time in weeks this camp has heard the outside world."},
		],
		"recruitable": true,
		"recruit_if": {"trust": ["elena", 35], "flag": "railyard_radio_fixed"},
		"perk": "organizer",
		"work_spot": Vector3(1.8, 0, 4.6),
		"likes": ["fuel_can", "canned_food", "medical_supplies"],
		"stock": {"fuel_can": 2, "canned_food": 3, "water_bottle": 3, "mechanical_parts": 3, "relay": 2, "switch_toggle": 2, "li_ion_cell": 4, "battery_9v_flat": 2},
		"look": {"jacket": Color(0.85, 0.45, 0.15), "pants": Color(0.2, 0.22, 0.25), "skin": Color(0.62, 0.45, 0.32),
			"scarf": Color(0.2, 0.25, 0.35), "hat": "cap", "hat_color": Color(0.15, 0.2, 0.35), "height": 1.0, "extra": "vest"},
	})

	_dlg("leila_intro", [
		L("leila", "Careful, the floor's wet. Are you hurt? No? Then you're the first visitor this week who isn't."),
		L("player", "Are you Leila? Leila Okoye?"),
		L("leila", "...Who's asking?"),
		L("leila", "", {"choices": [
			{"text": "Your father, Bill. He's alive, waiting at the bus stop on my street.", "if": {"flag": "promised_bill"}, "trust": 20, "flag": "met_leila", "reply": "Dad's alive? That stubborn, wonderful man. Of course he's waiting for the bus."},
			{"text": "Bill Okoye's daughter? He talks about you every day.", "if": {"not_flag": "promised_bill"}, "trust": 15, "flag": "met_leila", "reply": "Dad! Is he all right? He never could sit anywhere but that bus stop."},
		]}),
		L("leila", "Tell him I'm fine. Tell him I'm busy and he should eat properly."),
		L("leila", "And if you're the engineer with the radio: we need fuel for the generator, and medicines from anywhere you can find them.", {"journal": {"id": "people_leila", "title": "Dr. Leila Okoye", "body": "Bill's daughter, running the night shift at St. Agnes Hospital. They need fuel and medicine. Bill should hear she's alive.", "kind": "note"}}),
	])
	_dlg("leila_talk", [
		L("leila", "Hello again. Make it quick, I've got rounds."),
		L("leila", "", {"label": "hub", "choices": [
			{"text": "Here are some medical supplies.", "if": {"item": ["medical_supplies", 1]}, "actions": ["take:medical_supplies:1", "trust:leila:6"], "reply": "Bandages. Gloves. You have no idea how much this helps.", "goto": "hub"},
			{"text": "Come and work from my workshop. I've got power and a radio.", "if": {"trust": ["leila", 30], "flag": "told_bill_leila"}, "show_locked": true, "goto": "join"},
			{"text": "How bad is it here?", "goto": "how", "reply": "Bad, but holding."},
			{"text": "Take care, Leila.", "end": true, "reply": "You too. Wash your hands."},
		]}),
		{"label": "how"},
		L("leila", "The generator died on day five. We're cooling insulin in the basement and moving people by torchlight. Fuel, medicine, and a radio to call for help. That's the list.", {"goto": "hub"}),
		{"label": "join"},
		L("leila", "The staff can manage nights without me if I'm getting them supplies over the radio. And Dad would like it. All right."),
		L("leila", "I'll set up a treatment corner by your cot. Rest there and I'll patch you up properly.", {"actions": ["recruit:leila"], "end": true}),
	])
	_dlg("leila_crew", [
		L("leila", "Sit down, let me look at that cut. Then tell me what you need."),
		L("leila", "", {"label": "hub", "choices": [
			{"text": "Any news from the hospital?", "goto": "news", "reply": "Some."},
			{"text": "Thanks, doctor.", "end": true, "reply": "Rest properly tonight. That's an order."},
		]}),
		{"label": "news"},
		L("leila", "The day staff call in every evening now. Two patients went home. It feels like a city again, a little.", {"goto": "hub"}),
	])
	_dlg("bill_leila", [
		L("player", "Bill. I found Leila. She's at St. Agnes, running the night shift."),
		L("bill", "She's... she's alive?", {"actions": ["flag:told_bill_leila", "trust:bill:20", "trust:leila:10"]}),
		L("player", "She says she's fine, she's busy, and you should eat properly."),
		L("bill", "Ha! That's my girl. That's exactly her."),
		L("bill", "I don't have much. Take this. It was for a bus that isn't coming.", {"actions": ["give:energy_bar:2", "give:water_bottle:2"]}),
	])
	_dlg("noor_intro", [
		L("noor", "Hey! Up here. No, here. On the railing."),
		L("player", "Are you safe up there?"),
		L("noor", "Safer than down there. I'm Noor. I map rooftops. Well, I did, when maps were a thing people needed."),
		L("noor", "", {"choices": [
			{"text": "I could use someone who knows the city.", "trust": 8, "reply": "Everyone could. Lucky for you, I'm bored."},
			{"text": "What's on the physics roof?", "trust": 5, "reply": "A radio telescope. And a logbook nobody has read since the blackout."},
		]}),
		L("noor", "The telescope's observation log is still up there. Read it and tell me what it says. I can climb, but I can't read radio astronomy.", {"actions": ["start_mission:s07_telescope"]}),
	])
	_dlg("noor_talk", [
		L("noor", "Found anything interesting?"),
		L("noor", "", {"label": "hub", "choices": [
			{"text": "The log says the carrier came from above. Many sources, moving.", "if": {"flag": "read_dn_university_telescope", "not_flag": "noor_told_log"}, "flag": "noor_told_log", "trust": 15, "goto": "log"},
			{"text": "Explore with me. You'd find things I walk straight past.", "if": {"trust": ["noor", 25], "mission_done": "s07_telescope"}, "show_locked": true, "goto": "join"},
			{"text": "Any shortcuts I should know?", "goto": "tips", "reply": "Always."},
			{"text": "See you, Noor.", "end": true, "reply": "Look up sometimes!"},
		]}),
		{"label": "log"},
		L("noor", "Moving sources overhead. Satellites, then. A lot of them. That's... huge. And kind of terrifying."),
		L("noor", "There's a government annex behind the campus with its own antenna farm. Fences, cameras, the lot. I've always wanted a reason to get in.", {"goto": "hub"}),
		{"label": "tips"},
		L("noor", "Every district has one hiding place the looters missed. Look for things people hide in a hurry: floorboards, lockers, desk drawers.", {"goto": "hub"}),
		{"label": "join"},
		L("noor", "Thought you'd never ask. I'll mark the hiding places I spot on your map.", {"actions": ["recruit:noor"], "end": true}),
	])
	_dlg("noor_crew", [
		L("noor", "Where are we going next?"),
		L("noor", "", {"label": "hub", "choices": [
			{"text": "Just checking in.", "end": true, "reply": "I'll keep the map up to date."},
		]}),
	])
	_dlg("elena_intro", [
		L("elena", "That's far enough. Who are you and what do you want with my camp?"),
		L("player", "I run the radio station in the workshop district. I've been talking to the Harbor."),
		L("elena", "You're the one Mara mentioned. Hm. You don't look like much."),
		L("elena", "", {"choices": [
			{"text": "I'm here to help, not to take anything.", "trust": 8, "reply": "Everyone says that. We'll see."},
			{"text": "Mara says you need a radio. I build radios.", "trust": 10, "reply": "Then you might be useful."},
		]}),
		L("elena", "Our signal box has an old railway radio. Dead since the blackout. Fix it so we can talk to the Harbor, and we'll talk about trust.", {"journal": {"id": "people_elena", "title": "Elena Cruz, Railyard Camp", "body": "Leader of the rail workers' camp. Their old railway radio in the signal box is dead. Fixing it would win her trust.", "kind": "note"}}),
	])
	_dlg("elena_talk", [
		L("elena", "Engineer."),
		L("elena", "", {"label": "hub", "choices": [
			{"text": "Let me fix the railway radio. (2 relays, 1 speaker, 2 copper wire)", "if": {"not_flag": "railyard_radio_fixed", "items": {"relay": 2, "speaker": 1, "copper_wire": 2}}, "show_locked": true, "goto": "radio"},
			{"text": "Can we trade?", "actions": ["open:trade:elena"], "end": true, "reply": "Fuel and food for parts. Fair weights."},
			{"text": "Join me. Help me organise the survivors across the city.", "if": {"trust": ["elena", 35], "flag": "railyard_radio_fixed"}, "show_locked": true, "goto": "join"},
			{"text": "Goodbye, Elena.", "end": true, "reply": "Mind the rails."},
		]}),
		{"label": "radio"},
		L("elena", "Go on, then. I'll watch.", {"actions": ["take:relay:2", "take:speaker:1", "take:copper_wire:2", "flag:railyard_radio_fixed", "trust:elena:25", "xp:communication:40"], "sfx": "radio_static"}),
		L("radio", "...Harbor-1 to anyone, Harbor-1 to anyone..."),
		L("elena", "Well. You are what Mara said you were. Thank you.", {"goto": "hub"}),
		{"label": "join"},
		L("elena", "This camp can run itself for a while. If you can link the settlements, I'll make sure people actually work together. Count me in."),
		L("elena", "I'll pack a radio and come to the workshop. Don't make me regret it.", {"actions": ["recruit:elena"], "end": true}),
	])
	_dlg("elena_crew", [
		L("elena", "Report."),
		L("elena", "", {"label": "hub", "choices": [
			{"text": "Can we trade?", "actions": ["open:trade:elena"], "end": true, "reply": "Same terms as always."},
			{"text": "All quiet.", "end": true, "reply": "Quiet is good."},
		]}),
	])

func _district_missions() -> void:
	_side_mission("s06_leila", "Bill's Daughter", "Bill's daughter Leila is a nurse at St. Agnes Hospital. Find her, then tell Bill.", "bill", [
		O("find", "Find Leila at St. Agnes Hospital (travel map)", "flag", "met_leila", ["npc_leila"]),
		O("tell", "Tell Bill at the bus stop", "flag", "told_bill_leila", ["npc_bill"]),
	], {"xp": {"exploration": 40}, "items": {"first_aid": 1}})
	_side_mission("s07_telescope", "The Dish on the Roof", "Noor wants to know what the university telescope recorded on the night of the blackout.", "noor", [
		O("log", "Read the telescope observation log (Kestrel University)", "flag", "read_dn_university_telescope", ["dn_university_telescope"]),
		O("tell", "Tell Noor what it says", "flag", "noor_told_log", ["npc_noor"]),
	], {"xp": {"exploration": 40, "communication": 20}})

# ---------------------------------------------------------------- 0.6 labs

func _lab_items() -> void:
	_item("zener_diode", "Zener Diode 5.1 V", C.PASSIVE, R.COMMON, "diode", Color(0.95, 0.75, 0.35), "Conducts backwards at a fixed voltage. The heart of a simple regulator.", {"Vz": "5.1 V", "Power": "0.5 W"})
	_item("rectifier_diode", "Rectifier Diode 1N4007", C.PASSIVE, R.COMMON, "diode", Color(0.35, 0.35, 0.4), "Rugged silicon diode for power circuits: blocks reverse current, clamps coil spikes.", {"If": "1 A", "Vr": "1000 V"})
	_item("capacitor_electrolytic", "Electrolytic Capacitor", C.PASSIVE, R.COMMON, "capacitor", Color(0.25, 0.4, 0.8), "Big capacitance in a small can. Smooths supplies and sets slow timings. Polarized.", {"Range": "100 µF to 4700 µF"})
	_item("li_ion_cell", "Li-ion Cell 18650", C.OTHER_COMPONENT, R.UNCOMMON, "battery", Color(0.3, 0.75, 0.55), "One cell from a laptop battery. Four make a pack.", {"Voltage": "3.7 V", "Capacity": "2.5 Ah"})
	_item("battery_9v_flat", "Flat 9 V Battery", C.OTHER_COMPONENT, R.COMMON, "battery", Color(0.45, 0.5, 0.45), "Rechargeable, but empty. A charging station can bring it back.", {"Voltage": "under 6 V"})
	var mod := Color(0.4, 0.85, 0.7)
	_item("psu_module", "5 V Supply Module", C.OTHER_COMPONENT, R.RARE, "device", mod, "Zener-regulated 5 V supply on a small board. Wanted by every radio operator.", {"Output": "5 V"})
	_item("audio_amp_board", "Repaired Audio Amplifier", C.OTHER_COMPONENT, R.RARE, "device", mod, "One-transistor amplifier, biased and working again.")
	_item("bench_psu", "Bench Power Supply", C.OTHER_COMPONENT, R.EPIC, "device", mod, "Mains transformer, bridge rectifier, smoothing and a 9 V regulator.", {"Output": "9 V / 100 mA"})
	_item("timer_module", "Delay Timer Module", C.OTHER_COMPONENT, R.RARE, "device", mod, "RC delay that switches a lamp or relay about a second after power-up.")
	_item("charger_module", "Battery Charger Module", C.OTHER_COMPONENT, R.RARE, "device", mod, "Solar-to-battery charger with a blocking diode.", {"Current": "0.3–0.6 A"})
	_item("solar_controller_module", "Solar Charge Controller", C.OTHER_COMPONENT, R.RARE, "device", mod, "Disconnects the load before the battery is ruined.", {"Cut-off": "about 11.5 V"})
	_item("rf_amp_module", "RF Amplifier Stage", C.OTHER_COMPONENT, R.RARE, "device", mod, "Biased class-A RF stage with an emitter resistor for stability.")
	_item("receiver_board", "Repaired Receiver Board", C.OTHER_COMPONENT, R.RARE, "device", mod, "Regulated receiver front end and audio buffer, back in working order.")
	_item("tx_module", "Emergency Transmitter Stage", C.OTHER_COMPONENT, R.EPIC, "device", mod, "Keyed MOSFET power stage for emergency beacons.", {"Drain": "0.2–0.3 A"})
	_item("repeater_board", "Repeater Control Board", C.OTHER_COMPONENT, R.EPIC, "device", mod, "Carrier-detect relay driver with a flyback diode. Turns a receiver and transmitter into a repeater.")

## Layout helpers for the schematic view.
func P(x: float, y: float) -> Vector2:
	return Vector2(x, y)

func _proj(d: Dictionary) -> void:
	var p := LabProjectData.new()
	p.id = d["id"]
	p.title = d["title"]
	p.lab = d["lab"]
	p.kind = d.get("kind", "design")
	p.level = d.get("level", 1)
	p.brief = d["brief"]
	p.lesson = d.get("lesson", "")
	p.netlist = d["net"]
	p.layout = d["layout"]
	p.choices = d.get("choices", [])
	p.tests = d["tests"]
	p.faults = d.get("faults", [])
	p.needs = d.get("needs", [])
	p.unlock_if = d.get("unlock", {})
	p.parts = d.get("parts", {})
	p.reward_item = d.get("reward", "")
	p.xp = d.get("xp", 40)
	p.skill = d.get("skill", "engineering")
	_save(p, "lab_projects", p.id)

func _ohms(vals: Array) -> Array:
	var out: Array = []
	for v in vals:
		var f := float(v)
		if f >= 1000.0:
			out.append(("%.1f kΩ" % (f / 1000.0)).replace(".0 k", " k"))
		else:
			var txt := "%d Ω" % int(f)
			if f < 10.0:
				txt = ("%.2f" % f).rstrip("0").rstrip(".") + " Ω"
			out.append(txt)
	return out

func _lab_projects() -> void:
	# ---- Electronics lab
	_proj({"id": "reg_supply", "title": "Regulated 5 V supply", "lab": "electronics", "level": 1,
		"brief": "Ravi's radios want a steady 5 V from a 12 V battery that sags as it drains. A zener diode holds the voltage; you choose the series resistor R1. Too small and parts cook, too large and the voltage collapses under load.",
		"lesson": "R1 has to carry the load current plus enough zener current to keep it in breakdown, even with a tired battery. The zener soaks up whatever the load doesn't use, so with the radio switched off it takes the full current: that sets the upper limit on R1's current.",
		"net": [
			{"id": "V1", "type": "V", "n": ["bat", "0"], "value": 12.0, "r": 0.05, "label": "12 V battery"},
			{"id": "R1", "type": "R", "n": ["bat", "out"], "value": 47.0, "label": "R1", "rating": 0.5, "item": "resistor_220"},
			{"id": "Z1", "type": "Z", "n": ["0", "out"], "vz": 5.1, "label": "Z1 5.1 V", "rating": 0.5, "item": "zener_diode"},
			{"id": "RL", "type": "R", "n": ["out", "0"], "value": 220.0, "label": "Radio 220 Ω"},
		],
		"choices": [{"id": "R1", "label": "Series resistor R1", "field": "value", "options": [47.0, 68.0, 100.0, 150.0, 220.0, 470.0], "labels": _ohms([47, 68, 100, 150, 220, 470]), "start": 0}],
		"tests": [
			{"label": "Radio on, battery full", "checks": [{"what": "v", "node": "out", "min": 4.9, "max": 5.3, "label": "Output"}]},
			{"label": "Battery low (10.5 V)", "set": {"V1": {"value": 10.5}}, "checks": [{"what": "v", "node": "out", "min": 4.8, "max": 5.3, "label": "Output"}]},
			{"label": "Radio switched off", "set": {"RL": {"value": 1e6}}, "checks": [{"what": "v", "node": "out", "max": 5.4, "label": "Output"}]},
		],
		"layout": {"parts": {"V1": [P(1, 2), P(1, 5)], "R1": [P(2.5, 1), P(5, 1)], "Z1": [P(7, 5), P(7, 2)], "RL": [P(9, 2), P(9, 5)]},
			"wires": [[P(1, 2), P(1, 1), P(2.5, 1)], [P(5, 1), P(9, 1), P(9, 2)], [P(7, 1), P(7, 2)], [P(1, 5), P(1, 6), P(9, 6), P(9, 5)], [P(7, 5), P(7, 6)]],
			"nodes": {"bat": P(1.6, 1), "out": P(8, 1)}, "grounds": [P(5, 6)]},
		"parts": {"zener_diode": 1, "resistor_220": 1}, "reward": "psu_module", "xp": 40})
	_proj({"id": "amp_repair", "title": "Repair a damaged amplifier", "lab": "electronics", "kind": "repair", "level": 1,
		"brief": "A public-address amplifier from the railyard has gone silent. One part in its transistor stage has failed. Measure the voltages, work out which part it is, and replace it.",
		"lesson": "A healthy stage sits with the collector near half the supply and the emitter just under a volt. A dead bias resistor turns the transistor fully off or fully on; a shorted emitter resistor removes the feedback that keeps the current in check.",
		"net": [
			{"id": "V1", "type": "V", "n": ["vcc", "0"], "value": 9.0, "label": "9 V supply"},
			{"id": "R1", "type": "R", "n": ["vcc", "b"], "value": 47000.0, "label": "R1 47 kΩ", "item": "resistor_10k"},
			{"id": "R2", "type": "R", "n": ["b", "0"], "value": 10000.0, "label": "R2 10 kΩ", "item": "resistor_10k"},
			{"id": "RC", "type": "R", "n": ["vcc", "c"], "value": 2200.0, "label": "RC 2.2 kΩ", "item": "resistor_10k"},
			{"id": "RE", "type": "R", "n": ["e", "0"], "value": 470.0, "label": "RE 470 Ω", "item": "resistor_220"},
			{"id": "Q1", "type": "Q", "n": ["c", "b", "e"], "beta": 150.0, "label": "Q1", "item": "transistor_npn"},
		],
		"faults": [{"id": "R1", "kind": "open", "pin": 0}, {"id": "R2", "kind": "open", "pin": 0}, {"id": "RC", "kind": "open", "pin": 1},
			{"id": "RE", "kind": "short"}, {"id": "Q1", "kind": "open", "pin": 1}],
		"tests": [{"label": "Bias check", "checks": [{"what": "v", "node": "c", "min": 3.5, "max": 6.5, "label": "Collector"}, {"what": "v", "node": "e", "min": 0.5, "max": 1.2, "label": "Emitter"}]}],
		"layout": {"parts": {"V1": [P(1, 1.5), P(1, 6.5)], "R1": [P(3, 1), P(3, 4)], "R2": [P(3, 4), P(3, 7)], "Q1": P(5.4, 4), "RC": [P(6, 1), P(6, 3)], "RE": [P(6, 5), P(6, 7)]},
			"wires": [[P(1, 1.5), P(1, 1), P(6, 1)], [P(3, 4), P(4.4, 4)], [P(1, 6.5), P(1, 7), P(6, 7)]],
			"nodes": {"vcc": P(2, 1), "b": P(3.7, 4), "c": P(6, 3), "e": P(6, 5)}, "grounds": [P(4.5, 7)]},
		"parts": {"circuit_board_scrap": 1}, "reward": "audio_amp_board", "xp": 45})
	_proj({"id": "rc_timer", "title": "Delay timer", "lab": "electronics", "level": 2, "needs": ["oscilloscope"],
		"brief": "Asha wants the stairwell lamp to come on about a second after the door switch closes, so it doesn't flicker on every bump. A capacitor charges through R1 until the MOSFET switches on. Pick R1 so the lamp lights between 0.8 and 1.5 seconds.",
		"lesson": "The capacitor charges along an exponential curve with time constant R × C. The MOSFET starts to conduct once its gate passes its threshold, here about a third of the supply, so the delay is roughly 0.4 × R × C. The oscilloscope shows the curve.",
		"net": [
			{"id": "V1", "type": "V", "n": ["vcc", "0"], "value": 9.0, "label": "9 V"},
			{"id": "R1", "type": "R", "n": ["vcc", "g"], "value": 4700.0, "label": "R1", "item": "resistor_10k"},
			{"id": "C1", "type": "C", "n": ["g", "0"], "value": 100e-6, "label": "C1 100 µF", "item": "capacitor_electrolytic"},
			{"id": "RG", "type": "R", "n": ["g", "0"], "value": 1e6, "label": "1 MΩ bleed"},
			{"id": "M1", "type": "M", "n": ["d", "g", "0"], "vt": 2.0, "k": 0.5, "label": "M1", "item": "mosfet", "rating": 1.0},
			{"id": "RL", "type": "R", "n": ["vcc", "d"], "value": 100.0, "label": "Lamp"},
		],
		"choices": [{"id": "R1", "label": "Charging resistor R1", "field": "value", "options": [4700.0, 10000.0, 22000.0, 33000.0, 47000.0, 100000.0], "labels": _ohms([4700, 10000, 22000, 33000, 47000, 100000]), "start": 0}],
		"tests": [{"label": "Door switch closes", "tran": [3.0, 0.005], "checks": [{"what": "tcross", "node": "d", "below": true, "threshold": 1.0, "min": 0.8, "max": 1.5, "label": "Lamp on after"}, {"what": "v", "node": "d", "max": 1.0, "label": "Lamp side at 3 s"}]}],
		"layout": {"parts": {"V1": [P(1, 2), P(1, 6)], "R1": [P(3, 1), P(3, 3.5)], "C1": [P(3, 3.5), P(3, 6.5)], "RG": [P(4.5, 3.5), P(4.5, 6.5)], "M1": P(7, 3.5), "RL": [P(7.6, 1), P(7.6, 2.5)]},
			"wires": [[P(1, 2), P(1, 1), P(7.6, 1)], [P(3, 3.5), P(6, 3.5)], [P(7.6, 4.5), P(7.6, 6.5)], [P(1, 6), P(1, 6.5), P(7.6, 6.5)]],
			"nodes": {"vcc": P(2, 1), "g": P(5.3, 3.5), "d": P(7.6, 2.5)}, "grounds": [P(6, 6.5)]},
		"parts": {"capacitor_electrolytic": 1, "mosfet": 1, "resistor_10k": 2}, "reward": "timer_module", "xp": 60})
	_proj({"id": "mains_supply", "title": "Bench supply from a transformer", "lab": "electronics", "level": 3, "needs": ["oscilloscope"],
		"brief": "When the grid comes back you'll want a proper bench supply: transformer, bridge rectifier, smoothing capacitor C1 and a 9 V regulator. Choose C1 so the regulator never drops out between peaks, without a switch-on surge that would blow the diodes.",
		"lesson": "Between peaks the capacitor alone feeds the load, so the ripple is about I / (2 f C). The regulator needs its input to stay about 2 V above its output. A huge capacitor smooths best but draws a large surge through the diodes when it first charges.",
		"net": [
			{"id": "VAC", "type": "V", "n": ["ac", "0"], "value": 0.0, "sine": {"amp": 325.0, "freq": 50.0}, "label": "230 V AC"},
			{"id": "T1", "type": "T", "n": ["ac", "0", "s1x", "s2"], "ratio": 0.05, "label": "T1 230:11.5 V", "item": "transformer"},
			{"id": "RW", "type": "R", "n": ["s1x", "s1"], "value": 1.0, "label": "Winding", "hide": true},
			{"id": "D1", "type": "D", "n": ["s1", "p"], "is": 1e-12, "n_emit": 1.5, "label": "D1", "item": "rectifier_diode"},
			{"id": "D2", "type": "D", "n": ["s2", "p"], "is": 1e-12, "n_emit": 1.5, "label": "D2", "item": "rectifier_diode"},
			{"id": "D3", "type": "D", "n": ["0", "s1"], "is": 1e-12, "n_emit": 1.5, "label": "D3", "item": "rectifier_diode"},
			{"id": "D4", "type": "D", "n": ["0", "s2"], "is": 1e-12, "n_emit": 1.5, "label": "D4", "item": "rectifier_diode"},
			{"id": "C1", "type": "C", "n": ["p", "0"], "value": 100e-6, "label": "C1", "item": "capacitor_electrolytic"},
			{"id": "U1", "type": "REG", "n": ["p", "0", "out"], "vout": 9.0, "drop": 2.0, "label": "U1 9 V", "item": "voltage_regulator", "rating": 1.5},
			{"id": "RL", "type": "R", "n": ["out", "0"], "value": 90.0, "label": "Load 100 mA"},
		],
		"choices": [{"id": "C1", "label": "Smoothing capacitor C1", "field": "value", "options": [100e-6, 470e-6, 1000e-6, 2200e-6, 4700e-6], "labels": ["100 µF", "470 µF", "1000 µF", "2200 µF", "4700 µF"], "start": 0}],
		"tests": [{"label": "Switch on, full load", "tran": [0.12, 0.0002], "checks": [
			{"what": "vmin", "node": "out", "after": 0.06, "min": 8.8, "label": "Lowest output"},
			{"what": "ripple", "node": "out", "after": 0.06, "max": 0.2, "label": "Output ripple"},
			{"what": "ipeak", "id": "D1", "max": 6.0, "label": "Diode surge"}]}],
		"layout": {"parts": {"VAC": [P(1, 2), P(1, 5)], "T1": P(3, 3.5), "D1": [P(4.8, 3.5), P(6, 2.2)], "D2": [P(7.2, 3.5), P(6, 2.2)], "D3": [P(6, 4.8), P(4.8, 3.5)], "D4": [P(6, 4.8), P(7.2, 3.5)],
				"C1": [P(8.5, 1.5), P(8.5, 4.5)], "U1": P(10.5, 1), "RL": [P(12.5, 1.5), P(12.5, 4.5)]},
			"wires": [[P(1, 2), P(2, 2), P(2, 2.5)], [P(1, 5), P(2, 5), P(2, 4.5)], [P(4, 2.5), P(4.3, 2.5), P(4.3, 3.5), P(4.8, 3.5)],
				[P(4, 4.5), P(4.3, 4.5), P(4.3, 5.6), P(7.6, 5.6), P(7.6, 3.5), P(7.2, 3.5)], [P(6, 2.2), P(6, 1), P(9.3, 1)], [P(8.5, 1), P(8.5, 1.5)],
				[P(10.5, 2), P(10.5, 6.2)], [P(11.7, 1), P(12.5, 1), P(12.5, 1.5)], [P(12.5, 4.5), P(12.5, 6.2)], [P(8.5, 4.5), P(8.5, 6.2)], [P(6, 4.8), P(6, 6.2), P(12.5, 6.2)]],
			"nodes": {"ac": P(1.5, 2), "s1": P(4.8, 3.5), "s2": P(7.2, 3.5), "p": P(7.4, 1), "out": P(12, 1)}, "grounds": [P(9.5, 6.2), P(1.5, 5)]},
		"parts": {"transformer": 1, "rectifier_diode": 4, "capacitor_electrolytic": 1, "voltage_regulator": 1}, "reward": "bench_psu", "xp": 90})
	# ---- Battery lab
	_proj({"id": "charger", "title": "Solar battery charger", "lab": "battery", "level": 1, "needs": ["charging_station"],
		"brief": "Elena's camp has an 18 V solar panel and a 12 V battery pack. Charge it at 0.3 to 0.6 A: fast enough to fill it in a day, gentle enough not to cook it. Pick the current-limiting resistor R1, and keep the battery from draining back into the panel at night.",
		"lesson": "The charge current is the difference between panel and battery voltage, minus the diode drop, divided by all the resistance in the loop, including the panel's own. The diode stops the battery feeding the panel in the dark. Power resistors still have limits: P = I² × R.",
		"net": [
			{"id": "VS", "type": "V", "n": ["sol", "0"], "value": 18.0, "r": 1.0, "label": "Solar 18 V"},
			{"id": "R1", "type": "R", "n": ["sol", "a"], "value": 4.7, "label": "R1", "rating": 2.0, "item": "resistor_220"},
			{"id": "D1", "type": "D", "n": ["a", "bat"], "is": 1e-12, "n_emit": 1.5, "label": "D1", "rating": 1.0, "item": "rectifier_diode"},
			{"id": "VB", "type": "V", "n": ["bat", "0"], "value": 12.4, "r": 0.15, "label": "12 V pack"},
		],
		"choices": [{"id": "R1", "label": "Current limit R1 (2 W)", "field": "value", "options": [4.7, 8.2, 10.0, 15.0, 22.0, 33.0], "labels": _ohms([4.7, 8.2, 10, 15, 22, 33]), "start": 0}],
		"tests": [
			{"label": "Sunny, pack half full", "checks": [{"what": "i", "id": "VB", "invert": true, "min": 0.3, "max": 0.6, "label": "Charge current"}]},
			{"label": "Night, panel dark", "set": {"VS": {"value": 0.0}}, "checks": [{"what": "i", "id": "VB", "invert": true, "min": -0.001, "label": "Charge current"}]},
		],
		"layout": {"parts": {"VS": [P(1, 2), P(1, 5)], "R1": [P(2, 1), P(4.5, 1)], "D1": [P(5.5, 1), P(8, 1)], "VB": [P(9, 2), P(9, 5)]},
			"wires": [[P(1, 2), P(1, 1), P(2, 1)], [P(4.5, 1), P(5.5, 1)], [P(8, 1), P(9, 1), P(9, 2)], [P(1, 5), P(1, 6), P(9, 6), P(9, 5)]],
			"nodes": {"sol": P(1.5, 1), "a": P(5, 1), "bat": P(8.6, 1)}, "grounds": [P(5, 6)]},
		"parts": {"rectifier_diode": 1, "resistor_220": 1}, "reward": "charger_module", "xp": 45})
	_proj({"id": "solar_controller", "title": "Low-voltage cut-off", "lab": "battery", "level": 2, "needs": ["charging_station"],
		"brief": "Lead-acid batteries are ruined if they are run flat. This controller keeps the lights on while the battery is healthy and cuts them off when it drops too low. The zener Z1 sets the trip point: pick its voltage.",
		"lesson": "The MOSFET's gate only sees the battery voltage minus the zener voltage. A healthy 12.6 V battery pushes the gate past the threshold; at 11 V the zener eats nearly all of it and the gate stays low. The zener turns a small change in battery voltage into a clean on/off decision, here at about 11.5 V.",
		"net": [
			{"id": "VB", "type": "V", "n": ["bat", "0"], "value": 12.6, "r": 0.05, "label": "12 V battery"},
			{"id": "Z1", "type": "Z", "n": ["ga", "bat"], "vz": 6.8, "label": "Z1", "item": "zener_diode"},
			{"id": "R1", "type": "R", "n": ["ga", "g"], "value": 10000.0, "label": "R1 10 kΩ"},
			{"id": "R2", "type": "R", "n": ["g", "0"], "value": 100000.0, "label": "R2 100 kΩ"},
			{"id": "M1", "type": "M", "n": ["d", "g", "0"], "vt": 2.5, "k": 20.0, "label": "M1", "rating": 1.0, "item": "mosfet"},
			{"id": "RL", "type": "R", "n": ["bat", "d"], "value": 6.0, "label": "Lights 2 A"},
		],
		"choices": [{"id": "Z1", "label": "Zener voltage Z1", "field": "vz", "options": [6.8, 8.2, 9.1, 10.0], "labels": ["6.8 V", "8.2 V", "9.1 V", "10 V"], "start": 0}],
		"tests": [
			{"label": "Healthy battery (12.6 V)", "checks": [{"what": "v", "node": "d", "max": 0.5, "label": "Lights side (low = on)"}]},
			{"label": "Battery at 12.2 V", "set": {"VB": {"value": 12.2}}, "checks": [{"what": "v", "node": "d", "max": 0.8, "label": "Lights side (low = on)"}]},
			{"label": "Flat battery (10.8 V)", "set": {"VB": {"value": 10.8}}, "checks": [{"what": "v", "node": "d", "min": 10.0, "label": "Lights side (high = off)"}]},
		],
		"layout": {"parts": {"VB": [P(1, 2), P(1, 6)], "RL": [P(8, 1.2), P(8, 3)], "M1": P(7.4, 4), "Z1": [P(3.5, 4), P(3.5, 1)], "R1": [P(3.5, 4), P(5.6, 4)], "R2": [P(5.9, 4), P(5.9, 6)]},
			"wires": [[P(1, 2), P(1, 1), P(8, 1), P(8, 1.2)], [P(5.6, 4), P(6.4, 4)], [P(8, 5), P(8, 6)], [P(1, 6), P(8, 6)]],
			"nodes": {"bat": P(2, 1), "ga": P(3.5, 4), "g": P(6.2, 4), "d": P(8, 3)}, "grounds": [P(4.5, 6)]},
		"parts": {"zener_diode": 1, "mosfet": 1, "resistor_10k": 2}, "reward": "solar_controller_module", "xp": 60})
	# ---- RF lab
	_proj({"id": "rf_amp_bias", "title": "RF amplifier stage", "lab": "rf", "level": 2, "needs": ["rf_generator"], "skill": "communication",
		"brief": "Sam needs a small-signal RF stage running at 8 to 12 mA of collector current, and it has to stay there with whatever transistor turns up in the salvage box. Choose the emitter resistor RE.",
		"lesson": "With a voltage divider on the base and a resistor in the emitter, the emitter sits about 0.7 V below the base and the current is set by RE, not by the transistor's gain. That's emitter degeneration: the stage behaves the same with a weak transistor or a strong one.",
		"net": [
			{"id": "V1", "type": "V", "n": ["vcc", "0"], "value": 12.0, "label": "12 V"},
			{"id": "R1", "type": "R", "n": ["vcc", "b"], "value": 22000.0, "label": "R1 22 kΩ"},
			{"id": "R2", "type": "R", "n": ["b", "0"], "value": 4700.0, "label": "R2 4.7 kΩ"},
			{"id": "L1", "type": "L", "n": ["vcc", "c"], "value": 1e-5, "r": 2.0, "label": "RF choke", "item": "inductor_coil"},
			{"id": "Q1", "type": "Q", "n": ["c", "b", "e"], "beta": 100.0, "label": "Q1", "rating": 0.25, "item": "transistor_npn"},
			{"id": "RE", "type": "R", "n": ["e", "0"], "value": 47.0, "label": "RE", "item": "resistor_220"},
		],
		"choices": [{"id": "RE", "label": "Emitter resistor RE", "field": "value", "options": [47.0, 100.0, 150.0, 220.0, 470.0], "labels": _ohms([47, 100, 150, 220, 470]), "start": 0}],
		"tests": [
			{"label": "Typical transistor (gain 100)", "checks": [{"what": "i", "id": "Q1", "min": 0.008, "max": 0.012, "label": "Collector current"}]},
			{"label": "Weak transistor (gain 50)", "set": {"Q1": {"beta": 50.0}}, "checks": [{"what": "i", "id": "Q1", "min": 0.007, "max": 0.013, "label": "Collector current"}]},
		],
		"layout": {"parts": {"V1": [P(1, 1.5), P(1, 6.5)], "R1": [P(3, 1), P(3, 4)], "R2": [P(3, 4), P(3, 7)], "Q1": P(5.4, 4), "L1": [P(6, 1), P(6, 3)], "RE": [P(6, 5), P(6, 7)]},
			"wires": [[P(1, 1.5), P(1, 1), P(6, 1)], [P(3, 4), P(4.4, 4)], [P(1, 6.5), P(1, 7), P(6, 7)]],
			"nodes": {"vcc": P(2, 1), "b": P(3.7, 4), "c": P(6, 3), "e": P(6, 5)}, "grounds": [P(4.5, 7)]},
		"parts": {"transistor_npn": 1, "inductor_coil": 1, "resistor_10k": 2}, "reward": "rf_amp_module", "xp": 60})
	_proj({"id": "receiver_repair", "title": "Repair a radio receiver", "lab": "rf", "kind": "repair", "level": 2, "skill": "communication",
		"brief": "Noor brought back a receiver from the university: no sound, and maybe no power light either. It has a 5 V regulator, a bias divider, an op-amp buffer and a power LED. Find the failed part and replace it.",
		"lesson": "Work from the supply outwards: first the regulator's output, then the bias point, then the buffer's output. A follower's output should equal its input; if it doesn't, the op-amp is the suspect.",
		"net": [
			{"id": "V1", "type": "V", "n": ["bat", "0"], "value": 9.0, "r": 0.3, "label": "9 V battery"},
			{"id": "U1", "type": "REG", "n": ["bat", "0", "rail"], "vout": 5.0, "drop": 2.0, "label": "U1 5 V", "item": "voltage_regulator"},
			{"id": "RB1", "type": "R", "n": ["rail", "bias"], "value": 10000.0, "label": "RB1 10 kΩ", "item": "resistor_10k"},
			{"id": "RB2", "type": "R", "n": ["bias", "0"], "value": 10000.0, "label": "RB2 10 kΩ", "item": "resistor_10k"},
			{"id": "OA1", "type": "OA", "n": ["bias", "out", "out"], "vmax": 4.5, "vmin": 0.2, "label": "OA1", "item": "opamp"},
			{"id": "RL", "type": "R", "n": ["out", "0"], "value": 8000.0, "label": "Audio stage"},
			{"id": "RLED", "type": "R", "n": ["rail", "led"], "value": 470.0, "label": "470 Ω", "item": "resistor_220"},
			{"id": "LED1", "type": "D", "n": ["led", "0"], "is": 1e-19, "n_emit": 2.0, "label": "Power LED", "item": "led_red"},
		],
		"faults": [{"id": "U1", "kind": "dead"}, {"id": "RB1", "kind": "open", "pin": 0}, {"id": "OA1", "kind": "dead"}, {"id": "RLED", "kind": "open", "pin": 1}, {"id": "RB2", "kind": "open", "pin": 1}],
		"tests": [{"label": "Power on", "checks": [{"what": "v", "node": "rail", "min": 4.8, "max": 5.2, "label": "5 V rail"},
			{"what": "v", "node": "out", "min": 2.3, "max": 2.7, "label": "Audio output bias"}, {"what": "i", "id": "LED1", "min": 0.002, "label": "Power LED current"}]}],
		"layout": {"parts": {"V1": [P(1, 2), P(1, 6)], "U1": P(3, 1), "RB1": [P(5, 1), P(5, 3.5)], "RB2": [P(5, 3.5), P(5, 6)], "OA1": P(7, 4),
				"RL": [P(9.2, 4), P(9.2, 6)], "RLED": [P(10.4, 1), P(10.4, 3)], "LED1": [P(10.4, 3), P(10.4, 6)]},
			"wires": [[P(1, 2), P(1, 1), P(1.8, 1)], [P(3, 2), P(3, 6)], [P(4.2, 1), P(10.4, 1)], [P(5, 3.5), P(5.8, 3.5)],
				[P(8.2, 4), P(8.6, 4), P(8.6, 5.3), P(5.5, 5.3), P(5.5, 4.5), P(5.8, 4.5)], [P(8.6, 4), P(9.2, 4)], [P(1, 6), P(10.4, 6)]],
			"nodes": {"bat": P(1.4, 1), "rail": P(6.5, 1), "bias": P(5.3, 3.5), "out": P(8.9, 4), "led": P(10.4, 3)}, "grounds": [P(7, 6)]},
		"parts": {"circuit_board_scrap": 1}, "reward": "receiver_board", "xp": 55})
	_proj({"id": "emergency_tx", "title": "Emergency transmitter stage", "lab": "rf", "level": 3, "needs": ["rf_generator", "rf_amp_bench"], "skill": "communication",
		"brief": "Leila wants an emergency beacon at the hospital. The MOSFET power stage must draw 0.2 to 0.3 A when keyed, without cooking itself, and nothing at all when the key is up. Pick the source resistor RS.",
		"lesson": "A source resistor gives negative feedback: more drain current raises the source voltage, which lowers the gate-source voltage and holds the current back. The gate divider sets the target; RS sets how hard the stage pushes against it.",
		"net": [
			{"id": "V1", "type": "V", "n": ["vcc", "0"], "value": 12.0, "label": "12 V"},
			{"id": "SW1", "type": "SW", "n": ["vcc", "k"], "on": true, "label": "Key", "item": "switch_toggle"},
			{"id": "RG1", "type": "R", "n": ["k", "g"], "value": 15000.0, "label": "RG1 15 kΩ"},
			{"id": "RG2", "type": "R", "n": ["g", "0"], "value": 5600.0, "label": "RG2 5.6 kΩ"},
			{"id": "L1", "type": "L", "n": ["vcc", "d"], "value": 1e-4, "r": 0.5, "label": "Output choke", "item": "inductor_coil"},
			{"id": "M1", "type": "M", "n": ["d", "g", "s"], "vt": 2.0, "k": 1.0, "label": "M1", "rating": 3.0, "item": "mosfet"},
			{"id": "RS", "type": "R", "n": ["s", "0"], "value": 0.47, "label": "RS", "rating": 1.0, "item": "resistor_220"},
		],
		"choices": [{"id": "RS", "label": "Source resistor RS", "field": "value", "options": [0.47, 1.0, 2.2, 4.7, 10.0], "labels": _ohms([0.47, 1, 2.2, 4.7, 10]), "start": 0}],
		"tests": [
			{"label": "Key down", "checks": [{"what": "i", "id": "M1", "min": 0.2, "max": 0.3, "label": "Drain current"}]},
			{"label": "Key up", "set": {"SW1": {"on": false}}, "checks": [{"what": "i", "id": "M1", "max": 0.001, "label": "Drain current"}]},
		],
		"layout": {"parts": {"V1": [P(1, 2), P(1, 6.5)], "SW1": [P(2, 1), P(3.5, 1)], "RG1": [P(4, 1), P(4, 4)], "RG2": [P(4, 4), P(4, 6.5)], "M1": P(6.4, 4),
				"L1": [P(7, 0.4), P(7, 3)], "RS": [P(7, 5), P(7, 6.5)]},
			"wires": [[P(1, 2), P(1, 0.4), P(7, 0.4)], [P(1.5, 0.4), P(1.5, 1), P(2, 1)], [P(3.5, 1), P(4, 1)], [P(4, 4), P(5.4, 4)], [P(1, 6.5), P(7, 6.5)]],
			"nodes": {"vcc": P(1, 1), "k": P(3.8, 1), "g": P(4.8, 4), "d": P(7, 3), "s": P(7, 5)}, "grounds": [P(5.5, 6.5)]},
		"parts": {"mosfet": 1, "inductor_coil": 1, "resistor_10k": 2, "switch_toggle": 1}, "reward": "tx_module", "xp": 90})
	_proj({"id": "repeater_relay", "title": "Repeater keying relay", "lab": "rf", "level": 3, "needs": ["oscilloscope"], "skill": "communication",
		"brief": "A repeater keys its transmitter when the receiver hears a carrier. The 3.3 V carrier-detect line drives a transistor, the transistor drives a 12 V relay. Choose the base resistor, and decide whether the relay coil needs a diode across it.",
		"lesson": "The transistor has to be driven hard enough to saturate, so the base current times the gain must comfortably exceed the coil current. When the transistor lets go, the coil's stored energy tries to keep the current flowing and the voltage leaps up: a flyback diode gives that current somewhere safe to go.",
		"net": [
			{"id": "V1", "type": "V", "n": ["vcc", "0"], "value": 12.0, "label": "12 V"},
			{"id": "K1", "type": "RLY", "n": ["vcc", "c", "vcc", "tx"], "r": 200.0, "l": 0.2, "pull_in": 0.04, "label": "K1 relay", "item": "relay"},
			{"id": "Q1", "type": "Q", "n": ["c", "b", "0"], "beta": 100.0, "label": "Q1", "rating": 0.3, "item": "transistor_npn"},
			{"id": "RB", "type": "R", "n": ["in", "b"], "value": 1000.0, "label": "RB", "item": "resistor_10k"},
			{"id": "VIN", "type": "V", "n": ["in", "0"], "value": 3.3, "pwl": [[0.0, 3.3], [0.02, 3.3], [0.0201, 0.0]], "label": "Carrier detect"},
			{"id": "RTX", "type": "R", "n": ["tx", "0"], "value": 60.0, "label": "Transmitter"},
			{"id": "D1", "type": "D", "n": ["c", "vcc"], "is": 1e-12, "n_emit": 1.5, "label": "D1 flyback", "item": "rectifier_diode"},
		],
		"choices": [
			{"id": "RB", "label": "Base resistor RB", "field": "value", "options": [1000.0, 4700.0, 22000.0, 100000.0], "labels": _ohms([1000, 4700, 22000, 100000]), "start": 3},
			{"id": "D1", "label": "Diode across the coil", "field": "_present", "options": [false, true], "labels": ["None", "1N4007 flyback diode"], "start": 0},
		],
		"tests": [
			{"label": "Carrier heard", "checks": [{"what": "relay", "id": "K1", "closed": true, "label": "Relay"}, {"what": "v", "node": "c", "max": 0.5, "label": "Transistor fully on"}]},
			{"label": "Carrier gone", "set": {"VIN": {"value": 0.0, "pwl": [[0.0, 0.0]]}}, "checks": [{"what": "relay", "id": "K1", "closed": false, "label": "Relay"}]},
			{"label": "Carrier drops out", "tran": [0.04, 0.0001], "from_op": true, "checks": [{"what": "vpeak", "node": "c", "max": 30.0, "label": "Collector spike"}]},
		],
		"layout": {"parts": {"V1": [P(9, 1.5), P(9, 6.5)], "K1": P(6, 2.5), "Q1": P(3.4, 5), "RB": [P(0.5, 5), P(2.4, 5)], "VIN": [P(0.5, 5), P(0.5, 6.8)], "RTX": [P(7.5, 3.5), P(7.5, 6.8)], "D1": [P(4.2, 3.8), P(4.2, 0.6)]},
			"wires": [[P(9, 1.5), P(9, 0.6), P(4.2, 0.6)], [P(5, 1.5), P(5, 0.6)], [P(7, 1.5), P(7, 0.6)], [P(5, 3.5), P(5, 3.8), P(4.2, 3.8)], [P(4, 4), P(4.2, 4), P(4.2, 3.8)],
				[P(7, 3.5), P(7.5, 3.5)], [P(4, 6), P(4, 6.8)], [P(0.5, 6.8), P(9, 6.8), P(9, 6.5)]],
			"nodes": {"vcc": P(8, 0.6), "in": P(0.9, 5), "b": P(2.2, 5), "c": P(4.6, 3.8), "tx": P(7.5, 3.5)}, "grounds": [P(6, 6.8)]},
		"parts": {"relay": 1, "transistor_npn": 1, "rectifier_diode": 1, "resistor_10k": 1}, "reward": "repeater_board", "xp": 90})

# ---------------------------------------------------------------- 0.6 contracts

func _contract(id: String, title: String, client: String, kind: String, desc: String, levels: Array, offer_if := {}, mfg := false) -> void:
	var c := ContractData.new()
	c.id = id
	c.title = title
	c.client = client
	c.kind = kind
	c.description = desc
	c.levels = levels
	c.offer_if = offer_if
	c.manufacturing = mfg
	_save(c, "contracts", id)

func _contracts() -> void:
	_contract("repair_radio", "Fix a broken receiver", "noor", "repair",
		"Noor found a receiver in the university basement. Somebody at the camp could use it, if it worked.",
		[{"objectives": [{"type": "lab", "project": "receiver_repair"}],
			"rewards": {"items": {"capacitor_ceramic": 2, "resistor_10k": 2}, "xp": {"communication": 20}, "trust": 5},
			"challenge": {"type": "clean_fix", "label": "Replace only the faulty part", "bonus": {"items": {"rf_connector": 1}}}},
		{"objectives": [{"type": "lab", "project": "receiver_repair"}, {"type": "deliver", "item": "receiver_board", "n": 1}],
			"rewards": {"items": {"rf_module": 1, "coax_cable": 1}, "xp": {"communication": 35}, "trust": 8},
			"challenge": {"type": "probes", "max": 4, "label": "Find the fault with 4 readings or fewer", "bonus": {"items": {"opamp": 1}}}}])
	_contract("battery_charger", "A charger for the camp", "elena", "power",
		"The Railyard camp's batteries die by midnight. Elena wants a proper solar charger, and the know-how to build more.",
		[{"objectives": [{"type": "lab", "project": "charger"}],
			"rewards": {"items": {"canned_food": 2, "water_bottle": 2}, "xp": {"engineering": 25}, "trust": 6},
			"challenge": {"type": "no_burn", "label": "Don't overheat anything", "bonus": {"items": {"li_ion_cell": 2}}}},
		{"objectives": [{"type": "lab", "project": "charger"}, {"type": "deliver", "item": "charger_module", "n": 1}],
			"rewards": {"items": {"li_ion_cell": 4, "fuse_10a": 1}, "xp": {"engineering": 40}, "trust": 10, "credit": 10},
			"challenge": {"type": "deadline", "days": 2, "label": "Deliver within 2 days", "bonus": {"items": {"solar_cell": 1}}}}],
		{"flag": "workshop_powered"})
	_contract("electrical_fault", "Silent amplifier", "tomas", "repair",
		"The depot's PA amplifier died during the last storm. Tomas needs it to call the night shifts.",
		[{"objectives": [{"type": "lab", "project": "amp_repair"}],
			"rewards": {"items": {"mechanical_parts": 2, "transistor_npn": 1}, "xp": {"engineering": 20}, "trust": 5},
			"challenge": {"type": "first_try", "label": "First replacement is the right one", "bonus": {"items": {"relay": 1}}}},
		{"objectives": [{"type": "lab", "project": "amp_repair"}, {"type": "deliver", "item": "audio_amp_board", "n": 1}],
			"rewards": {"items": {"mechanical_parts": 3, "speaker": 1}, "xp": {"engineering": 35}, "trust": 8},
			"challenge": {"type": "probes", "max": 3, "label": "Find the fault with 3 readings or fewer", "bonus": {"items": {"mosfet": 1}}}}])
	_contract("regulated_supply", "Clean 5 V for the radios", "ravi", "power",
		"Ravi's customers keep frying radios on dirty battery power. He'll pay in parts for a regulator design that works.",
		[{"objectives": [{"type": "lab", "project": "reg_supply"}],
			"rewards": {"items": {"zener_diode": 2, "resistor_220": 3}, "xp": {"engineering": 20}, "credit": 8},
			"challenge": {"type": "no_burn", "label": "Don't overheat anything", "bonus": {"items": {"voltage_regulator": 1}}}},
		{"objectives": [{"type": "deliver", "item": "psu_module", "n": 2}],
			"rewards": {"items": {"microcontroller": 1}, "xp": {"engineering": 30}, "credit": 20},
			"challenge": {"type": "deadline", "days": 3, "label": "Deliver within 3 days", "bonus": {"items": {"rf_connector": 2}}}}])
	_contract("assemble_antenna", "Antenna for the hospital", "leila", "radio",
		"St. Agnes can hear the city but can't be heard. Dr. Okoye asks for a directional antenna.",
		[{"objectives": [{"type": "build", "blueprint": "yagi_antenna", "n": 1}, {"type": "deliver", "item": "yagi_antenna", "n": 1}],
			"rewards": {"items": {"first_aid": 2, "antibiotics": 1}, "xp": {"communication": 30}, "trust": 8},
			"challenge": {"type": "deadline", "days": 2, "label": "Deliver within 2 days", "bonus": {"items": {"medical_supplies": 2}}}}],
		{"recruited": "leila"})
	_contract("transmitter_range", "Reach further", "sam", "radio",
		"Sam wants proof the tower can push further: tune it up and get the RF bench running.",
		[{"objectives": [{"type": "equip", "equipment": "network_analyzer"}],
			"rewards": {"items": {"coax_cable": 2}, "xp": {"communication": 25}, "trust": 5}},
		{"objectives": [{"type": "lab", "project": "rf_amp_bias"}, {"type": "equip", "equipment": "rf_amp_bench"}],
			"rewards": {"items": {"rf_module": 1}, "xp": {"communication": 40}, "trust": 8},
			"challenge": {"type": "first_try", "label": "Bias it right first time", "bonus": {"items": {"capacitor_variable": 1}}}},
		{"objectives": [{"type": "lab", "project": "emergency_tx"}, {"type": "deliver", "item": "tx_module", "n": 1}],
			"rewards": {"items": {"military_radio_board": 1}, "xp": {"communication": 60}, "trust": 12},
			"challenge": {"type": "no_burn", "label": "Don't overheat anything", "bonus": {"items": {"rf_connector": 2}}}}],
		{"researched": "radio_receivers"})
	_contract("restore_solar", "Low-voltage cut-off", "asha", "power",
		"Asha's lab batteries were run flat and ruined. She wants a controller that will never let that happen again.",
		[{"objectives": [{"type": "lab", "project": "solar_controller"}],
			"rewards": {"items": {"solar_cell": 1, "mosfet": 1}, "xp": {"engineering": 30}, "trust": 6},
			"challenge": {"type": "first_try", "label": "Pick the right zener first time", "bonus": {"items": {"zener_diode": 2}}}},
		{"objectives": [{"type": "lab", "project": "solar_controller"}, {"type": "deliver", "item": "solar_controller_module", "n": 1}],
			"rewards": {"items": {"solar_cell": 2, "li_ion_cell": 2}, "xp": {"engineering": 45}, "trust": 10},
			"challenge": {"type": "deadline", "days": 2, "label": "Deliver within 2 days", "bonus": {"items": {"microcontroller": 1}}}}])
	_contract("settlement_power", "Power for the Railyard", "elena", "power",
		"Elena's people need a bench supply to run their radio and lights from the restored grid.",
		[{"objectives": [{"type": "research", "tech": "power_electronics"}, {"type": "lab", "project": "mains_supply"}],
			"rewards": {"items": {"transformer": 1, "capacitor_electrolytic": 2}, "xp": {"engineering": 50}, "trust": 10}},
		{"objectives": [{"type": "lab", "project": "mains_supply"}, {"type": "deliver", "item": "bench_psu", "n": 1}],
			"rewards": {"items": {"li_battery_pack": 1, "fuel_can": 1}, "xp": {"engineering": 70}, "trust": 14, "credit": 15},
			"challenge": {"type": "no_burn", "label": "Don't blow the diodes", "bonus": {"items": {"microcontroller": 1}}}}],
		{"flag": "workshop_powered"})
	_contract("diagnose_interference", "Phantom keying", "mara", "radio",
		"Harbor's repeater keeps its transmitter on long after the caller stops, and the relay driver keeps dying. Mara asks you to design a proper one.",
		[{"objectives": [{"type": "lab", "project": "repeater_relay"}],
			"rewards": {"items": {"relay": 2, "rectifier_diode": 2}, "xp": {"communication": 45}, "trust": 8},
			"challenge": {"type": "first_try", "label": "Get it right first time", "bonus": {"items": {"rf_module": 1}}}},
		{"objectives": [{"type": "lab", "project": "repeater_relay"}, {"type": "deliver", "item": "repeater_board", "n": 1}],
			"rewards": {"items": {"rf_module": 1, "military_radio_board": 1}, "xp": {"communication": 70}, "trust": 12},
			"challenge": {"type": "deadline", "days": 3, "label": "Deliver within 3 days", "bonus": {"items": {"yagi_antenna": 1}}}}],
		{"flag": "heard_harbor"})
	_contract("emergency_comms", "Emergency beacon", "leila", "radio",
		"If the hospital loses power at night, nobody would know. Dr. Okoye wants a keyed emergency transmitter stage.",
		[{"objectives": [{"type": "lab", "project": "emergency_tx"}, {"type": "deliver", "item": "tx_module", "n": 1}],
			"rewards": {"items": {"antibiotics": 2, "first_aid": 2}, "xp": {"communication": 60}, "trust": 12},
			"challenge": {"type": "deadline", "days": 3, "label": "Deliver within 3 days", "bonus": {"items": {"medical_supplies": 2}}}}],
		{"recruited": "leila"})
	_contract("salvage_run", "Parts run", "ravi", "salvage",
		"Ravi's shelves are bare. Bring back salvage from out in the city and he'll trade generously.",
		[{"objectives": [{"type": "visit", "district": "industrial"}, {"type": "deliver", "item": "semiconductor_salvage", "n": 2}],
			"rewards": {"items": {"resistor_10k": 2}, "xp": {"exploration": 25}, "credit": 15},
			"challenge": {"type": "deadline", "days": 1, "label": "Back within a day", "bonus": {"credit": 10}}},
		{"objectives": [{"type": "visit", "district": "electronics_market"}, {"type": "deliver", "item": "circuit_board_scrap", "n": 3}, {"type": "deliver", "item": "copper_wire", "n": 3}],
			"rewards": {"items": {"opamp": 1, "mosfet": 1}, "xp": {"exploration": 35}, "credit": 25},
			"challenge": {"type": "deadline", "days": 1, "label": "Back within a day", "bonus": {"items": {"rf_module": 1}}}}])
	_contract("mfg_batch_radios", "Batch: supply modules", "ravi", "manufacturing",
		"Ravi has buyers lined up: settlements want ready-made 5 V supply modules by the box.",
		[{"objectives": [{"type": "deliver", "item": "psu_module", "n": 3}],
			"rewards": {"items": {"microcontroller": 1, "rf_connector": 2}, "xp": {"engineering": 50}, "credit": 40},
			"challenge": {"type": "deadline", "days": 2, "label": "Deliver within 2 days", "bonus": {"credit": 20}}},
		{"objectives": [{"type": "deliver", "item": "psu_module", "n": 3}, {"type": "deliver", "item": "charger_module", "n": 2}],
			"rewards": {"items": {"military_radio_board": 1, "li_battery_pack": 1}, "xp": {"engineering": 80}, "credit": 60},
			"challenge": {"type": "deadline", "days": 3, "label": "Deliver within 3 days", "bonus": {"items": {"rf_module": 1}}}}],
		{}, true)
	_contract("mfg_batch_timers", "Batch: stairwell timers", "asha", "manufacturing",
		"The university's survivors want delay timers for every stairwell. Asha has the list.",
		[{"objectives": [{"type": "deliver", "item": "timer_module", "n": 3}],
			"rewards": {"items": {"solar_cell": 2, "capacitor_electrolytic": 3}, "xp": {"engineering": 50}, "trust": 8},
			"challenge": {"type": "deadline", "days": 2, "label": "Deliver within 2 days", "bonus": {"items": {"microcontroller": 1}}}}],
		{}, true)
	# ---- communication network contracts (v0.8, Milestone 5)
	_contract("net_hospital", "Restore hospital communications", "leila", "network",
		"St. Agnes has a generator but no way to call for help. Dr. Okoye wants a network node on the roof and a link that holds.",
		[{"objectives": [{"type": "net_node", "node": "hospital"}],
			"rewards": {"items": {"medical_supplies": 2, "first_aid": 1}, "xp": {"communication": 60}, "trust": 10},
			"challenge": {"type": "deadline", "days": 3, "label": "Have it working within 3 days", "bonus": {"items": {"li_battery_pack": 1}}}}],
		{"flag": "net_hub_installed"})
	_contract("net_railyard", "Connect the Railyard camp", "elena", "network",
		"Eight people at the Railyard and not one working radio. Elena wants the camp on your network so they can call for help.",
		[{"objectives": [{"type": "net_node", "node": "railyard"}],
			"rewards": {"items": {"canned_food": 3, "water_bottle": 3}, "xp": {"communication": 50}, "trust": 10},
			"challenge": {"type": "deadline", "days": 3, "label": "Connect them within 3 days", "bonus": {"items": {"solar_cell": 1}}}}],
		{"flag": "net_hub_installed"})
	_contract("net_emergency", "Restore emergency services", "leila", "network",
		"If the shelter under the city and the hospital can both reach the workshop, injured people can be moved before the storms.",
		[{"objectives": [{"type": "net_pair", "a": "bunker", "b": "hospital"}],
			"rewards": {"items": {"medical_supplies": 3, "rf_module": 1}, "xp": {"communication": 80}, "trust": 12},
			"challenge": {"type": "deadline", "days": 4, "label": "Link both within 4 days", "bonus": {"items": {"repeater_board": 1}}}}],
		{"flag": "net_connected_hospital"})
	_contract("net_regional", "A regional radio network", "sam", "network",
		"Sam thinks four settlements talking at once would be a real network, not a few lucky links. Prove it.",
		[{"objectives": [{"type": "net_count", "n": 4}],
			"rewards": {"items": {"rf_module": 1, "coax_cable": 2, "li_battery_pack": 1}, "xp": {"communication": 100}, "trust": 12},
			"challenge": {"type": "deadline", "days": 5, "label": "Within 5 days", "bonus": {"items": {"yagi_antenna": 1}}}}],
		{"flag": "net_hub_installed"})
	_contract("net_research", "Connect two research sites", "noor", "network",
		"Noor wants the university's physics lab and the Meridian research site on the same network, so the old telescope data can be compared.",
		[{"objectives": [{"type": "net_pair", "a": "university", "b": "research"}],
			"rewards": {"items": {"microcontroller": 1, "opamp": 2}, "xp": {"communication": 70, "engineering": 20}, "trust": 10},
			"challenge": {"type": "deadline", "days": 4, "label": "Within 4 days", "bonus": {"items": {"rf_module": 1}}}}],
		{"flag": "net_hub_installed"})


# ======================================================================
# Advanced radio investigation (v0.7, Milestone 4)
# ======================================================================

func _rf_content() -> void:
	_item("df_kit", "Field Scanner and Yagi", C.DEVICE, R.EPIC, "device", Color(0.45, 0.95, 0.85), "Sam's handheld wideband receiver with a folding 6 dBi Yagi. Covers FM, VHF and UHF, records signals and takes bearings.", {"Bands": "88–108, 136–174, 400–470 MHz", "Antenna": "6 dBi Yagi, 60°"}, 1)
	_rf_hunt("s08_hunt_voice", "The Voice on 106.7", "Sam heard a weak voice on 106.7 MHz reading names. Find where it comes from.", "fm_voice", false)
	_rf_hunt("s09_hunt_hash", "Hash on Two Metres", "A wide electrical hash buries the 145 MHz band. Track it down and switch it off.", "vhf_hash", false)
	_rf_hunt("s10_hunt_bursts", "Bursts on 433.92", "Short data bursts sit right beside a key fob on 433.92 MHz. Separate them, then find the sender.", "uhf_bursts", true)

func _rf_hunt(id: String, title: String, desc: String, src: String, clean: bool) -> void:
	var s: Dictionary = RfSources.source(src)
	var f := RfSources._fmt(float(s["freq"]))
	var obj: Array = [O("tune", "Open the field scanner (Workshop menu) and tune to %s MHz" % f, "flag", "rf_tuned_" + src)]
	if clean:
		obj.append(O("clean", "Get a clean copy: narrow filter, away from the key fob", "flag", "rf_clean_" + src))
	obj.append(O("id", "Record the signal and identify it", "flag", "rf_id_" + src))
	obj.append(O("b1", "Take a bearing on it (Direction finder tab)", "flag", "rf_bearing1_" + src))
	obj.append(O("b2", "Take a second bearing from another district", "flag", "rf_bearing2_" + src))
	obj.append(O("loc", "Cross the bearings to locate the transmitter", "flag", "rf_located_" + src))
	obj.append(O("find", "Travel there and investigate: %s" % String(s["site_name"]), "flag", "rf_found_" + src, ["rf_site_" + src]))
	_side_mission(id, title, desc, "sam", obj, {"xp": {"communication": 60, "exploration": 30}})

# ======================================================================
# Chapter 2: FIRST CONNECTION, the encrypted transmission (v0.11, Milestone 8)
# ======================================================================

func _c2_mission(id: String, title: String, desc: String, objectives: Array, next: Array[String], start_dlg: String, end_dlg: String, rewards: Dictionary) -> void:
	var m := MissionData.new()
	m.id = id
	m.title = title
	m.description = desc
	m.chapter = 2
	m.objectives = objectives
	m.next_missions = next
	m.start_dialogue = start_dlg
	m.complete_dialogue = end_dlg
	m.rewards = rewards
	m.is_side = false
	_save(m, "missions", id)

func _chapter2() -> void:
	var c := CharacterData.new()
	c.id = "warden"
	c.display_name = "Imani Reyes"
	c.role = "Civil defence duty officer"
	c.color = Color(0.95, 0.6, 0.45)
	c.callsign = "CD-DESK"
	c.bio = "Has kept the civil defence emergency desk in the underground running since the night of the blackout. Knows the grid protection drills by heart."
	_save(c, "characters", c.id)

	_c2_mission("c2_01_echoes", "Echoes in the Carrier", "Something new rides on the 104.3 carrier: short data bursts. Get copies from three different districts.", [
		O("b1", "Log the bursts in one district (record 104.3 with the field scanner, or connect a settlement node)", "flag", "c2_bursts_1"),
		O("b2", "Log the bursts in a second district", "flag", "c2_bursts_2"),
		O("b3", "Log the bursts in a third district", "flag", "c2_bursts_3"),
	], ["c2_02_key"], "c2_intro", "c2_echoes_done", {"xp": {"rf": 40, "exploration": 20}})
	_c2_mission("c2_02_key", "The Key", "The bursts are letters, shifted by a repeating key. Find the key and read them.", [
		O("decrypt", "Decrypt the bursts (Workshop menu, The 104.3 transmission)", "flag", "c2_decrypted"),
	], ["c2_03_voices"], "", "c2_plaintext", {"xp": {"electronics": 30, "rf": 30}})
	_c2_mission("c2_03_voices", "Two Answers", "The message concerns everyone on the city's feeders. Hear what the survivor groups make of it.", [
		O("relink", "Hear a group that wants the city relinked (Harbor answers the comm lab radio)", "flag", "c2_heard_relink", ["comm_lab"]),
		O("island", "Hear a group that fears it (St. Agnes Hospital or the civil defence desk)", "flag", "c2_heard_island"),
	], ["c2_04_quorum"], "", "", {"xp": {"networking": 30, "exploration": 20}})
	_c2_mission("c2_04_quorum", "Quorum", "Cascade Guard is waiting for an answer. Decide what the city sends back.", [
		O("decide", "Make the decision (Workshop menu, The 104.3 transmission)", "flag", "c2_decided"),
	], [], "", "", {"xp": {"rf": 40, "networking": 40}})

	_dlg("c2_intro", [
		L("narrator", "The day after the call to Harbor. The carrier on 104.3 is still counting, but now something rides on top of it."),
		L("player", "Short bursts between the numbers. Data. They weren't there before the link went up."),
		L("sam", "I've had them since midnight. Every burst is a little different, as if something is asking each district its own question.", {"if": {"recruited": "sam"}}),
		L("player", "If the bursts reach every district the way the carrier does, the copies should match. If they don't, the differences will tell me something."),
		L("player", "I need copies from three districts. The field scanner can record them, and any settlement on my network can log them for me.", {"journal": {"id": "c2_bursts", "title": "Bursts on the carrier", "body": "Since the Harbor link went up, short data bursts ride on the 104.3 carrier. I need copies from three districts: record 104.3 with the field scanner there, or connect a settlement node and let its operators log them.", "kind": "clue"}}),
	])
	_dlg("c2_echoes_done", [
		L("player", "Three districts, three copies. The bursts are not the same: each district gets its own block, always the same length."),
		L("player", "Not noise. Letters, scrambled. Shifted like a schoolbook cipher, with four different shifts that repeat."),
		L("player", "Four shifts. The carrier has counted four numbers since the first night.", {"journal": {"id": "c2_cipher", "title": "A four step cipher", "body": "Every fourth letter of the bursts moves by the same amount. Four shifts, repeating. The carrier has always counted four numbers.", "kind": "clue"}}),
	])
	_dlg("c2_plaintext", [
		L("radio", "CONTINUITY NODE FOUR OF NINE. CITY GRID ISLANDED AT THREE TWELVE BY CASCADE GUARD. HOLDING FOR QUORUM. ANSWER SYNC TO RELINK ALL FEEDERS AT ONCE."),
		L("player", "Three twelve. The minute the lights went out. Something called Cascade Guard cut the city into islands on purpose."),
		L("player", "And it is still holding, waiting for enough nodes to answer. If we answer, it switches every feeder back on at once."),
		L("player", "Node four of nine. There are eight more of these somewhere beyond the city.", {"journal": {"id": "c2_nine", "title": "Node four of nine", "body": "Cascade Guard islanded the city grid at 03:12 and waits for a quorum to relink it. This city is node four of nine. The blackout was never only ours.", "kind": "clue"}}),
		L("player", "This isn't my call alone. The people who live on those feeders should hear it first."),
	])
	_dlg("c2_view_mara", [
		L("mara", "Harbor-1. You sound like you found something."),
		L("player", "The bursts are a message. A machine called Cascade Guard switched the grid off at three twelve. It will switch everything back on if we answer it."),
		L("mara", "Back on. The desalination pump, the cold store, the cranes. Do you know what that means for forty-one people?"),
		L("mara", "Our harbour master heard the carrier start three seconds before the dark. That thing has been waiting for us to answer ever since. Answer it."),
		L("mara", "", {"choices": [
			{"text": "You should know all of it: switching everything on at once could burn out what's left.", "trust": 5, "actions": ["decision:harbor_told:all"], "reply": "Then we take the risk with our eyes open. It's still my answer."},
			{"text": "It's our best chance. Get the pump ready.", "trust": 2, "actions": ["decision:harbor_told:hope"], "reply": "Ready and waiting. Don't let us down."},
		]}),
		L("narrator", "Harbor wants the city relinked.", {"flag": "c2_heard_relink", "actions": ["open:transmission"]}),
	], true)
	_dlg("c2_view_elena", [
		L("elena", "A machine kept the lights off on purpose? Then a machine can put them back."),
		L("elena", "Give me power on the rail line and I can move water, food and people between districts in an afternoon. Nobody walks for a day with a jerrycan again."),
		L("player", "And if it trips again, or worse?"),
		L("elena", "Then we fix it again. We've been fixing things since the night it went dark. Answer it."),
		L("narrator", "The Railyard Camp wants the city relinked.", {"flag": "c2_heard_relink", "actions": ["open:transmission"]}),
	])
	_dlg("c2_view_leila", [
		L("leila", "Cascade Guard. We had a drill sheet for it on the ward. Nobody ever read past the first line."),
		L("leila", "It islands the grid when something upstream is failing. Whatever was failing on that night hasn't been fixed. Nobody has touched it."),
		L("leila", "Switch every feeder on at once into a broken grid and you get the same cascade, only this time into my fridges and my oxygen concentrators."),
		L("leila", "Insulin, vaccines, three patients on oxygen. Our generator keeps them alive. A surge would not."),
		L("leila", "Tell it to hold. Please."),
		L("narrator", "St. Agnes fears relinking the city.", {"flag": "c2_heard_island", "actions": ["open:transmission"]}),
	])
	_dlg("c2_view_warden", [
		L("warden", "Civil defence desk. Reyes. You decoded a Cascade Guard poll? Nobody outside the grid operator was supposed to be able to read those."),
		L("warden", "Here's the drill. The guard holds the city islanded until enough continuity nodes answer SYNC. Then it closes every breaker in one go."),
		L("warden", "It was designed to do that after the operator had fixed the fault. There is no operator. Nobody fixed anything."),
		L("warden", "If the substation is still damaged, the surge goes straight through whatever is plugged in. That includes your radio network."),
		L("warden", "My advice is to send HOLD and keep the districts apart until someone has walked the feeders. If you do answer, fix the substation first.", {"journal": {"id": "c2_drill", "title": "The Cascade Guard drill", "body": "Imani Reyes, civil defence: the guard closes every breaker at once when it gets a quorum. With the substation still damaged the surge reaches everything connected, network nodes included. Restoring the substation first would absorb most of it.", "kind": "clue"}}),
		L("narrator", "The civil defence desk fears relinking the city.", {"flag": "c2_heard_island", "actions": ["open:transmission"]}),
	])
	_dlg("c2_decision", [
		L("narrator", "The decoded burst repeats every few minutes: HOLDING FOR QUORUM. ANSWER SYNC TO RELINK ALL FEEDERS AT ONCE."),
		L("sam", "We said we'd listen first. We have. Whatever you send, I'll key it.", {"if": {"recruited": "sam", "flag": "decision_answer_carrier_wait"}}),
		L("sam", "You always said we'd answer when we were ready. Are we?", {"if": {"recruited": "sam", "flag": "decision_answer_carrier_answer"}}),
		L("narrator", "The substation is restored. It should take most of a surge.", {"if": {"flag": "restored_substation"}}),
		L("narrator", "The substation is still damaged. A relink would send the surge through the network.", {"if": {"not_flag": "restored_substation"}}),
		L("narrator", "", {"label": "hub", "choices": [
			{"text": "Answer the sync. Relink the city.", "goto": "relink_check"},
			{"text": "Send HOLD. Keep the districts islanded.", "goto": "island_check"},
			{"text": "Not yet. I want to think about it.", "end": true, "reply": "The bursts keep coming. Cascade Guard can wait a little longer."},
		]}),
		{"label": "relink_check"},
		L("narrator", "Harbor and the Railyard get power back. St. Agnes and the civil defence desk warned against it. This cannot be undone."),
		L("narrator", "", {"choices": [
			{"text": "Send SYNC.", "actions": ["story:relink"], "goto": "relink"},
			{"text": "Go back.", "goto": "hub"},
		]}),
		{"label": "island_check"},
		L("narrator", "St. Agnes keeps its generator safe. Harbor and the Railyard stay without city power. This cannot be undone."),
		L("narrator", "", {"choices": [
			{"text": "Send HOLD.", "actions": ["story:island"], "goto": "island"},
			{"text": "Go back.", "goto": "hub"},
		]}),
		{"label": "relink"},
		L("narrator", "Seven three one two, then SYNC. For a long second, nothing."),
		L("narrator", "Then every streetlight that still has a bulb comes on at once, all across the city."),
		L("narrator", "The substation hums and holds. Your network barely flickers.", {"if": {"flag": "restored_substation"}}),
		L("narrator", "Somewhere a transformer bangs. Your network nodes report in, some of them hurt.", {"if": {"not_flag": "restored_substation"}}),
		L("mara", "Harbor-1... the pump is running. The pump is running!"),
		L("narrator", "The carrier keeps counting. Now it counts something new: five of nine.", {"goto": "end"}),
		{"label": "island"},
		L("narrator", "Seven three one two, then HOLD. The bursts stop mid-word."),
		L("narrator", "The districts stay dark and apart. In St. Agnes, the generator keeps its steady note."),
		L("leila", "Thank you. Someone from the hospital is bringing you what we can spare."),
		L("narrator", "The carrier keeps counting, the same four numbers. Somewhere, eight other nodes are still waiting.", {"goto": "end"}),
		{"label": "end"},
		L("narrator", "FIRST CONNECTION, PART ONE COMPLETE", {"flag": "c2_part1_complete", "sfx": "quest_complete"}),
		L("player", "Whatever we sent, people will live with it. Better go and see what it did.", {"end": true}),
	])

# ------------------------------------------------------------ Chapter 2, part two (0.12)

func _chapter2_part2() -> void:
	var c := CharacterData.new()
	c.id = "ines"
	c.display_name = "Ines Varga"
	c.role = "Rivermouth relay operator (node five)"
	c.color = Color(0.55, 0.85, 0.75)
	c.callsign = "RIVERMOUTH"
	c.bio = "Runs the old river authority relay at Rivermouth, two valleys east. Has been listening to 104.3 alone since the night of the blackout."
	_save(c, "characters", c.id)

	_c2_mission("c2_05_brownout", "Brownout", "Every feeder came back at once, and the city is pulling more than the old lines can carry. Keep the network up and protect St. Agnes from the brownouts.", [
		O("nodes", "Bring every network node back to 75% condition or better (service them in their districts)", "flag", "c2_nodes_ok"),
		O("backup", "Get a lithium battery pack to St. Agnes (The 104.3 transmission, Aftermath)", "flag", "c2_backup_given"),
	], ["c2_06_node_five"], "", "c2_aftermath_relink", {"xp": {"repair": 40, "power": 30}})
	_c2_mission("c2_05_holdout", "Holding Out", "The districts stay apart, so each one has to stand on its own. Help the civil defence desk, and make peace with Harbor.", [
		O("charger", "Give the civil defence desk a solar charger: 2 solar cells, 2 copper wire, a 9 V battery (The 104.3 transmission, Aftermath)", "flag", "c2_charger_given"),
		O("peace", "Send Harbor a first aid kit and 2 bottles of water on the coast run (The 104.3 transmission, Aftermath)", "flag", "c2_peace_sent"),
	], ["c2_06_node_five"], "", "c2_aftermath_island", {"xp": {"power": 30, "exploration": 30}})
	_c2_mission("c2_06_node_five", "Node Five", "A new burst rides the carrier, longer than the others, and it doesn't come from this city.", [
		O("record", "Record the new burst on 104.3 with the field scanner (or let a connected settlement log it)", "flag", "c2_burst5"),
		O("decrypt", "Decrypt it (Workshop menu, The 104.3 transmission)", "flag", "c2_decrypted_5"),
	], ["c2_07_east"], "c2_five_intro", "c2_five_read", {"xp": {"rf": 40, "electronics": 20}})
	_c2_mission("c2_07_east", "Carrier East", "Node five asked for the carrier, pointed east at dawn. Your tower and its Yagi can do that.", [
		O("aim", "Aim the tower Yagi east, 60 to 120 degrees (network console)", "flag", "c2_aimed_east", ["tower"]),
		O("send", "Send the carrier east between 05:00 and 08:00 (The 104.3 transmission)", "flag", "c2_sent_east"),
	], [], "", "c2_rivermouth", {"xp": {"rf": 60, "networking": 60}})

	_dlg("c2_aftermath_relink", [
		L("leila", "The fridges held through the last two brownouts. I didn't want this, but you made it safer. Thank you."),
		L("player", "The network is back on its feet too. Now we listen again."),
	])
	_dlg("c2_aftermath_island", [
		L("warden", "The charger works. The desk can run on daylight now, whatever the guard does."),
		L("mara", "Harbor-1. The boat brought your parcel. We're still angry. But we're talking.", {"if": {"flag": "c2_peace_sent"}}),
		L("player", "Everyone is standing on their own feet. Now we listen again."),
	])
	_dlg("c2_leila_backup", [
		L("leila", "The lights came back, and since then they sink to an orange glow three or four times a night. The vaccine fridges can't take that."),
		L("player", "A battery pack between the mains and the fridges would carry them through every dip."),
		L("leila", "", {"choices": [
			{"text": "Hand over a lithium battery pack.", "if": {"item": ["li_battery_pack", 1]}, "actions": ["take:li_battery_pack:1", "flag:c2_backup_given", "trust:leila:10", "xp:power:25"], "reply": "Then the fridges stay cold whatever the city does. I owe you."},
			{"text": "I don't have one yet. I'll bring one.", "end": true, "reply": "Please hurry. The power lab can assemble one from four Li-ion cells, if you can find them."},
		]}),
		L("narrator", "St. Agnes can ride out the brownouts now."),
	])
	_dlg("c2_warden_charger", [
		L("warden", "Holding the city apart was the right call. But this desk ran on a generator, and the diesel is nearly gone."),
		L("player", "Two solar cells, some wire and a 9 volt battery as a buffer. It'll keep your radios alive on daylight alone."),
		L("warden", "", {"choices": [
			{"text": "Build it and hand it over.", "if": {"items": {"solar_cell": 2, "copper_wire": 2, "battery_9v": 1}}, "actions": ["take:solar_cell:2", "take:copper_wire:2", "take:battery_9v:1", "flag:c2_charger_given", "trust:warden:10", "xp:power:25"], "reply": "Good work. The desk owes you a favour, and I keep a list."},
			{"text": "I'm short on parts. I'll come back.", "end": true, "reply": "Search the old shops again. Things turn up when you look twice."},
		]}),
		L("narrator", "The civil defence desk runs on daylight now."),
	])
	_dlg("c2_mara_peace", [
		L("mara", "Harbor-1. You kept us in the dark. I hope it was worth it."),
		L("player", "I can't give you the city's power. I can send what Harbor needs most. There's a boat on the coast run tonight."),
		L("mara", "", {"choices": [
			{"text": "Send a first aid kit and two bottles of water.", "if": {"items": {"first_aid": 1, "water_bottle": 2}}, "actions": ["take:first_aid:1", "take:water_bottle:2", "flag:c2_peace_sent", "trust:mara:8", "trust:elena:4"], "reply": "...Thank you. That isn't nothing. Tell the boat to blink twice at the breakwater."},
			{"text": "Not yet. I'll get the supplies together.", "end": true, "reply": "We'll be here. We always are."},
		]}),
		L("narrator", "The supplies go out on the coast run."),
	], true)
	_dlg("c2_five_intro", [
		L("narrator", "That night the carrier changes again. A long burst, twice as long as any before it."),
		L("player", "It doesn't match the city's pattern. It comes in from the east, weak, as if it has crossed the hills."),
		L("player", "Someone else is out there. I need a clean recording of it.", {"journal": {"id": "c2_long_burst", "title": "A burst from the east", "body": "A new burst on 104.3, twice as long as the others, faint and from the east. Not from this city. Record it with the field scanner, or let a connected settlement log it.", "kind": "clue"}}),
	])
	_dlg("c2_five_read", [
		L("radio", "NODE FIVE OF NINE TO NODE FOUR."),
		L("player", "Node five. Another city, holding out like us."),
		L("player", "They answered what we sent. And they want the carrier pointed east at dawn, when the air is quiet and the signal carries furthest."),
		L("player", "The tower Yagi can do it. Aim it east, wait for first light, and send.", {"journal": {"id": "c2_east", "title": "Carrier east at dawn", "body": "Node five asks for our carrier pointed east at dawn. Mount the Yagi on the tower, aim it east (60 to 120 degrees on the network console), and send between 05:00 and 08:00. Resting passes three hours.", "kind": "clue"}}),
	])
	_dlg("c2_rivermouth", [
		L("narrator", "05:40. The Yagi faces the hills, and the carrier goes out east."),
		L("narrator", "For a long minute, only the hiss of the empty band."),
		L("ines", "...node four, node four, this is Rivermouth. Do you read? Please say you read."),
		L("player", "Rivermouth, this is node four. We read you. Who are you?"),
		L("ines", "Ines Varga. I run the river authority relay, two valleys east of you. I've been talking to nobody for a month."),
		L("ines", "You sent SYNC. Your guard listened. Ours didn't: it says our quorum isn't complete, and it keeps us dark. Whatever you did, it worked for you.", {"if": {"flag": "decision_quorum_relink"}}),
		L("ines", "You sent HOLD. So did we. Since then our guard has stopped asking, and I think it's waiting for every node at once.", {"if": {"flag": "decision_quorum_island"}}),
		L("ines", "", {"choices": [
			{"text": "We'll share everything: the cipher, the key, how we built the link.", "actions": ["decision:rivermouth:share", "trust:ines:10"], "reply": "Then we're not alone any more. I'll pass it on to whoever else answers."},
			{"text": "Careful. We don't know who else is listening on this band.", "actions": ["decision:rivermouth:careful", "trust:ines:4"], "reply": "Fair. We'll use the dawn window only, and say nothing in the clear."},
		]}),
		L("ines", "We still have a working depot here. Every morning I'll send a parcel of parts west with the river boat. It's not much, but it's steady."),
		L("player", "Every morning. We'll be listening."),
		L("narrator", "Two nodes of nine. Seven still out there.", {"journal": {"id": "c2_rivermouth", "title": "Rivermouth answers", "body": "Ines Varga at Rivermouth (node five) answered our carrier at dawn. She sends a parcel of parts west every morning at 07:00; it arrives in workshop storage. Seven nodes still to find.", "kind": "note"}}),
		L("narrator", "CHAPTER 2 COMPLETE: FIRST CONNECTION", {"flag": "chapter2_complete", "actions": ["flag:c2_part2_done"], "sfx": "quest_complete", "end": true}),
	], true)
