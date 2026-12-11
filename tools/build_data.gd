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
	_locations()
	_dialogues()
	_missions()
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
	_tech("signal_amplification", "RF Engineering", 4, "Signal Amplification", "Low-noise preamps and linear PAs.", {"semiconductor_salvage": 4}, ["rf_transmitters"], "", "", [], {}, 3)
	_tech("digital_modulation", "RF Engineering", 5, "Digital Modulation", "FSK and PSK data over radio.", {"rf_module": 1, "microcontroller": 1}, ["signal_amplification"], "", "", [], {}, 4)
	_tech("battery_tech", "Energy", 1, "Battery Technology", "Rebalance and recondition the battery bank: +50% capacity.", {"semiconductor_salvage": 1, "copper_wire": 2}, [], "workshop_powered", "Restore workshop power first", [], {"battery_capacity_mult": 1.5})
	_tech("solar_energy", "Energy", 2, "Solar Energy", "MPPT tracking for the roof array: +40% solar output.", {"solar_cell": 1, "copper_wire": 1}, ["battery_tech"], "", "", [], {"solar_mult": 1.4})
	_tech("power_management", "Energy", 3, "Power Management", "Smart load scheduling for remote sites.", {"voltage_regulator": 2, "relay": 2}, ["solar_energy"], "", "", [], {}, 2)
	_tech("grid_restoration", "Energy", 4, "Grid Restoration", "Bring a substation back online.", {"fuel_can": 3, "copper_wire": 10}, ["power_management"], "", "", [], {}, 4)
	_tech("radio_repeaters", "Networking", 1, "Radio Repeaters", "Receive and retransmit to bridge long distances.", {"transistor_npn": 2, "coax_cable": 2}, ["antenna_theory"], "", "", [], {}, 2)
	_tech("network_protocols", "Networking", 2, "Network Protocols", "Scheduling and addressing for shared channels.", {"microcontroller": 1}, ["radio_repeaters"], "", "", [], {}, 3)
	_tech("digital_comm", "Networking", 3, "Digital Communication", "Packet radio between settlements.", {"rf_module": 2}, ["network_protocols"], "", "", [], {}, 4)
	_tech("advanced_networking", "Networking", 4, "Advanced Networking", "Mesh routing across the city.", {"rf_module": 4}, ["digital_comm"], "", "", [], {}, 5)
	_tech("tower_construction", "Infrastructure", 1, "Tower Construction", "Erect new masts on rooftops.", {"aluminum_rod": 6, "mechanical_parts": 6}, ["antenna_theory"], "", "", [], {}, 2)
	_tech("automated_maintenance", "Infrastructure", 2, "Automated Maintenance", "Self-test and remote reboot for nodes.", {"microcontroller": 2}, ["tower_construction"], "", "", [], {}, 4)
	_tech("advanced_stations", "Infrastructure", 3, "Advanced Communication Stations", "Satellite ground terminals.", {"rf_module": 4, "solar_cell": 4}, ["automated_maintenance"], "", "", [], {}, 5)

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
