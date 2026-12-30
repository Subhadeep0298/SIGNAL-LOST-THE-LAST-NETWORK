## Radio bands, receiver filters and the transmitters on the air beyond the
## Chapter 1 stations: other survivors, interference and the sources of the
## signal hunts. Pure data, read by RfManager.
class_name RfSources
extends RefCounted

## FM keeps the original receiver behaviour exactly (fixed 25 kHz filter,
## the Chapter 1 detuning rule). VHF and UHF use the filter model.
const BANDS := {
	"fm": {"name": "FM broadcast", "short": "FM", "min": 88.0, "max": 108.0, "step": 0.1, "legacy": true},
	"vhf": {"name": "VHF 136 to 174 MHz", "short": "VHF", "min": 136.0, "max": 174.0, "step": 0.005},
	"uhf": {"name": "UHF 400 to 470 MHz", "short": "UHF", "min": 400.0, "max": 470.0, "step": 0.005},
}
const BAND_ORDER := ["fm", "vhf", "uhf"]

## Receiver filter widths. A narrower filter lets in less noise and fewer
## neighbours, but cuts off part of a signal wider than itself.
const FILTERS := {
	"narrow": {"name": "Narrow 12.5 kHz", "short": "Narrow", "hz": 12500.0},
	"standard": {"name": "Standard 25 kHz", "short": "25 kHz", "hz": 25000.0},
	"wide": {"name": "Wide 200 kHz", "short": "Wide", "hz": 200000.0},
}
const FILTER_ORDER := ["narrow", "standard", "wide"]

## Spectrum display spans in MHz; 0 means the whole band. The finest needs
## the spectrum analyzer in the electronics lab.
const SPANS := [0.0, 2.0, 0.2]

## What each kind of transmission needs before it can be identified from a
## recording (signal to noise and interference, dB).
const MODES := {
	"voice": {"name": "Voice (FM)", "identify_db": 8.0},
	"morse": {"name": "Morse code", "identify_db": 4.0},
	"data": {"name": "Digital data bursts", "identify_db": 10.0},
	"beacon": {"name": "Tone beacon", "identify_db": 4.0},
	"noise": {"name": "Broadband noise", "identify_db": 3.0},
}

## Transmitters. pos is on the 2000 m city map. "active_if" is a condition
## (see Cond); "off_flag" switches a source off for good once set.
## Hunt sources also have a district, a site inside it, what you find there
## and the rewards.
const SOURCES := {
	# ---- Survivors and services on VHF (not hunts)
	"harbor_marine": {"name": "Harbor marine radio", "ident": "Harbor Settlement, marine channel 16",
		"band": "vhf", "freq": 156.8, "bw": 12500.0, "mode": "voice", "power_w": 25.0, "height": 14.0, "gain": 3.0,
		"pos": Vector2(1700, 380), "active_if": {"flag": "heard_harbor"},
		"text": "Harbor-1 on channel sixteen, listening watch. Fishing boats, check in on the hour. Anyone ashore with a working set, we're here.  ",
		"about": "The Harbor's marine set also listens on channel 16, the international calling and distress channel."},
	"railyard_net": {"name": "Railway radio net", "ident": "Railyard Camp signal box",
		"band": "vhf", "freq": 145.5, "bw": 12500.0, "mode": "voice", "power_w": 5.0, "height": 9.0, "gain": 2.0,
		"pos": Vector2(1330, 1650), "active_if": {"flag": "railyard_radio_fixed"},
		"text": "Signal box to all gangs. Water run leaves at six, diesel at the north siding is for the generator only. Box out.  ",
		"about": "The old railway set you repaired for Elena's camp, now running their daily net."},
	"substation_corona": {"name": "Broadband hiss", "ident": "Arcing insulators at Eastside Substation",
		"band": "vhf", "freq": 150.0, "bw": 30000000.0, "mode": "noise", "power_w": 0.02, "height": 12.0, "gain": 0.0,
		"pos": Vector2(1235, 1045), "off_flag": "restored_substation",
		"about": "Cracked insulators arcing in the wet. It hisses across the whole VHF band, but only close to the substation."},
	"weather_beacon": {"name": "Morse beacon", "ident": "Kestrel Ridge weather beacon",
		"band": "uhf", "freq": 432.4, "bw": 500.0, "mode": "morse", "power_w": 1.0, "height": 20.0, "gain": 2.0,
		"pos": Vector2(985, 760),
		"text": "VVV VVV DE KRIDGE WX  T 14 C  W 220 18 KT  P 1002  AR  ",
		"about": "An automatic weather beacon on the ridge relay mast, still running on its solar panel. It sends the weather in Morse every minute."},
	"community_fm": {"name": "Community radio", "ident": "Your own station, from the workshop",
		"band": "fm", "freq": 97.9, "bw": 12500.0, "mode": "voice", "power_w": 15.0, "height": 18.0, "gain": 3.0,
		"pos": Vector2(420, 1520), "active_if": {"flag": "restored_broadcast"},
		"text": "This is community radio from the workshop. Water run at the Railyard at six. The Maple Row shelter is open and has lights. If you are hearing this, you are not alone. Names of the missing follow...  ",
		"about": "The station you set up at the workshop, read on a loop through the tower."},
	"key_fob": {"name": "Stuck transmitter", "ident": "A car remote with a stuck button",
		"band": "uhf", "freq": 433.93, "bw": 10000.0, "mode": "data", "power_w": 0.002, "height": 1.0, "gain": -5.0,
		"pos": Vector2(470, 1495),
		"text": "1010 1010 1010 1010 1010 1010  ",
		"about": "Somewhere on your street a car remote has been transmitting non-stop since the blackout. It sits 10 kHz above 433.92 and leaks into a standard filter."},
	# ---- Signal hunts
	"fm_voice": {"name": "Unidentified voice", "ident": "Mina's broadcast from Maple Row",
		"band": "fm", "freq": 106.7, "bw": 12500.0, "mode": "voice", "power_w": 0.4, "height": 7.0, "gain": 0.0,
		"pos": Vector2(470, 1745), "active_if": {"mission_active": "s08_hunt_voice"}, "off_flag": "rf_found_fm_voice",
		"hunt": true, "district": "residential", "site": Vector3(10, 0, -11),
		"text": "...this is Mina on Maple Row... if you can hear me, my mum is Priya Shah, she went to the hospital on the first night... we have water... we're going to the trains... I'll read the names again...  ",
		"about": "A girl's voice on a tiny FM transmitter, reading the names of people her family is looking for. It's a recording on a loop.",
		"site_name": "Transmitter on a garden table",
		"find_title": "Mina's transmitter",
		"find_body": "A toy FM transmitter taped to a car battery on a garden table under the washing line, a phone playing the same recording on a loop. Pinned beside it: 'If you found this, we went to the Railyard camp. Mina, Priya, Dev.' I switched it off to save the battery and took the note for Elena.",
		"reward": {"items": {"rf_connector": 2, "speaker": 1}, "xp": {"communication": 40, "exploration": 20}}},
	"vhf_hash": {"name": "Wideband hash", "ident": "A runaway inverter at Cannery Industrial Estate",
		"band": "vhf", "freq": 145.0, "bw": 8000000.0, "mode": "noise", "power_w": 25.0, "height": 6.0, "gain": 0.0,
		"pos": Vector2(1590, 1240), "active_if": {"mission_active": "s09_hunt_hash"}, "off_flag": "rf_found_vhf_hash",
		"hunt": true, "district": "industrial", "site": Vector3(8, 0, -14),
		"about": "Rasping noise across most of the two-metre band, strongest towards the east. Something electrical, not a transmitter.",
		"site_name": "Humming inverter cabinet",
		"find_title": "The runaway inverter",
		"find_body": "A solar inverter in the cannery yard, its filter capacitors blown, still switching hard on a bank of panels with nothing to feed. Every switching edge sprays noise across two metres. I opened the isolator. The band went quiet.",
		"reward": {"items": {"capacitor_electrolytic": 2, "mosfet": 1, "copper_wire": 3}, "xp": {"engineering": 30, "communication": 30}}},
	"uhf_bursts": {"name": "Data bursts", "ident": "Meridian Research Annex telemetry station",
		"band": "uhf", "freq": 433.92, "bw": 10000.0, "mode": "data", "power_w": 10.0, "height": 22.0, "gain": 3.0,
		"pos": Vector2(1060, 345), "active_if": {"any": [{"mission_active": "s10_hunt_bursts"}, {"mission_done": "s10_hunt_bursts"}]}, "off_flag": "",
		"hunt": true, "district": "research_lab", "site": Vector3(12, 0, -12),
		"text": "MRA-WX 0312 BATT 12.9 SOL 4.1  SYNC 7-3-1-2  ACK?  MRA-WX 0312 SYNC 7-3-1-2  ACK?  ",
		"about": "Short packets every few seconds. The decoder shows a station name, battery and solar readings, and the same four numbers the carrier counts: 7, 3, 1, 2.",
		"site_name": "Telemetry box on the antenna mast",
		"find_title": "The annex telemetry station",
		"find_body": "A weatherproof box at the foot of the antenna farm, solar powered, sending a status packet every few seconds. The packets end with SYNC 7-3-1-2 ACK?, as if waiting for an answer. The same four numbers the carrier counts. I copied its firmware log onto a scrap board and left it running.",
		"reward": {"items": {"microcontroller": 1, "solar_cell": 2, "rf_module": 1}, "xp": {"communication": 60}},
		"find_flag": "telemetry_numbers"},
	# ---- Chapter 3: one repeater on Cinder Hill, heard on three bands
	"ghost_fm": {"name": "Ghost of the carrier", "ident": "An echo of 104.3 (FM copy)",
		"band": "fm", "freq": 107.3, "bw": 12500.0, "mode": "morse", "power_w": 60.0, "height": 40.0, "gain": 6.0,
		"pos": Vector2(250, 250), "active_if": {"flag": "c3_started"}, "off_flag": "c6_sent",
		"text": "7 . 3 . 1 . 2     7 . 3 . 1 . 2     (late by 0.25 s)     7 . 3 . 1 . 2  ",
		"about": "The carrier's count, exactly, a quarter of a second late."},
	"ghost_vhf": {"name": "Ghost of the carrier", "ident": "An echo of 104.3 (VHF copy)",
		"band": "vhf", "freq": 152.65, "bw": 12500.0, "mode": "morse", "power_w": 60.0, "height": 40.0, "gain": 6.0,
		"pos": Vector2(250, 250), "active_if": {"flag": "c3_started"}, "off_flag": "c6_sent",
		"text": "7 . 3 . 1 . 2     7 . 3 . 1 . 2     (late by 0.25 s)     7 . 3 . 1 . 2  ",
		"about": "The same count on VHF, late by the same quarter of a second as the FM copy."},
	"ghost_uhf": {"name": "Ghost of the carrier", "ident": "Cinder Hill repeater (UHF copy)",
		"band": "uhf", "freq": 468.1, "bw": 12500.0, "mode": "morse", "power_w": 60.0, "height": 40.0, "gain": 9.0,
		"pos": Vector2(250, 250), "active_if": {"flag": "c3_started"}, "off_flag": "c6_sent",
		"hunt": true, "district": "earth_station", "site": Vector3(-6, 0, -12),
		"text": "7 . 3 . 1 . 2     7 . 3 . 1 . 2     (late by 0.25 s)     7 . 3 . 1 . 2  ",
		"about": "The strongest of the three copies. It has a direction, which the carrier never did.",
		"site_name": "Repeater rack",
		"find_title": "The echo on Cinder Hill",
		"find_body": "A rack beside the control hut, warm to the touch. Its label says TEST LOOP: REPEAT DOWNLINK ON GROUND BANDS. Somebody switched it on and walked away, and it has read the sky aloud to an empty hillside ever since. The input cable runs to the big dish. The dish is pointing up, and it is moving.",
		"reward": {"items": {"rf_connector": 2, "capacitor_ceramic": 2, "resistor_220": 1, "resistor_10k": 1}, "xp": {"communication": 40}}},
	# ---- After the ending: what 104.3 carries once the carrier has gone
	"after_dawn": {"name": "Voices on 104.3", "ident": "Everybody, all at once",
		"band": "fm", "freq": 104.3, "bw": 12500.0, "mode": "voice", "power_w": 60.0, "height": 60.0, "gain": 6.0,
		"pos": Vector2(985, 760), "active_if": {"flag": "ending_dawn"},
		"text": "...is this thing on? Hello? ...my number's the same as it always was... Gran, it's me... traffic is light on the ring road, because nobody remembers how to drive... hello? hello!  ",
		"about": "Where the carrier used to count, there's a crowd. Nobody is in charge of it."},
	"after_nine": {"name": "Voices on 104.3", "ident": "The nine nodes, taking turns",
		"band": "fm", "freq": 104.3, "bw": 12500.0, "mode": "voice", "power_w": 60.0, "height": 60.0, "gain": 6.0,
		"pos": Vector2(985, 760), "active_if": {"flag": "ending_nine"},
		"text": "Seven, three, one, two. Good evening. This is node eight, Dry Lake, and I'm Wren. Tonight's lines: Stonebridge to Saltmarsh is open. The weather, from Aldous. Then it's over to Port Cass...  ",
		"about": "The nine nodes share the frequency, a different city each night."},
	"after_empty": {"name": "Voice on 104.3", "ident": "Your own city, by its own radios",
		"band": "fm", "freq": 104.3, "bw": 12500.0, "mode": "voice", "power_w": 60.0, "height": 60.0, "gain": 6.0,
		"pos": Vector2(985, 760), "active_if": {"flag": "ending_empty"},
		"text": "...this is Harbor-1, borrowing the old frequency, since nobody else is using it. The third one came down over the sea tonight. Green, then gold. The children cheered. Goodnight, all stations...  ",
		"about": "Mara reads the evening log here now. She says it seemed a shame to leave it quiet."},
}

static func source(id: String) -> Dictionary:
	return SOURCES.get(id, {})

static func band(id: String) -> Dictionary:
	return BANDS.get(id, BANDS["fm"])

static func hunts() -> Array:
	var out: Array = []
	for id in SOURCES.keys():
		if SOURCES[id].get("hunt", false):
			out.append(id)
	return out

## Which band a frequency falls in, or "".
static func band_of(f: float) -> String:
	for b in BAND_ORDER:
		if f >= float(BANDS[b]["min"]) - 0.0001 and f <= float(BANDS[b]["max"]) + 0.0001:
			return b
	return ""

## A frequency as shown on the dial: one decimal on FM, kHz steps above.
static func _fmt(f: float) -> String:
	return ("%.1f" % f) if f < 110.0 else ("%.3f" % f)
