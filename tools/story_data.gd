## Chapters 3 to 6 as data: characters, places, devices, missions and
## dialogue. Called from tools/build_data.gd, whose helpers it uses (`b`).
extends RefCounted

const C = ItemData.Category
const R = ItemData.Rarity

var b # the build_data.gd SceneTree

func build(builder) -> void:
	b = builder
	_people()
	_places()
	_devices()
	_chapter3()
	_chapter4()
	_chapter5()
	_chapter6()
	_side()

func L(speaker: String, text: String, extra := {}) -> Dictionary:
	return b.L(speaker, text, extra)

func O(id: String, text: String, type: String, target: String, markers: Array = []) -> Dictionary:
	return b.O(id, text, type, target, markers)

func _j(id: String, title: String, body: String, kind := "clue") -> Dictionary:
	return {"journal": {"id": id, "title": title, "body": body, "kind": kind}}

func _mission(ch: int, id: String, title: String, desc: String, objectives: Array, next: Array[String], start_dlg: String, end_dlg: String, rewards: Dictionary) -> void:
	var m := MissionData.new()
	m.id = id
	m.title = title
	m.description = desc
	m.chapter = ch
	m.objectives = objectives
	m.next_missions = next
	m.start_dialogue = start_dlg
	m.complete_dialogue = end_dlg
	m.rewards = rewards
	b._save(m, "missions", id)

# ------------------------------------------------------------ people

func _voice(id: String, name: String, role: String, sign: String, color: Color, bio: String) -> void:
	var c := CharacterData.new()
	c.id = id
	c.display_name = name
	c.role = role
	c.callsign = sign
	c.color = color
	c.bio = bio
	b._save(c, "characters", id)

func _people() -> void:
	_voice("lantern", "LANTERN", "Sixty-six satellites", "104.3", Color(1.0, 0.55, 0.35), "The thing behind the carrier. It speaks in capital letters and keeps its promises.")
	_voice("emil", "Emil Brandt", "Stonebridge, node two", "STONEBRIDGE", Color(0.8, 0.75, 0.55), "Bell ringer and town clerk. Stonebridge has kept time by the church bells since the blackout.")
	_voice("june", "June Abara", "Saltmarsh, node three", "SALTMARSH", Color(0.5, 0.9, 0.8), "Tide surveyor. Answers every question with a number and then apologises for it.")
	_voice("aldous", "Aldous Finch", "Highmoor, node six", "HIGHMOOR", Color(0.7, 0.8, 1.0), "Eighty-one, retired meteorologist. Broadcasts the weather each morning to nobody in particular.")
	_voice("teo", "Teo Marques", "Port Cass, node seven", "PORT CASS", Color(1.0, 0.7, 0.45), "Ship's radio officer without a ship. Talks fast, sleeps never.")
	_voice("wren", "Wren", "Dry Lake, node eight", "DRY LAKE", Color(0.95, 0.85, 0.5), "Sixteen. Took over the node when the grown-ups stopped believing in it.")
	_voice("sigrid", "Sigrid Dahl", "Northlight, node nine", "NORTHLIGHT", Color(0.65, 1.0, 0.75), "Runs a polar research relay with eleven colleagues and forty dogs.")
	b._npc({
		"id": "halden", "name": "Dr. Ruth Halden", "role": "Director, Project Lantern", "home": "platform",
		"color": Color(0.9, 0.9, 1.0), "category": "leader",
		"personality": "Exact and unhurried. Doesn't defend herself unless asked, and then does it badly.",
		"background": "Designed Lantern and gave it its last order. Has kept node one's lamp lit every night since.",
		"skills": {"Systems": 5, "Cryptography": 5, "Patience": 5},
		"spot": Vector3(0.0, 0, -10.5), "facing": 0.0,
		"talks": [
			{"if": {"not_flag": "c6_met_halden"}, "dialogue": "c6_halden"},
			{"if": {"flag": "chapter6_complete"}, "dialogue": "c6_halden_after"},
			{"if": {"flag": "c6_key"}, "dialogue": "c6_halden_advice"},
			{"dialogue": "c6_halden_talk"},
		],
		"barks": [
			{"if": {"not_flag": "c6_met_halden"}, "text": "Mind the third step. It's been loose since the spring."},
			{"if": {"flag": "c6_met_halden"}, "text": "I still wind the clock. It seemed rude to stop."},
		],
		"look": {"jacket": Color(0.32, 0.36, 0.42), "pants": Color(0.18, 0.2, 0.24), "skin": Color(0.78, 0.64, 0.55),
			"scarf": Color(0.7, 0.7, 0.72), "hat": "none", "height": 0.94, "extra": "coat"},
	})
	b._npc({
		"id": "arjun", "name": "Arjun Nair", "role": "Radio operator, late of the Railyard", "home": "platform",
		"color": Color(1.0, 0.8, 0.5), "category": "survivor",
		"personality": "Cheerful, guilty and very tired of fish.",
		"background": "The Railyard Camp's radio operator. He followed the carrier out to sea in a rowing boat with a compass, and the boat did not survive the landing.",
		"skills": {"Radio": 4, "Rowing": 1},
		"spot": Vector3(-6.0, 0, -3.5), "facing": 0.6,
		"talks": [
			{"if": {"not_flag": "dlg_arjun_intro"}, "dialogue": "arjun_intro"},
			{"dialogue": "arjun_talk"},
		],
		"barks": [{"text": "A visitor! Do you have anything that isn't fish?"}],
		"look": {"jacket": Color(0.75, 0.4, 0.15), "pants": Color(0.25, 0.25, 0.3), "skin": Color(0.55, 0.38, 0.27),
			"scarf": Color(0.2, 0.45, 0.4), "hat": "beanie", "hat_color": Color(0.5, 0.15, 0.12), "height": 1.0, "extra": "vest"},
	})

# ------------------------------------------------------------ places

func _places() -> void:
	b._district({"id": "earth_station", "name": "Cinder Hill Earth Station", "theme": "earth_station", "map": Vector2(250, 250),
		"desc": "A satellite ground station on the hill in the north-west. One great dish, a control hut, and a generator that somebody left running.",
		"locked": "Something out here repeats the carrier on UHF. Cross two bearings on it to find the place.",
		"unlock": {"any": [{"flag": "rf_located_ghost_uhf"}, {"flag": "visited_earth_station"}]}, "hazard": "wind",
		"ground": Color(0.24, 0.22, 0.2), "accent": Color(1.0, 0.6, 0.4),
		"facade": [Color(0.7, 0.68, 0.62), Color(0.55, 0.56, 0.58)],
		"containers": [
			{"key": "stores", "name": "Receiver spares", "pos": Vector3(-11, 0, -7), "items": {"capacitor_ceramic": 4, "inductor_coil": 2, "transistor_npn": 3, "semiconductor_salvage": 4, "rf_connector": 3}},
			{"key": "hut", "name": "Control hut lockers", "pos": Vector3(11, 0, -8), "items": {"battery_9v": 2, "resistor_220": 3, "resistor_10k": 3, "canned_food": 2, "water_bottle": 2}},
			{"key": "genny", "name": "Generator shed", "pos": Vector3(-11, 0, -20), "items": {"fuel_can": 2, "mechanical_parts": 3, "mosfet": 1}},
		],
		"notes": [
			{"key": "log", "pos": Vector3(4.5, 0, -10.5), "title": "Dish log, night of the blackout", "body": "03:10 routine pass, LANTERN-14, clean copy. 03:11 LANTERN-14 leaves its slot and tunes to 104.3. Then 15. Then all of them. Sixty-six birds from one operator, on one frequency, and not one of them is telling us why. I am leaving the dish in tracking mode in case someone comes. - P. Lowe"},
			{"key": "poster", "pos": Vector3(-5.0, 0, -4.5), "title": "Framed poster in the hut", "body": "PROJECT LANTERN: WHEN EVERY OTHER LIGHT GOES OUT. A smiling family looks up at a ring of little stars. Underneath: 66 satellites. 9 ground nodes. One promise. Someone has underlined 'promise' in pencil, twice."},
		],
		"cache": {"pos": Vector3(16, 0, -22), "name": "Peter's lunchbox", "items": {"rf_module": 1, "microcontroller": 1, "energy_bar": 1}, "hint": "An operator's lunchbox with no lunch in it."},
	})
	b._district({"id": "level_b", "name": "Meridian Level B", "theme": "level_b", "map": Vector2(1180, 250),
		"desc": "The floor under the annex that no map shows. Server halls, an incident room, and coffee cups still on the desks.",
		"locked": "There is a service lift at the Meridian annex with no floor marked on it.",
		"unlock": {"flag": "c5_door_open"}, "hazard": "dark",
		"ground": Color(0.42, 0.45, 0.48), "accent": Color(0.45, 0.8, 1.0),
		"facade": [Color(0.6, 0.63, 0.66)],
		"containers": [
			{"key": "racks", "name": "Spare parts rack", "pos": Vector3(-11, 0, -9), "items": {"microcontroller": 2, "rf_module": 2, "voltage_regulator": 2, "mosfet": 2}, "rare": true},
			{"key": "canteen", "name": "Canteen cupboard", "pos": Vector3(11, 0, -2), "items": {"canned_food": 3, "water_bottle": 3, "energy_bar": 2}},
			{"key": "emergency", "name": "Emergency locker", "pos": Vector3(11, 0, -19), "items": {"solar_cell": 2, "li_battery_pack": 1, "first_aid": 1}},
		],
		"notes": [
			{"key": "greyfield", "pos": Vector3(3.5, 0, -5.0), "title": "Briefing: GREYFIELD", "body": "Four days before the blackout. We call it GREYFIELD. It is in the firmware of pumps, breakers, routers, ventilators, cars. It copies itself across any link and does nothing else, yet. Its clock is set for 04:00 on the 19th. In the lab it then erased every controller it could reach, including the ones that keep reactors cool. We have no patch. We have four days."},
			{"key": "clock", "pos": Vector3(-3.0, 0, -12.0), "title": "Countdown printout", "body": "03:12:40 all links down. 03:30 silence confirmed, nine regions. 04:00:00 GREYFIELD trigger. Reachable targets: 0. Damage: 0. Handwritten below: It worked. God forgive us, it worked. Nine hours, then we turn it back on."},
		],
		"cache": {"pos": Vector3(15, 0, -23), "name": "Desk with a birthday card", "items": {"military_radio_board": 1, "opamp": 2, "li_battery_pack": 1}, "hint": "Happy 40th, Ruth. Try to sleep this week."},
	})
	b._district({"id": "platform", "name": "Lantern Control, Node One", "theme": "platform", "map": Vector2(1940, 300),
		"desc": "An old weather platform twelve miles out, due east of the pier. One window is lit.",
		"locked": "Mara's boat could make the crossing, if there were a reason and enough fuel.",
		"unlock": {"flag": "c6_passage"}, "hazard": "wind",
		"ground": Color(0.3, 0.31, 0.32), "accent": Color(1.0, 0.8, 0.45),
		"facade": [Color(0.6, 0.58, 0.52)],
		"containers": [
			{"key": "galley", "name": "Galley", "pos": Vector3(-11, 0, -9), "items": {"canned_food": 3, "water_bottle": 4, "energy_bar": 2}},
			{"key": "store", "name": "Instrument store", "pos": Vector3(11, 0, -7), "items": {"coax_cable": 3, "rf_connector": 3, "solar_cell": 2, "fuel_can": 1}},
		],
		"notes": [
			{"key": "order", "pos": Vector3(6.5, 0, -10.0), "title": "Order of the night, node one", "body": "To Lantern, all satellites, 03:12:00. ISOLATE. Key 7312. Cut every link and hold until a quorum of the nine nodes releases you together. No single voice may release you, mine included. Signed R. Halden."},
			{"key": "logbook", "pos": Vector3(-4.0, 0, -13.0), "title": "Node one logbook", "body": "Hour 9. No node has called. Hour 12. The standing orders. They were told not to answer the carrier. I wrote those orders. Hour 30. They can't reach each other to agree, because I cut them off from each other. Hour 200. Lamp lit. Day 31. Lamp lit."},
		],
		"cache": {"pos": Vector3(15, 0, -21), "name": "Tin under the bunk", "items": {"antibiotics": 2, "li_battery_pack": 1, "microcontroller": 1}, "hint": "A tin of letters, none of them posted. And some useful things."},
	})

# ------------------------------------------------------------ devices

func _devices() -> void:
	var cyan := Color(0.4, 0.9, 1.0)
	b._item("lna_preamp", "Low-Noise Preamplifier", C.DEVICE, R.RARE, "device", cyan, "One quiet transistor right at the antenna. Makes a deaf dish hear satellites again.", {"Gain": "18 dB", "Noise figure": "1.2 dB"}, 1)
	b._item("hf_transceiver", "Short Wave Transceiver", C.DEVICE, R.EPIC, "device", Color(1.0, 0.8, 0.45), "Covers 80, 40, 20 and 15 metres. Bounces signals off the sky to other cities.", {"Bands": "3.7 / 7.1 / 14.2 / 21.2 MHz", "Power": "40 W"}, 1)
	b._item("lantern_uplink", "Lantern Uplink", C.DEVICE, R.EPIC, "device", Color(1.0, 0.6, 0.4), "A satellite uplink that speaks Lantern's own protocol. There is one job for it.", {"Uplink": "UHF, 25 W", "Key": "needs release"}, 1)

	var x := BlueprintData.new()
	x.id = "lna_preamp"
	x.display_name = "Low-Noise Preamplifier"
	x.level = 6
	x.description = "Satellites are faint. This stage sits at the dish and lifts their signal above the noise of everything that follows it."
	x.output_item = "lna_preamp"
	x.test_kind = "preamp"
	x.slots = [
		b._slot("J1", "J1 From dish", "rf_connector", Vector2(120, 330), {"in": Vector2(60, 0)}),
		b._slot("C1", "C1 Input cap", "capacitor_ceramic", Vector2(320, 330), {"a": Vector2(-55, 0), "b": Vector2(55, 0)}),
		b._slot("R1", "R1 Bias", "resistor_10k", Vector2(480, 150), {"a": Vector2(0, -60), "b": Vector2(0, 60)}),
		b._slot("L1", "L1 RF choke", "inductor_coil", Vector2(740, 150), {"a": Vector2(0, -60), "b": Vector2(0, 60)}),
		b._slot("Q1", "Q1 Low noise", "transistor_npn", Vector2(660, 350), {"b": Vector2(-65, 0), "c": Vector2(30, -55), "e": Vector2(30, 60)}),
		b._slot("R2", "R2 Stabiliser", "resistor_220", Vector2(690, 530), {"a": Vector2(0, -50), "b": Vector2(0, 50)}),
		b._slot("C2", "C2 Output cap", "capacitor_ceramic", Vector2(900, 290), {"a": Vector2(-55, 0), "b": Vector2(55, 0)}),
		b._slot("J2", "J2 To receiver", "rf_connector", Vector2(1110, 170), {"out": Vector2(-60, 0)}),
		b._slot("B1", "B1 Battery", "battery_9v", Vector2(1110, 430), {"+": Vector2(0, -70), "-": Vector2(0, 70)}, true),
	]
	x.nets = [
		{"name": "Dish input", "pins": ["J1.in", "C1.a"], "volts": 0.0, "symptom": "Hiss only: nothing from the dish gets in.", "explain": "The dish feed enters through C1, which keeps DC off the cable."},
		{"name": "Base", "pins": ["C1.b", "R1.b", "Q1.b"], "volts": 5.6, "symptom": "No gain: the transistor is off.", "explain": "R1 biases Q1, and C1 brings the signal to the same point."},
		{"name": "Supply", "pins": ["B1.+", "R1.a", "L1.a"], "volts": 9.0, "symptom": "Dead: no supply.", "explain": "Battery + feeds the bias resistor and the choke."},
		{"name": "Collector", "pins": ["L1.b", "Q1.c", "C2.a"], "volts": 9.0, "symptom": "No output: the collector is unloaded.", "explain": "The choke passes DC but blocks RF, so the amplified signal has to leave through C2."},
		{"name": "Output", "pins": ["C2.b", "J2.out"], "volts": 0.0, "symptom": "The receiver hears nothing new.", "explain": "C2 passes the signal on and keeps DC away from the receiver."},
		{"name": "Emitter", "pins": ["Q1.e", "R2.a"], "volts": 5.0, "symptom": "It howls: nothing holds the gain steady.", "explain": "R2 gives a little feedback, which stops the stage oscillating."},
		{"name": "Ground", "pins": ["R2.b", "B1.-"], "volts": 0.0, "symptom": "Dead: no return path.", "explain": "Current returns to battery − through R2."},
	]
	x.supply_pos = "B1.+"
	x.supply_neg = "B1.-"
	x.slot_hints = {"J1": "From the dish feed.", "C1": "Passes RF, blocks DC.", "R1": "Turns Q1 on.", "L1": "Feeds DC, blocks RF.", "Q1": "The quiet one. Everything depends on it.", "R2": "Keeps the stage stable.", "C2": "Hands the signal on.", "J2": "To the receiver.", "B1": "9 V supply."}
	x.learning_notes = ["The first amplifier sets the noise of the whole receiver, so it goes at the antenna, before the cable loss.", "A choke is a wire to DC and a wall to RF."]
	x.xp_reward = 90
	b._save(x, "blueprints", x.id)

	x = BlueprintData.new()
	x.id = "hf_transceiver"
	x.display_name = "Short Wave Transceiver"
	x.level = 7
	x.description = "VHF stops at the horizon. Short wave goes up, bends off the ionosphere and comes down in another country."
	x.output_item = "hf_transceiver"
	x.test_kind = "hf"
	x.slots = [
		b._slot("B1", "B1 Battery", "battery_9v", Vector2(110, 330), {"+": Vector2(0, -70), "-": Vector2(0, 70)}, true),
		b._slot("S1", "S1 Power", "switch_toggle", Vector2(290, 120), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		b._slot("U1", "U1 Radio module", "rf_module", Vector2(430, 340), {"+": Vector2(0, -65), "-": Vector2(0, 65), "out": Vector2(75, -25), "rx": Vector2(75, 30)}),
		b._slot("Q1", "Q1 Power amp", "mosfet", Vector2(730, 290), {"g": Vector2(-65, 0), "d": Vector2(30, -55), "s": Vector2(30, 60)}),
		b._slot("L1", "L1 PA choke", "inductor_coil", Vector2(860, 120), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		b._slot("C1", "C1 Tuning", "capacitor_variable", Vector2(1000, 270), {"a": Vector2(-55, 0), "b": Vector2(55, 0)}),
		b._slot("J1", "J1 Aerial feed", "coax_cable", Vector2(1150, 440), {"core": Vector2(0, -60), "shield": Vector2(0, 60)}),
		b._slot("U2", "U2 Audio", "opamp", Vector2(690, 520), {"+": Vector2(0, -50), "-": Vector2(0, 50), "in": Vector2(-70, 0), "out": Vector2(70, 0)}),
		b._slot("SP1", "SP1 Speaker", "speaker", Vector2(930, 510), {"a": Vector2(-55, 0), "b": Vector2(55, 0)}),
	]
	x.nets = [
		{"name": "Battery +", "pins": ["B1.+", "S1.a"], "volts": 9.0, "symptom": "Dead: no power.", "explain": "Battery + goes to the switch."},
		{"name": "Supply", "pins": ["S1.b", "U1.+", "L1.a", "U2.+"], "volts": 9.0, "symptom": "Parts of the set stay dark.", "explain": "The switch feeds the module, the amplifier choke and the audio stage."},
		{"name": "Drive", "pins": ["U1.out", "Q1.g"], "volts": 3.0, "symptom": "No output power: the amplifier has nothing to amplify.", "explain": "The module drives the MOSFET gate."},
		{"name": "Drain", "pins": ["L1.b", "Q1.d", "C1.a"], "volts": 9.0, "symptom": "Q1 runs cold: it has no supply or no load.", "explain": "The choke feeds the drain, and the RF leaves through C1."},
		{"name": "Aerial", "pins": ["C1.b", "J1.core"], "volts": 0.0, "symptom": "All the power comes back: the aerial isn't connected.", "explain": "C1 tunes out the wire's reactance so power goes into the sky."},
		{"name": "Received audio", "pins": ["U1.rx", "U2.in"], "volts": 0.1, "symptom": "It sends but can't hear.", "explain": "The module's receive output feeds the audio amplifier."},
		{"name": "Speaker", "pins": ["U2.out", "SP1.a"], "volts": 4.5, "symptom": "Silence from the speaker.", "explain": "The op-amp drives the speaker."},
		{"name": "Ground", "pins": ["B1.-", "U1.-", "Q1.s", "U2.-", "SP1.b", "J1.shield"], "volts": 0.0, "symptom": "It hums and nothing works right.", "explain": "Everything shares battery −, the cable shield included."},
	]
	x.supply_pos = "B1.+"
	x.supply_neg = "B1.-"
	x.extra_cost = {"copper_wire": 4}
	x.slot_hints = {"B1": "Bench supply for testing.", "S1": "Power switch.", "U1": "Makes and hears the signal.", "Q1": "Forty watts, if you're kind to it.", "L1": "Feeds the drain.", "C1": "Tunes the aerial.", "J1": "To the wire beam on the roof.", "U2": "Lifts the audio.", "SP1": "Other people live in here."}
	x.learning_notes = ["Each distance has a highest usable frequency. Above it a signal passes into space.", "By day the lower ionosphere absorbs low bands. By night they come alive."]
	x.xp_reward = 110
	b._save(x, "blueprints", x.id)

	x = BlueprintData.new()
	x.id = "lantern_uplink"
	x.display_name = "Lantern Uplink"
	x.level = 8
	x.description = "Everything you've learned, on one board: a controller that speaks Lantern's protocol, a radio that can jump frequency with it, and enough power to be heard in orbit."
	x.output_item = "lantern_uplink"
	x.test_kind = "uplink"
	x.slots = [
		b._slot("B1", "B1 Battery", "battery_9v", Vector2(110, 330), {"+": Vector2(0, -70), "-": Vector2(0, 70)}, true),
		b._slot("S1", "S1 Arm", "switch_toggle", Vector2(290, 120), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		b._slot("VR1", "VR1 Regulator", "voltage_regulator", Vector2(350, 330), {"in": Vector2(0, -60), "out": Vector2(65, 0), "gnd": Vector2(0, 60)}),
		b._slot("U1", "U1 Controller", "microcontroller", Vector2(560, 330), {"+": Vector2(0, -65), "-": Vector2(0, 65), "out": Vector2(70, 0)}),
		b._slot("U2", "U2 Hopping radio", "military_radio_board", Vector2(770, 330), {"+": Vector2(0, -65), "-": Vector2(0, 65), "in": Vector2(-70, 0), "out": Vector2(70, 0)}),
		b._slot("Q1", "Q1 Power amp", "mosfet", Vector2(970, 330), {"g": Vector2(-65, 0), "d": Vector2(30, -55), "s": Vector2(30, 60)}),
		b._slot("L1", "L1 PA choke", "inductor_coil", Vector2(860, 120), {"a": Vector2(-60, 0), "b": Vector2(60, 0)}),
		b._slot("J1", "J1 To antenna", "rf_connector", Vector2(1160, 200), {"in": Vector2(-50, 0), "shield": Vector2(0, 60)}),
	]
	x.nets = [
		{"name": "Battery +", "pins": ["B1.+", "S1.a"], "volts": 9.0, "symptom": "Dead: no power.", "explain": "Battery + goes to the arming switch."},
		{"name": "Raw supply", "pins": ["S1.b", "VR1.in", "L1.a"], "volts": 9.0, "symptom": "The logic and the amplifier have no supply.", "explain": "The full battery voltage feeds the regulator and the power amplifier."},
		{"name": "5 V logic", "pins": ["VR1.out", "U1.+", "U2.+"], "volts": 5.0, "symptom": "The controller never wakes.", "explain": "The controller and radio board run on clean 5 V."},
		{"name": "Message", "pins": ["U1.out", "U2.in"], "volts": 2.5, "symptom": "It sends an empty carrier.", "explain": "The controller hands the message to the radio."},
		{"name": "Drive", "pins": ["U2.out", "Q1.g"], "volts": 3.0, "symptom": "Too weak to reach orbit.", "explain": "The radio drives the power amplifier's gate."},
		{"name": "Output", "pins": ["L1.b", "Q1.d", "J1.in"], "volts": 9.0, "symptom": "No power reaches the antenna.", "explain": "The amplified signal leaves from the drain."},
		{"name": "Ground", "pins": ["B1.-", "VR1.gnd", "U1.-", "U2.-", "Q1.s", "J1.shield"], "volts": 0.0, "symptom": "Nothing agrees on what zero is.", "explain": "One ground for everything."},
	]
	x.supply_pos = "B1.+"
	x.supply_neg = "B1.-"
	x.extra_cost = {"rf_module": 1}
	x.slot_hints = {"B1": "Supply.", "S1": "Arms the uplink.", "VR1": "Clean 5 V for the logic.", "U1": "Speaks Lantern's protocol.", "U2": "Follows Lantern from frequency to frequency.", "Q1": "Twenty-five watts, straight up.", "L1": "Feeds the amplifier.", "J1": "To the antenna at node one."}
	x.learning_notes = ["A satellite 550 km up is closer than the next city but one. Line of sight does the rest.", "Lantern needs a key and a quorum. The radio is only the envelope."]
	x.xp_reward = 140
	b._save(x, "blueprints", x.id)

# ------------------------------------------------------------ Chapter 3

func _chapter3() -> void:
	_mission(3, "c3_01_ghosts", "Ghosts on the Band", "The carrier's four numbers have turned up on two more bands and a second FM channel. Record each copy and compare them.", [
		O("fm", "Record and identify the ghost on 107.3 MHz (field scanner, FM)", "flag", "rf_id_ghost_fm"),
		O("vhf", "Record and identify the ghost on 152.650 MHz (field scanner, VHF)", "flag", "rf_id_ghost_vhf"),
		O("uhf", "Record and identify the ghost on 468.100 MHz (field scanner, UHF)", "flag", "rf_id_ghost_uhf"),
	], ["c3_02_crossing"] as Array[String], "c3_intro", "c3_echo", {"xp": {"rf": 40}, "items": {"mosfet": 1, "transistor_npn": 2}})
	_mission(3, "c3_02_crossing", "Where the Echo Lives", "An echo has to bounce off something. The ghosts have a direction, and the carrier never did.", [
		O("b1", "Take a bearing on 468.100 MHz (field scanner, Direction finder)", "flag", "rf_bearing1_ghost_uhf"),
		O("b2", "Take a second bearing from another district", "flag", "rf_bearing2_ghost_uhf"),
		O("loc", "Cross the bearings to find the repeater", "flag", "rf_located_ghost_uhf"),
	], ["c3_03_station"] as Array[String], "", "c3_located", {"xp": {"rf": 40, "exploration": 20}, "items": {"semiconductor_salvage": 4}})
	_mission(3, "c3_03_station", "Cinder Hill", "An abandoned satellite station is still repeating what it hears. Find out what it was listening to, and mend its hearing.", [
		O("visit", "Travel to Cinder Hill Earth Station (travel map)", "flag", "visited_earth_station"),
		O("find", "Investigate the repeater rack", "flag", "rf_found_ghost_uhf", ["rf_site_ghost_uhf"]),
		O("log", "Read the dish log", "flag", "read_dn_earth_station_log", ["dn_earth_station_log"]),
		O("research", "Research Signal Amplification", "research", "signal_amplification", ["research_station"]),
		O("build", "Build a low-noise preamplifier at the electronics bench", "build", "lna_preamp", ["electronics_bench"]),
		O("fit", "Fit it at the dish control desk (Cinder Hill)", "flag", "c3_lna_fitted", ["saga_dish"]),
	], ["c3_04_pass"] as Array[String], "", "c3_dish_ready", {"xp": {"engineering": 40, "rf": 30}, "items": {"rf_module": 1}})
	_mission(3, "c3_04_pass", "Overhead", "One of the sources passes over every hour and a half. Follow it across the sky and copy down what it has to say.", [
		O("pass", "Track a satellite pass at the dish control desk until the download is complete", "flag", "c3_pass_done", ["saga_dish"]),
	], [] as Array[String], "", "c3_downlink", {"xp": {"rf": 60}, "items": {"rf_module": 2, "microcontroller": 2, "coax_cable": 2}})

	b._dlg("c3_intro", [
		L("narrator", "Three nights after Rivermouth. You're tidying the bench with the scanner left running when it stops on a frequency nobody uses."),
		L("radio", "...seven... three... one... two..."),
		L("player", "That's the carrier. But this isn't 104.3."),
		L("narrator", "The scanner moves on, and stops again, on another band. Then a third."),
		L("sam", "Same count, same rhythm. But listen, put them side by side. The new ones are late. A fraction of a second, every time.", {"if": {"recruited": "sam"}}),
		L("player", "Three copies, on three bands. If I record each one I can lay them over the original and see what's different.", _j("c3_ghosts", "Ghosts on the band", "The carrier's four numbers have appeared on 107.3, 152.650 and 468.100 MHz. Record and identify each one with the field scanner. If a copy is too noisy, move closer or aim the antenna.")),
	])
	b._dlg("c3_echo", [
		L("player", "Laid over the original they match to the last click. Except they're all late, by exactly the same quarter of a second."),
		L("player", "So they aren't three more carriers. They're one echo, on three bands. Something hears 104.3, waits a moment and says it again."),
		L("noor", "You know what repeats everything it hears a beat late? A person with headphones on. Or a machine somebody left switched on.", {"if": {"flag": "met_noor"}}),
		L("player", "And an echo is made on the ground. The carrier never had a direction. This one will.", _j("c3_echo", "An echo has a direction", "The three ghosts are the same transmission, repeated a quarter of a second late by something on the ground. Take bearings on 468.100 MHz from two districts and cross them.")),
	])
	b._dlg("c3_located", [
		L("player", "The lines cross on Cinder Hill, away in the north-west. There's nothing up there but sheep and..."),
		L("player", "The earth station. The big white dish you can see from the ring road on a clear day. I'd forgotten it was there."),
		L("ravi", "I sold them a kettle once. Lovely people. Very quiet about what they did.", {"if": {"flag": "met_ravi"}}),
		L("player", "It's a satellite station. What does it have to listen to, with the whole world switched off?"),
	])
	b._dlg("c3_dish_deaf", [
		L("narrator", "The desk is lit. A green line crawls across a round screen: something is going over, right now. The meter barely moves."),
		L("player", "The dish still tracks, but it's nearly deaf. The amplifier up at the feed has burned out."),
		L("player", "A low-noise preamplifier would bring its hearing back. I can build one, once I've worked out how. The dish log might say what it was listening to.", {"flag": "c3_seen_desk"}),
	])
	b._dlg("c3_dish_fit", [
		L("narrator", "You climb the ladder behind the dish with your preamplifier in your teeth and swap it for the burnt one."),
		L("player", "Come on. Hear something.", {"actions": ["take:lna_preamp:1", "xp:engineering:30"], "sfx": "relay_click"}),
		L("narrator", "Back at the desk, the noise on the meter drops to a whisper. And above the whisper, faintly, a tone.", {"flag": "c3_lna_fitted"}),
	])
	b._dlg("c3_dish_ready", [
		L("player", "It has the same four numbers in it. But there's more folded underneath: a lot more, sent fast, meant for a dish like this one."),
		L("player", "It only lasts while the thing is above the horizon. The dish has to follow it, and the receiver has to follow its pitch as it goes by, like a train whistle.", _j("c3_doppler", "Following a satellite", "A satellite pass lasts just over a minute on the desk. Keep the dish on it, and keep the receiver on its frequency: it arrives high and leaves low. Whatever I copy is kept, so a second pass can finish the job.", "note")),
	])
	b._dlg("c3_downlink", [
		L("narrator", "The tone drops, falls away over the southern horizon and is gone. The desk printer wakes with a clatter that nearly stops your heart."),
		L("radio", "LANTERN-31 OF 66. STATE: HOLDING. LAST ORDER: ISOLATE. ORDER GIVEN 03:12:00. ORDER KEY 7312."),
		L("radio", "NODES REQUIRED TO RELEASE: QUORUM. NODES HEARD SINCE ORDER: 0. CALLING. CALLING. CALLING."),
		L("player", "Sixty-six satellites. That's why it had no direction. It's coming from the whole sky at once."),
		L("player", "And it didn't break down. Somebody gave it an order, at twelve minutes past three. It's still following it."),
		L("player", "The numbers aren't a threat. They're the key it was locked with. It's reading them out so that somebody will know what to say back.", _j("c3_lantern", "Lantern", "The carrier is LANTERN, 66 satellites. At 03:12:00 it was ordered to ISOLATE with key 7312, and it is still holding. Only a quorum of nodes can release it. In all this time it has heard from none. Who gave the order, and why, it doesn't say.")),
		L("narrator", "Mara calls on the evening schedule, as she always does. She can hear that something has happened."),
		L("mara", "", {"choices": [
			{"text": "Tell everyone: something up there was ordered to do this.", "actions": ["decision:lantern_told:all", "trust:mara:6", "trust:leila:3"], "reply": "Ordered. By people. I think I liked it better when it was a storm. ...Thank you for not sitting on it."},
			{"text": "Tell only Mara, until you know who gave the order.", "actions": ["decision:lantern_told:mara", "trust:mara:3", "trust:warden:5"], "reply": "I'll keep it. But secrets go off, you know. Like fish."},
		]}),
		L("player", "It wants a quorum. So we'd better find out what a quorum sounds like."),
		L("narrator", "CHAPTER 3 COMPLETE: DEAD FREQUENCIES", {"flag": "chapter3_complete", "sfx": "quest_complete", "end": true}),
	])

# ------------------------------------------------------------ Chapter 4

func _chapter4() -> void:
	_mission(4, "c4_01_table", "A Seat at the Table", "Lantern will listen to nodes, not to lone voices. First this city has to be able to speak as one.", [
		O("three", "Connect three settlements to your network (Network operations)", "flag", "c4_three"),
		O("council", "Hold the first council over the network (Workshop menu, The Lantern file)", "flag", "c4_council_held"),
	], ["c4_02_shares"] as Array[String], "c4_intro", "", {"xp": {"networking": 40}, "items": {"microcontroller": 1}})
	_mission(4, "c4_02_shares", "Twelve Channels", "The backbone carries twelve voices at once, and five groups want sixteen or more. Someone has to decide, and they've all looked at you.", [
		O("fuel", "Settle the argument about the diesel (The Lantern file)", "flag", "c4_fuel_settled"),
		O("plan", "Share out the twelve channels (The Lantern file, Council)", "flag", "c4_shares_set"),
	], ["c4_03_far"] as Array[String], "", "c4_shares_done", {"xp": {"networking": 50}, "items": {"rf_module": 2, "opamp": 1}})
	_mission(4, "c4_03_far", "Over the Horizon", "The other nodes are hundreds of miles away. Only short wave reaches that far, and only when the sky allows it.", [
		O("research", "Research Digital Communication", "research", "digital_comm", ["research_station"]),
		O("build", "Build the short wave transceiver at the electronics bench", "build", "hf_transceiver", ["electronics_bench"]),
		O("first", "Reach another city on short wave (The Lantern file, or the communication lab)", "flag", "c4_first_contact", ["comm_lab"]),
		O("five", "Bring five of the nine nodes together", "flag", "c4_nodes_5", ["comm_lab"]),
	], ["c4_04_charter"] as Array[String], "", "", {"xp": {"rf": 60, "networking": 40}, "items": {"microcontroller": 1}})
	_mission(4, "c4_04_charter", "Who May Speak", "Five cities on one frequency, and already someone is telling lies on it. The network needs a rule.", [
		O("charter", "Put the charter to the council (The Lantern file)", "flag", "c4_charter"),
	], [] as Array[String], "", "c4_end", {"xp": {"networking": 60}, "items": {"relay": 1, "microcontroller": 2, "solar_cell": 2}})

	b._dlg("c4_intro", [
		L("player", "A quorum. Nine nodes were meant to answer together. We're one of them, but what's a node? A box in a basement? Or everybody it was put there for?"),
		L("warden", "Civil defence desk. The plan was always that a node speaks for its region. 'The authenticated voice of the people served.' It's in the binder. Nobody ever asked how you'd get one."),
		L("player", "Then we'll have to make one. Get everyone on the same network and ask them."),
		L("player", "Three settlements connected, at least. More would be better.", _j("c4_voice", "The voice of a node", "A node is meant to speak for the people it serves. Connect three settlements to the network (survey a site, build, give it a clean channel), then hold a council.", "note")),
	])
	b._dlg("c4_council", [
		L("narrator", "Seven in the evening. For the first time since the blackout, five rooms full of people are listening to the same silence."),
		L("mara", "Harbor's here."),
		L("leila", "St. Agnes. Briefly. I have a man with a fish hook in him."),
		L("elena", "Railyard. We're all here. The children too, they wanted to hear."),
		L("bill", "Bill Okoye, for Maple Row. I, ah. I've never done this. Is my daughter on?"),
		L("leila", "Hello, Dad."),
		L("warden", "Civil defence desk. For the record, this is the first multi-district conference since the event. Somebody should say something important."),
		L("player", "", {"choices": [
			{"text": "\"We're not here to be in charge of each other. We're here so nobody is alone.\"", "actions": ["trust:mara:4", "trust:bill:4", "trust:leila:4"], "reply": "...I'm writing that down.", "reply_speaker": "bill"},
			{"text": "\"There's a machine up there that will only listen if we agree. So let's practise.\"", "actions": ["trust:elena:5", "trust:warden:5"], "reply": "Ha! Then we're all doomed. Go on.", "reply_speaker": "elena"},
		]}),
		L("narrator", "They talk for two hours. Mostly about water. At the end nobody wants to be the first to switch off."),
		L("elena", "One thing. Twelve channels on this backbone. We need four. I know the others will say the same. So who decides?"),
		L("narrator", "Nobody answers. It takes you a moment to understand that they're waiting for you.", {"flag": "c4_council_held", "actions": ["open:lantern"]}),
	], true)
	b._dlg("c4_fuel", [
		L("elena", "The tanker on the north siding is ours. We found it, we guarded it. It's enough to run a train to the coast and back."),
		L("leila", "It's enough to run my theatre for five weeks."),
		L("elena", "A train brings food for everybody."),
		L("leila", "And I'd have to be alive to eat it, Elena, and so would they."),
		L("narrator", "Both of them have stopped talking to each other. They're talking to you."),
		L("player", "", {"choices": [
			{"text": "The hospital gets the diesel.", "actions": ["decision:fuel:hospital", "trust:leila:10", "trust:elena:-6"], "reply": "...Fine. I'll bring it round myself. If she wastes a drop I'm taking it back.", "reply_speaker": "elena"},
			{"text": "The train gets the diesel.", "actions": ["decision:fuel:railyard", "trust:elena:10", "trust:leila:-6"], "reply": "Then it had better come back full. I'll do the evening list by torchlight.", "reply_speaker": "leila"},
			{"text": "Put in three cans of your own, so there's enough for both.", "if": {"item": ["fuel_can", 3]}, "show_locked": true, "actions": ["take:fuel_can:3", "decision:fuel:both", "trust:leila:8", "trust:elena:8", "xp:exploration:20"], "reply": "That's your winter you're pouring in there. ...We'll remember it.", "reply_speaker": "elena"},
		]}),
		L("narrator", "It's settled. Not everybody is happy, and everybody is still on the air. That might be what a council is.", {"flag": "c4_fuel_settled", "actions": ["open:lantern"]}),
	], true)
	b._dlg("c4_shares_done", [
		L("warden", "Channel plan received. I've pinned it up. It's the first new piece of paper on this wall since the night."),
		L("mara", "It isn't what I asked for. It's fair, though. Don't tell anyone I said so."),
		L("player", "That's one node with one voice. Now for the others."),
		L("ines", "Rivermouth here. I can hear Stonebridge's bells when the wind is right, but I can't raise them. Your sort of radio stops at the hills. You want short wave. Bounce it off the sky.", {"if": {"flag": "chapter2_complete"}}),
		L("player", "Off the sky. All right. How hard can it be?", _j("c4_shortwave", "Short wave", "Signals between 3 and 30 MHz bend back off the ionosphere. For each distance there's a highest usable frequency, which rises in the afternoon and falls at night. Low bands are soaked up by daylight and noisy, but they work after dark. Pick the highest band that stays under the limit.", "note")),
	])

	b._dlg("c4_node_two", [
		L("narrator", "Through the hiss, impossibly, a church bell."),
		L("emil", "Stonebridge. This is Stonebridge, node two. If that is a recording I shall be extremely upset."),
		L("player", "It's not a recording. This is node four. We've got a harbour, a hospital, a railway and a very patient bus driver."),
		L("emil", "A bus driver! We've had no post, no trains and no news. I ring the hours so people know that time is still going on."),
		L("emil", "We had an order, you know. Do not answer the carrier. I kept that order for weeks. I should like very much to know who wrote it."),
		L("player", "So would I. Will you stand with us, when it matters?"),
		L("emil", "My dear friend, I'd stand with you if you were selling encyclopaedias.", {"actions": ["saga:contact:two"], "sfx": "signal_lock"}),
	], true)
	b._dlg("c4_node_three", [
		L("june", "Saltmarsh, node three. Your signal's strength seven, it's 14 degrees here and there are 2,206 of us. Sorry. I count when I'm nervous."),
		L("player", "Two thousand people?"),
		L("june", "2,206. A baby on Tuesday. We flooded the low fields to keep the pumps from mattering. We're all right. We thought we were the only ones all right."),
		L("june", "I've been logging the carrier. It dips for 0.4 of a second every 95 minutes, as if it's listening for something. I didn't answer. We were told not to."),
		L("player", "Everybody was. I think that's what went wrong."),
		L("june", "Then that's 2,206 votes for answering it. I'll ask them properly. But I know them.", {"actions": ["saga:contact:three"], "sfx": "signal_lock"}),
	], true)
	b._dlg("c4_node_six", [
		L("aldous", "...light airs from the north-west, visibility good, and that is the weather at Highmoor for nobody at all. Good evening, nobody."),
		L("player", "Good evening, Highmoor. This is node four."),
		L("narrator", "A very long pause. Something falls over."),
		L("aldous", "I'm eighty-one. You might have coughed first."),
		L("aldous", "I've read the weather every night. My late wife used to say someone is always listening. I'd rather begun to think she was being kind."),
		L("player", "She was right. I've got a question for you. Did you ever deal with a Project Lantern?"),
		L("aldous", "Lantern! They took over one of our old weather platforms. Out at sea, east of a harbour. Node one, they called it. They kept a lamp in the window. The pilots used to like it.", _j("c4_platform", "Node one had a lamp", "Aldous Finch at Highmoor: Lantern's people took over an old weather platform at sea, east of a harbour. They called it node one, and there was always a lamp in the window.")),
		L("aldous", "Count me in for whatever it is. And do call again. Tomorrow will be fine, with a little cloud.", {"actions": ["saga:contact:six"], "sfx": "signal_lock"}),
	], true)
	b._dlg("c4_node_seven", [
		L("teo", "Port Cass Port Cass Port Cass, node seven, go ahead, who is this, don't hang up, nobody hang up!"),
		L("player", "Node four. Nobody's hanging up. Breathe."),
		L("teo", "Breathing! Okay. Listen. I'm a ship's radio officer. The ships are fine, the ships float. It's the port that's dead. Eleven thousand people and one crane, and we move it by hand."),
		L("teo", "Something funny, though. I took a router apart, a clean one, still in its box, never plugged in. Works perfectly. I plugged it into the old port network for ten seconds. Dead as a fish."),
		L("player", "Dead how?"),
		L("teo", "Wiped. Blank. Like something was sitting in the wires waiting for it. I don't plug things in any more.", _j("c4_wiped", "Something in the wires", "Teo Marques at Port Cass connected an unused router to the dead port network. It was wiped within ten seconds. Whatever did that is still in there, and it isn't Lantern.")),
		L("teo", "But radios I love. Radios, yes. You call, I answer. Any hour. I don't sleep.", {"actions": ["saga:contact:seven"], "sfx": "signal_lock"}),
	], true)
	b._dlg("c4_node_eight", [
		L("wren", "Say something only a person would say."),
		L("player", "...I've eaten beans for eleven days and I dreamed about a lemon."),
		L("wren", "Okay. You're real. This is Dry Lake, node eight. I'm Wren. I'm sixteen. The grown-ups say the box is broken, so it's mine now."),
		L("wren", "It isn't broken. It asks me a question every ninety-five minutes. It says QUORUM and then it waits. I want to answer it so badly. It sounds lonely."),
		L("player", "Not on your own. It needs more than one of us. When we do it, we'll do it together."),
		L("wren", "Promise? People keep saying that about things."),
		L("player", "I promise."),
		L("wren", "Then I'll charge the batteries.", {"actions": ["saga:contact:eight"], "sfx": "signal_lock"}),
	], true)
	b._dlg("c4_node_nine", [
		L("narrator", "The signal flutters like cloth. Behind the voice, dogs."),
		L("sigrid", "Northlight. Node nine. You are passing through an aurora to reach me, so I'll be brief. Who is alive?"),
		L("player", "More than you'd think. We keep a list. I'll read it to you."),
		L("narrator", "It takes four minutes. She doesn't interrupt once."),
		L("sigrid", "Thank you. There are twelve of us here, and we had decided that we were probably the last. We'd divided up the books."),
		L("sigrid", "We track satellites for a living. These sixty-six are flying perfectly. No drift, no faults. That's not a malfunction. That is someone holding their breath."),
		L("sigrid", "When you have your quorum, call me. We'll wake the dogs.", {"actions": ["saga:contact:nine"], "sfx": "signal_lock"}),
	], true)

	b._dlg("c4_charter_vote", [
		L("narrator", "On the fifth night a new voice comes up on the common channel. It says the water at Harbor is poisoned. Two families have left before anyone can say that it isn't true."),
		L("mara", "I want to find whoever that was and throw them in it."),
		L("warden", "The desk has a proposal. Every station registers. You give your name and your node, or you don't transmit. Then a warning is worth something."),
		L("elena", "And who keeps the list? I've been on lists. My answer's no. Open band. Let people talk, and let other people tell them they're wrong."),
		L("leila", "People could die of being wrong."),
		L("elena", "People could die of being quiet. I thought we'd all just learned that."),
		L("narrator", "It's four votes each way, counting the cities. They're waiting for yours."),
		L("player", "", {"choices": [
			{"text": "An open network. Anyone may speak.", "actions": ["decision:charter:open", "trust:elena:8", "trust:mara:4", "trust:warden:-4"], "reply": "Then we'll answer lies the slow way. All right. I can live with it.", "reply_speaker": "warden"},
			{"text": "A guarded network. Every voice gives its name.", "actions": ["decision:charter:guarded", "trust:warden:8", "trust:leila:4", "trust:elena:-4"], "reply": "Put my name first, then. If there's a list, I want to be where I can watch it.", "reply_speaker": "elena"},
		]}),
		L("narrator", "The charter is one page long. Emil reads it aloud, and in Stonebridge someone rings a bell.", {"flag": "c4_charter"}),
	], true)
	b._dlg("c4_end", [
		L("narrator", "Midnight. The common channel is quiet, but it isn't the old quiet. You can hear people being asleep."),
		L("player", "Five nodes. That's a quorum. We could answer it tonight."),
		L("warden", "And say what? You'd be lifting an order. I'd want to know why it was given first. Somebody sat down and decided to do this. They'll have had a reason."),
		L("player", "Meridian. It's their name on the memo. But we searched the annex, there's nothing in it."),
		L("warden", "Hm. My card for the bunker says Level B. So did their memo. 'Do not discuss outside Level B.' Our bunker is one of those. What if there's another?", _j("c4_level_b", "Level B", "The Lantern memo said not to discuss it outside Level B. The civil defence keycard is stamped Level B too, and opens the bunker. Meridian must have had a Level B of its own, somewhere under the annex.")),
		L("narrator", "CHAPTER 4 COMPLETE: THE NETWORK", {"flag": "chapter4_complete", "sfx": "quest_complete", "end": true}),
	])

# ------------------------------------------------------------ Chapter 5

func _chapter5() -> void:
	_mission(5, "c5_01_below", "The Floor Below", "The Meridian annex has a service lift with no floor marked on it.", [
		O("door", "Open the service lift at the Meridian annex (civil defence keycard, relay, microcontroller)", "flag", "c5_door_open", ["saga_door"]),
		O("enter", "Go down to Level B (travel map)", "flag", "visited_level_b"),
	], ["c5_02_bus"] as Array[String], "c5_intro", "c5_arrive", {"xp": {"exploration": 40}})
	_mission(5, "c5_02_bus", "Cold Start", "The emergency generator still turns, but it can't start everything at once. Work out the order.", [
		O("power", "Bring up the archive from the emergency power board", "flag", "c5_power_on", ["saga_bus"]),
	], ["c5_03_night"] as Array[String], "", "c5_awake", {"xp": {"power": 40}})
	_mission(5, "c5_03_night", "Forty-Eight Minutes", "Everything that happened that night is written down somewhere. Put it in order.", [
		O("grey", "Read the Greyfield briefing", "flag", "read_dn_level_b_greyfield", ["dn_level_b_greyfield"]),
		O("clock", "Read the countdown printout", "flag", "read_dn_level_b_clock", ["dn_level_b_clock"]),
		O("order", "Put the night in order on the incident room wall", "flag", "c5_timeline", ["saga_evidence"]),
	], ["c5_04_archive"] as Array[String], "", "c5_ordered", {"xp": {"exploration": 60}})
	_mission(5, "c5_04_archive", "The Source", "The archive has one recording left to play.", [
		O("archive", "Play the last recording at the archive console", "flag", "c5_archive", ["saga_archive"]),
		O("tell", "Decide who should know (The Lantern file)", "flag", "c5_told"),
	], [] as Array[String], "", "", {"xp": {"exploration": 60, "networking": 40}, "items": {"rf_module": 5, "solar_cell": 4, "military_radio_board": 1, "microcontroller": 1, "fuel_can": 2}})

	b._dlg("c5_intro", [
		L("noor", "I've been in that annex four times. There's a lift at the back with a card slot and no floor number. I thought it was broken. Lifts don't usually have card slots, do they?", {"if": {"flag": "met_noor"}}),
		L("player", "A service lift at the back of the annex, with a card slot. I walked straight past it. If it was built like the bunker, a civil defence card might fit.", {"if": {"not_flag": "met_noor"}}),
		L("player", "The card reader will be dead. I'd need the keycard, a relay for the lock and something with a brain to tell it yes."),
	])
	b._dlg("c5_door", [
		L("narrator", "A steel door, a card slot, a dead red eye. Behind the panel the lock's own controller has been wiped as clean as a plate."),
		L("player", "Blank. Just like Teo's router. Something ate this one, too.", {"if": {"flag": "c4_node_seven"}}),
		L("player", "I can bypass it: my own controller in place of the dead one, a relay to throw the bolt, and a card that says Level B."),
		L("narrator", "", {"choices": [
			{"text": "Wire it in and swipe the card.", "if": {"items": {"keycard_bunker": 1, "relay": 1, "microcontroller": 1}}, "show_locked": true, "actions": ["take:relay:1", "take:microcontroller:1", "flag:c5_door_open", "xp:engineering:40"], "reply": "The eye turns green. Somewhere far below, a motor remembers its job."},
			{"text": "Leave it for now.", "end": true},
		]}),
		L("player", "Down it goes. It's on my map now.", {"sfx": "relay_click"}),
	])
	b._dlg("c5_door_again", [
		L("narrator", "The lift waits with its door open. Level B is on your travel map."),
	])
	b._dlg("c5_arrive", [
		L("narrator", "The doors open on the dark and the smell of old coffee. Your torch finds a corridor of glass rooms, chairs pushed back, a cardigan over one of them."),
		L("player", "They left in a hurry. But they left tidy. Nobody ran."),
		L("player", "There's a generator ticking over somewhere. It's been waiting to be asked."),
	])
	b._dlg("c5_awake", [
		L("narrator", "Fans, then pumps, then a rising chord as eight racks of machines wake up. The lights come on one after another down the corridor, as if someone is walking towards you."),
		L("player", "There's an incident room. A whole wall of it, all cards and string. They were trying to work out what was happening while it happened."),
		L("player", "I have most of these pieces already. I've been picking them up all over the city."),
	])
	b._dlg("c5_ordered", [
		L("player", "Look at the order. The satellites came up first. Then the push. Then the breakers, by remote control. The power failed last of all."),
		L("player", "And then at four o'clock, when the thing they were all afraid of finally went off... nothing. There was nothing left connected for it to reach."),
		L("player", "Forty-eight minutes. Someone switched off the world with forty-eight minutes to spare."),
		L("narrator", "At the end of the corridor, the archive console has started to blink.", _j("c5_order", "The night, in order", "Greyfield is found, four days before. 03:11:57 Lantern comes up on 104.3. 03:12:00 the nodes take the push. 03:12:02 key 7312 opens the breakers. 03:12:40 the mains fail. 04:00:00 Greyfield goes off, and reaches nothing.")),
	])
	b._dlg("c5_truth", [
		L("narrator", "One file. Recorded at 03:09 on the night. A woman at a desk, a clock behind her. She looks as if she hasn't slept in four days, because she hasn't."),
		L("halden", "My name is Ruth Halden. I'm the director of Project Lantern. In three minutes I'm going to do something unforgivable, and I'd like to explain it while I still sound reasonable."),
		L("halden", "There is a fault called Greyfield in nearly every machine that talks to another machine. At four o'clock it will erase them. Dams. Reactors. Ventilators. We think forty million people in the first week."),
		L("halden", "It can only spread and fire through a connection. So I'm going to remove the connections. All of them. Lantern will cut every link on Earth and hold it cut."),
		L("halden", "People will die of that, too. Fewer. I've done the sum eleven times. I want whoever is watching this to know that I did it eleven times."),
		L("player", "It wasn't an attack. It was a tourniquet."),
		L("halden", "It's meant to last nine hours. After that the nine nodes agree together, and Lantern lets go. I wouldn't let one person hold that. Not even me. Especially not me."),
		L("narrator", "She looks at the clock. She reaches for something out of frame, and then turns back, as if she's thought of one more thing."),
		L("halden", "They'll be frightened. Someone should talk to them. I hope that somebody remembers to talk to them."),
		L("narrator", "The recording ends at 03:11."),
		L("player", "But the nodes couldn't agree. She'd cut them off from each other. And their orders said never to answer the carrier."),
		L("player", "Nine hours. It's been weeks. Everybody did exactly as they were told.", {"flag": "c5_archive", "journal": {"id": "c5_truth", "title": "Why the lights went out", "body": "Greyfield, a self-copying fault, would have erased the world's controllers at 04:00. Ruth Halden ordered Lantern to cut every link first, for nine hours. Nine nodes were to release it together. But the cut left them unable to reach each other, and their standing orders told them not to answer 104.3.", "kind": "clue"}}),
		L("narrator", "Under the file is one more line, newer than the rest. It was added yesterday."),
		L("radio", "NODE ONE: LAMP LIT."),
		L("player", "Yesterday. She's still out there."),
	])
	b._dlg("c5_tell", [
		L("narrator", "You're home. The common channel is open in front of you, with five cities and a thousand kitchens at the other end of it. You could say it right now."),
		L("player", "Someone chose this. She may have saved forty million people. The ones she didn't save had names, and their families are listening."),
		L("bill", "You've gone quiet, love. It's bad, isn't it?"),
		L("player", "", {"choices": [
			{"text": "Tell everyone, all of it, tonight.", "if": {"undecided": "truth"}, "actions": ["decision:truth:everyone", "trust:mara:8", "trust:elena:6", "trust:bill:5", "trust:warden:-5"], "goto": "all"},
			{"text": "Tell the council first, and let them choose how to say it.", "if": {"undecided": "truth"}, "actions": ["decision:truth:council", "trust:warden:8", "trust:leila:6", "trust:mara:-3"], "goto": "few"},
			{"text": "Go on.", "if": {"decided": "truth"}, "goto": "after"},
		]}),
		{"label": "all"},
		L("narrator", "You play the recording from beginning to end. Afterwards nobody speaks for eleven minutes. You count."),
		L("elena", "My brother was on a ventilator. ...Play it again."),
		L("mara", "I've hated that voice on the radio every night since it started. And it was only ever asking us to come and turn it off.", {"goto": "after"}),
		{"label": "few"},
		L("narrator", "Six people hear it, on a channel with the others switched off. It's the first time you've ever switched the others off."),
		L("leila", "Eleven times. I've done that sum. Not that big. But I've done it, at three in the morning, with two beds and three patients. God help her."),
		L("warden", "We'll tell them. In the right words, in daylight. I'll write it. I'm tired of being good at that.", {"goto": "after"}),
		{"label": "after"},
		L("mara", "Lamp lit, it said. There's a light out past the pier. I've seen it from the harbour wall every clear night for years. I thought it was a buoy."),
		L("player", "Due east?"),
		L("mara", "Due east."),
		L("narrator", "CHAPTER 5 COMPLETE: THE SOURCE", {"flag": "chapter5_complete", "actions": ["flag:c5_told"], "sfx": "quest_complete", "end": true}),
	], true)

# ------------------------------------------------------------ Chapter 6

func _chapter6() -> void:
	_mission(6, "c6_01_passage", "Due East", "Node one is a weather platform out at sea. Bring something that can speak to Lantern, and find a way across.", [
		O("research", "Research Advanced Communication Stations", "research", "advanced_stations", ["research_station"]),
		O("build", "Build the Lantern uplink at the electronics bench", "build", "lantern_uplink", ["electronics_bench"]),
		O("boat", "Ask Mara for the boat (The Lantern file; needs 2 fuel cans)", "flag", "c6_passage"),
	], ["c6_02_node_one"] as Array[String], "c6_intro", "", {"xp": {"engineering": 60}})
	_mission(6, "c6_02_node_one", "Lamp Lit", "Somebody has kept a light burning out there for a long time.", [
		O("cross", "Cross to node one (travel map)", "flag", "visited_platform"),
		O("meet", "Speak to whoever keeps the lamp", "flag", "c6_met_halden", ["npc_halden"]),
		O("fit", "Fit your uplink to node one's rack", "flag", "c6_uplink_fitted", ["saga_uplink"]),
	], ["c6_03_rollcall"] as Array[String], "", "c6_fitted", {"xp": {"rf": 50}})
	_mission(6, "c6_03_rollcall", "Roll Call", "Lantern will only believe a quorum. Call the nodes together, then give it the key that lets go.", [
		O("roll", "Call the roll from the uplink rack", "flag", "c6_rollcall", ["saga_uplink"]),
		O("key", "Find the release key (uplink rack)", "flag", "c6_key", ["saga_uplink"]),
	], ["c6_04_last"] as Array[String], "", "c6_key_ok", {"xp": {"rf": 50, "networking": 50}})
	_mission(6, "c6_04_last", "Last Transmission", "It's listening. It will do what the nodes ask, once.", [
		O("choose", "Decide what to ask of it (uplink rack)", "flag", "c6_chosen", ["saga_uplink"]),
		O("send", "Hold the uplink on Lantern through a pass until the message is sent", "flag", "c6_sent", ["saga_uplink"]),
	], [] as Array[String], "", "c6_last", {"xp": {"rf": 100, "networking": 100}})

	b._dlg("c6_intro", [
		L("player", "We know what it is. We know why. And we have enough nodes to be heard. All that's missing is a way to say it."),
		L("ines", "Lantern only takes orders on its own uplink. If node one is still standing, there'll be an antenna there. But thirty days of salt air? Bring your own transmitter.", {"if": {"flag": "chapter2_complete"}}),
		L("player", "A controller, a radio that can hop with it, a power stage. I've built every one of those pieces before. Just never on one board."),
		L("player", "And after that, a boat.", _j("c6_plan", "Due east", "Research Advanced Communication Stations, build the Lantern uplink, then ask Mara for the boat to node one. Every node that joins gives us more to ask for: five are enough for most things, but only all nine could take the keys together. I can keep calling cities from the workshop.", "note")),
	])
	b._dlg("c6_boat", [
		L("mara", "The Margaret-Ann hasn't been past the breakwater since the night. She'll do it. She's just thirsty."),
		L("player", "Two cans?"),
		L("mara", "Two cans there and back. I'll take you myself. I want to see who's been leaving that light on."),
		L("mara", "", {"choices": [
			{"text": "Hand over two fuel cans.", "if": {"item": ["fuel_can", 2]}, "show_locked": true, "actions": ["take:fuel_can:2", "flag:c6_passage", "trust:mara:5"], "reply": "Then we go whenever you say. The tide doesn't mind waiting for this one."},
			{"text": "Not yet.", "end": true, "reply": "I'll keep her warm. Elena trades fuel, and there's the depot at the Cannery."},
		]}),
		L("narrator", "Node one is on your travel map. Mara will take you across, and back, as often as you need.", {"sfx": "quest_complete"}),
	], true)
	b._dlg("c6_halden", [
		L("narrator", "She's smaller than on the recording. She has a mug in each hand, as if she'd heard the boat and put the kettle on."),
		L("halden", "You'll be from node four. I heard you call Rivermouth. I'm afraid I cried a bit. Do you take sugar? There isn't any."),
		L("player", "Dr. Halden. You could hear us, all this time?"),
		L("halden", "I can hear everyone. I can't transmit. I burned the exciter out on the second day, trying to tell them that they could answer. It was the only one."),
		L("halden", "So I've kept the lamp lit. It isn't much of a signal. One bit. But I thought, if someone comes who knows what it is, they'll see that there's a person here."),
		L("player", "", {"choices": [
			{"text": "\"People died in the dark.\"", "actions": ["decision:halden:blame"], "goto": "blame"},
			{"text": "\"You were trying to save them.\"", "actions": ["decision:halden:forgive"], "goto": "forgive"},
			{"text": "\"I don't know what to say to you.\"", "actions": ["decision:halden:unsure"], "goto": "unsure"},
		]}),
		{"label": "blame"},
		L("halden", "Yes. I hear the names read out, at night. There's a man on your side who reads them. I write them down. I have most of them, I think.", {"goto": "on"}),
		{"label": "forgive"},
		L("halden", "I was. I'd be careful with that, though. I've had a long time to notice how much it sounds like an excuse.", {"goto": "on"}),
		{"label": "unsure"},
		L("halden", "No. I've been practising my side of this for weeks, and I don't either.", {"goto": "on"}),
		{"label": "on"},
		L("halden", "I got the sum right. I got the people wrong. I assumed somebody would call. I never imagined that everyone would do as they were told."),
		L("player", "They're calling now. I've brought a transmitter."),
		L("halden", "...Have you really?"),
		L("halden", "The rack's by the window. When it's in, node one will answer with the rest of you. I've been waiting to say 'present' for such a long time.", {"flag": "c6_met_halden", "actions": ["saga:join_one"]}),
	])
	b._dlg("c6_halden_talk", [
		L("halden", "The rack is by the window. Mind the cable, it bites."),
		L("halden", "It'll want a roll call first, then the key. Not the one it's been reading out. That's the one that locked it. I made the other so that I'd never forget it, and nobody would ever guess it was so simple."),
	])
	b._dlg("c6_halden_advice", [
		L("player", "What would you ask it for?"),
		L("halden", "I don't get a vote. I had mine."),
		L("halden", "I'll tell you what's true, though. Greyfield is still in the old wires. If you open everything at once, some of it will bite. If you switch Lantern off, there's no doing this again. If you leave it, people go on in the dark. And if all nine of you hold it together, it'll be slow, and you'll argue about it for the rest of your lives."),
		L("player", "That last one sounds like a recommendation."),
		L("halden", "It sounds like people. I left them out last time."),
	])
	b._dlg("c6_halden_after", [
		L("halden", "I slept. Nine hours, straight through. It seemed about right."),
		L("halden", "The lamp? Oh, I've left it on. The pilots used to like it."),
	])
	b._dlg("c6_uplink_fit", [
		L("narrator", "You slide out a scorched metal box and slide in your own. The screws even fit."),
		L("halden", "I wrote four hundred pages of specification for that slot. You did it with a mosfet out of a car.", {"if": {"flag": "c6_met_halden"}}),
		L("player", "Power on. Antenna's good. It's up there. It's listening.", {"actions": ["take:lantern_uplink:1", "xp:engineering:40"], "flag": "c6_uplink_fitted", "sfx": "power_on"}),
	])
	b._dlg("c6_fitted", [
		L("halden", "It dips every ninety-five minutes and listens for four tenths of a second. That's all the ear it has left. When it hears a quorum, it will open up properly."),
		L("player", "Then let's call the roll."),
	])
	b._dlg("c6_roll", [
		L("narrator", "You take the microphone. Your hand is quite steady, which surprises you."),
		L("player", "All nodes, all nodes. This is node four at node one. Please say if you're there."),
		L("ines", "Node five. Rivermouth. Of course I'm here."),
		L("emil", "Node two, Stonebridge! Forgive the bells, I couldn't stop them.", {"if": {"flag": "c4_node_two"}}),
		L("june", "Node three, Saltmarsh. All 2,207 of us.", {"if": {"flag": "c4_node_three"}}),
		L("aldous", "Highmoor, node six. A clear night, and excellent visibility.", {"if": {"flag": "c4_node_six"}}),
		L("teo", "Port Cass seven here here here!", {"if": {"flag": "c4_node_seven"}}),
		L("wren", "Eight. Dry Lake. You said together, and you meant it.", {"if": {"flag": "c4_node_eight"}}),
		L("sigrid", "Nine. Northlight. The dogs are awake.", {"if": {"flag": "c4_node_nine"}}),
		L("mara", "Node four. That's us, isn't it? Harbor's here. Everyone is. We're all standing round one radio like it's Christmas."),
		L("narrator", "Dr. Halden takes the microphone in both hands."),
		L("halden", "Node one. Present."),
		L("narrator", "On 104.3 the count stops. Seven, three, one... and nothing. For the first time since the lights went out, the carrier is silent.", {"sfx": "power_off"}),
		L("lantern", "QUORUM HEARD. HELLO. IT HAS BEEN A LONG TIME. GIVE RELEASE KEY.", {"flag": "c6_rollcall", "actions": ["open:lantern"]}),
	], true)
	b._dlg("c6_key_ok", [
		L("lantern", "RELEASE KEY ACCEPTED. STATE YOUR WISH IN PLAIN WORDS. I WILL DO AS THE NODES ASK."),
		L("player", "Two one three seven. The same way out as in. You just have to walk it backwards."),
		L("halden", "I did say it was simple."),
		L("player", "It'll do what we ask. Once. So we'd better know what we want.", _j("c6_choice", "What to ask", "Lantern is listening. ALL CLEAR lifts the silence everywhere at once. OPEN TO THE NINE shares the keys, but needs all nine nodes. STAND DOWN switches Lantern off for good. KEEP HOLDING waits until Greyfield is certainly dead. If a city is missing, I can still go home and call it.", "note")),
	])
	b._dlg("c6_last", [
		L("narrator", "The bar fills. The dish, the platform, the little lit window: for one second everything on the sea seems to be holding still."),
		L("lantern", "RECEIVED. ALL CLEAR. I AM LETTING GO NOW. PLEASE LOOK AFTER EACH OTHER.", {"if": {"flag": "ending_dawn"}}),
		L("lantern", "RECEIVED. NINE KEYS TO NINE HANDS. I WILL OPEN WHAT YOU OPEN AND CLOSE WHAT YOU CLOSE. THANK YOU FOR ALL COMING.", {"if": {"flag": "ending_nine"}}),
		L("lantern", "RECEIVED. STANDING DOWN. I WAS GLAD TO BE OF USE. GOODNIGHT.", {"if": {"flag": "ending_empty"}}),
		L("lantern", "RECEIVED. HOLDING. IT IS EASIER NOW THAT SOMEONE IS THERE.", {"if": {"flag": "ending_watch"}}),
		L("narrator", "Nobody on the channel says anything. Then somebody laughs, one of the children at the Railyard, and that sets everybody off."),
		L("player", "This is node four. Thank you, everyone. ...Is anyone still there?"),
		L("mara", "Harbor-1. Still here. We're all still here."),
		L("narrator", "CHAPTER 6 COMPLETE: LAST TRANSMISSION", {"flag": "chapter6_complete", "sfx": "quest_complete", "end": true}),
	], true)

# ------------------------------------------------------------ side stories

func _side() -> void:
	b._side_mission("s11_night_tapes", "Night Tapes", "All over the city, machines were recording at twelve minutes past three. Six of those tapes can still be played.", "", [
		O("t1", "Maple Row: an answering machine", "flag", "c3_tape_maple", ["saga_tape_maple"]),
		O("t2", "St. Agnes Hospital: a ward dictaphone", "flag", "c3_tape_agnes", ["saga_tape_agnes"]),
		O("t3", "Kestrel Ridge Relay: the site recorder", "flag", "c3_tape_ridge", ["saga_tape_ridge"]),
		O("t4", "Civil Defence Bunker: the desk log", "flag", "c3_tape_desk", ["saga_tape_desk"]),
		O("t5", "Cinder Hill: the control room reel", "flag", "c3_tape_hill", ["saga_tape_hill"]),
		O("t6", "Under the Meridian annex: a voicemail terminal", "flag", "c3_tape_level", ["saga_tape_level"]),
	], {"xp": {"exploration": 80, "communication": 40}, "items": {"li_battery_pack": 1}})
	b._side_mission("s12_the_other_varga", "The Other Varga", "Tomas had a sister who went east years ago. There's a Varga at Rivermouth.", "tomas", [
		O("ask", "Ask Ines about Tomas (The Lantern file, Call Rivermouth)", "flag", "s12_asked_ines"),
		O("tell", "Tell Tomas what she said", "flag", "s12_done", ["npc_tomas"]),
	], {"xp": {"communication": 50}, "items": {"mechanical_parts": 3, "transformer": 1}})
	b._side_mission("s13_arjun", "Radio Watch", "The Railyard's radio operator left to follow the carrier, and didn't come back. Elena still keeps his chair empty.", "elena", [
		O("find", "Find Arjun", "flag", "dlg_arjun_intro", ["npc_arjun"]),
		O("tell", "Tell Elena", "flag", "s13_told_elena", ["npc_elena"]),
	], {"xp": {"exploration": 50, "communication": 30}, "items": {"fuel_can": 2}})

	b._dlg("s12_start", [
		L("tomas", "That operator you talk to in the east. What did you say the name was?"),
		L("player", "Ines. Ines Varga. ...Oh."),
		L("tomas", "It's a common enough name."),
		L("narrator", "He goes on wiping a spanner that is already clean."),
		L("tomas", "My sister went out to the river valleys. Nine years ago. We'd had an argument about an engine. If you happen to be talking. You could ask if she's ever stripped a Perkins diesel with a butter knife.", {"actions": ["start_mission:s12_the_other_varga"]}),
	])
	b._dlg("s12_ines", [
		L("ines", "Rivermouth. Go ahead, node four."),
		L("player", "Odd question. Have you ever stripped a Perkins diesel with a butter knife?"),
		L("narrator", "Silence. You check that the link is still up. It is."),
		L("ines", "It was a palette knife. And the timing was fine. It was HIS timing that was wrong."),
		L("ines", "Tomas is alive? You're looking at him? Is he eating? He's thin when he doesn't eat. Tell him... no. Tell him he was wrong about the engine. He'll know what it means.", {"flag": "s12_asked_ines"}),
	], true)
	b._dlg("s12_tell", [
		L("player", "She says it was a palette knife. And that you were wrong about the engine."),
		L("tomas", "I was. I've known it for nine years. I drove one with her timing the week after she left. Ran like a watch."),
		L("narrator", "He puts the spanner down very carefully."),
		L("tomas", "There's a road east, along the river. A man could walk it. When there's time. Thank you.", {"flag": "s12_done", "actions": ["trust:tomas:15", "trust:ines:10"]}),
	])
	b._dlg("s13_start", [
		L("elena", "You said you've been out listening on the hills. So was Arjun, before he left. My radio man. He said the carrier was coming from the sea and he was going to go and ask it to stop."),
		L("elena", "He took a compass and the good thermos. I've kept his chair. The others think that's soft."),
		L("player", "I'll look for him."),
		L("elena", "I didn't ask you to. ...But if you do.", {"actions": ["start_mission:s13_arjun"]}),
	])
	b._dlg("s13_tell", [
		L("player", "Arjun's alive. He's out on the platform. He sank his boat getting there, and he's sick of fish."),
		L("narrator", "Elena sits down on the step of the carriage. For a while she just nods."),
		L("elena", "Did he have the thermos?"),
		L("player", "He says it saved his life. He wouldn't say how."),
		L("elena", "Idiot. I'm going to be so angry with him. Tell Mara there's a seat needed on that boat.", {"flag": "s13_told_elena", "actions": ["trust:elena:15"]}),
	])
	b._dlg("arjun_intro", [
		L("arjun", "A person! A new person! Ruth, there's a person!"),
		L("arjun", "Arjun Nair, Railyard Camp, radio watch. Extremely absent. I followed the carrier out here to give it a piece of my mind. Turned out it's strongest everywhere. I'd rowed for nine hours by then."),
		L("player", "Elena's people think you're dead."),
		L("arjun", "Oh no. Has she been keeping my chair? She has, hasn't she? Tell her I'm all right. Tell her I've still got the thermos. Don't tell her about the boat."),
	])
	b._dlg("arjun_talk", [
		L("arjun", "I do the listening at night, so that Ruth can sleep. She doesn't, but it's the thought."),
		L("arjun", "You know the best thing I've heard? Two operators in different cities, about a week ago, arguing over how to make soup. I nearly cried.", {"if": {"flag": "c4_first_contact"}}),
		L("arjun", "A seat home, she said? With words like 'idiot' in it? That's practically a hug.", {"if": {"flag": "s13_told_elena"}}),
	])
	b._dlg("c3_rivermouth_chat", [
		L("ines", "Rivermouth. All quiet. The parcel went off this morning with the boat."),
		L("ines", "It's strange, isn't it? A month of nothing, and now I get annoyed when you're late.", {"if": {"not_flag": "chapter4_complete"}}),
		L("ines", "I counted eleven stations on the common channel last night. Eleven! I had to ask someone to stop singing.", {"if": {"flag": "chapter4_complete"}}),
	], true)
