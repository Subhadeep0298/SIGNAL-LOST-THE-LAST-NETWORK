## Chapters 3 to 6: DEAD FREQUENCIES, THE NETWORK, THE SOURCE and LAST
## TRANSMISSION. Story (story.gd) keeps Chapter 2; this picks up when it is
## complete and carries the game to one of four endings.
##
## Every chapter is a chain of missions whose objectives are flags, builds
## and research. All state lives in flags, decisions, missions and
## GameState.world, which every save already keeps, so older saves load with
## Chapter 3 waiting to be started.
class_name Saga
extends RefCounted

const CHAPTERS := {
	3: {"title": "DEAD FREQUENCIES", "first": "c3_01_ghosts", "last_dialogue": "c3_downlink",
		"missions": ["c3_01_ghosts", "c3_02_crossing", "c3_03_station", "c3_04_pass"],
		"pitch": "The carrier's numbers have turned up on two more bands. Same count, same rhythm, but a fraction of a second late. Something on the ground is repeating them."},
	4: {"title": "THE NETWORK", "first": "c4_01_table", "last_dialogue": "c4_end",
		"missions": ["c4_01_table", "c4_02_shares", "c4_03_far", "c4_04_charter"],
		"pitch": "Lantern will only listen to a quorum. That means one city that can speak with one voice, and other cities to speak with it."},
	5: {"title": "THE SOURCE", "first": "c5_01_below", "last_dialogue": "c5_tell",
		"missions": ["c5_01_below", "c5_02_bus", "c5_03_night", "c5_04_archive"],
		"pitch": "Every trail ends at the Meridian annex. There is a floor below it that no map shows."},
	6: {"title": "LAST TRANSMISSION", "first": "c6_01_passage", "last_dialogue": "c6_last",
		"missions": ["c6_01_passage", "c6_02_node_one", "c6_03_rollcall", "c6_04_last"],
		"pitch": "Node one is a platform out at sea, and its lamp is still lit. One more crossing, one more message."},
}
const LAST_CHAPTER := 6
const SIDE := ["s11_night_tapes", "s12_the_other_varga", "s13_arjun"]

# ------------------------------------------------------------ places

## Story things to walk up to in districts. "if" shows it, "tape" marks a
## hidden recording.
const SITES := {
	"dish": {"district": "earth_station", "pos": Vector3(0, 0, -13.5), "name": "Dish control desk", "if": {"flag": "visited_earth_station"}},
	"door": {"district": "research_lab", "pos": Vector3(-3.5, 0, -20.5), "name": "Service lift, no floor marked", "if": {"flag": "c5_started"}},
	"bus": {"district": "level_b", "pos": Vector3(-6.5, 0, -1.0), "name": "Emergency power board", "if": {}},
	"evidence": {"district": "level_b", "pos": Vector3(6.5, 0, -8.5), "name": "Incident room wall", "if": {"flag": "c5_power_on"}},
	"archive": {"district": "level_b", "pos": Vector3(0, 0, -22.5), "name": "Archive console", "if": {"flag": "c5_timeline"}},
	"uplink": {"district": "platform", "pos": Vector3(4.0, 0, -13.0), "name": "Lantern uplink rack", "if": {"flag": "c6_met_halden"}},
	"tape_maple": {"district": "residential", "pos": Vector3(8.6, 0, -12.4), "name": "Answering machine", "if": {"flag": "c3_started"}, "tape": true,
		"title": "Night tape: Flat 4B, 03:09", "body": "\"Mum, it's me. I know it's three in the morning. I couldn't sleep, and I thought, you'll be up feeding the baby anyway. Nothing's wrong. I just wanted to hear somebody. Call me when you...\" The tape runs on for eleven seconds of dial tone, then a tone I know, then nothing."},
	"tape_agnes": {"district": "hospital", "pos": Vector3(2.5, 0, -17.0), "name": "Ward dictaphone", "if": {"flag": "c3_started"}, "tape": true,
		"title": "Night tape: Ward 6, 03:14", "body": "\"Dr. Okoye, dictating. Monitors are down on the whole ward, so I'm counting pulses by hand. Bed two, seventy-one. Bed three, sixty-four. Bed four...\" She counts all night. At the end of the tape she is still counting, and nobody in her ward has died."},
	"tape_ridge": {"district": "comm_tower", "pos": Vector3(12.0, 0, -4.0), "name": "Site recorder", "if": {"flag": "c3_started"}, "tape": true,
		"title": "Night tape: Kestrel Ridge, 03:12", "body": "\"Ridge to control. The whole city just went out. All of it. It's... you can see the stars. I've worked up here nineteen years and I've never seen the stars. Ridge to control. Is anybody there?\""},
	"tape_desk": {"district": "underground", "pos": Vector3(-5.5, 0, -11.0), "name": "Desk log recorder", "if": {"flag": "c3_started"}, "tape": true,
		"title": "Night tape: Civil defence desk, 03:31", "body": "\"Reyes, duty officer. Standing order says silence on all bands. I have four hundred people in the shelters and an order that says I can't tell them anything. I'm logging that I am following it. I'm logging that I don't agree.\""},
	"tape_hill": {"district": "earth_station", "pos": Vector3(7.5, 0, -14.5), "name": "Control room reel", "if": {"flag": "c3_started"}, "tape": true,
		"title": "Night tape: Cinder Hill, 03:11", "body": "\"She's asking all sixty-six to come up on one frequency. That's not a test pattern. Who authorised... Ruth? Ruth, are you on the loop? Tell me this is an exercise.\" A long pause. A woman's voice, very calm: \"It isn't. Go home to your family, Peter. Go now, while the lights are on.\""},
	"tape_level": {"district": "level_b", "pos": Vector3(-7.0, 0, -17.5), "name": "Voicemail terminal", "if": {"flag": "c5_power_on"}, "tape": true,
		"title": "Night tape: Level B, unsent", "body": "\"This is Ruth Halden. If you are hearing this then the nine hours went by and nobody came. I have thought about what I would say. I can't make it sound better than it is. I turned off the world because I couldn't think of anything else, and I was so sure someone would turn it back on.\""},
}
const TAPES := ["tape_maple", "tape_agnes", "tape_ridge", "tape_desk", "tape_hill", "tape_level"]

# ------------------------------------------------------------ chapter flow

static func complete(n: int) -> bool:
	return GameState.has_flag("chapter%d_complete" % n)

static func started(n: int) -> bool:
	var m: String = CHAPTERS[n]["first"]
	return QuestManager.is_active(m) or QuestManager.is_completed(m)

## The chapter that can be started now, or 0.
static func available() -> int:
	for n in CHAPTERS.keys():
		if complete(n):
			continue
		return n if complete(n - 1) and not started(n) else 0
	return 0

## The chapter under way, or 0.
static func current() -> int:
	for n in CHAPTERS.keys():
		if started(n) and not complete(n):
			return n
	return 0

## A chapter's closing conversation that was cut short (the game was closed
## half way through it): the dialogue to play again, or "".
static func unfinished_dialogue() -> String:
	var n := current()
	if n == 0 or current_mission() != "" or DialogueManager.is_active():
		return ""
	return String(CHAPTERS[n]["last_dialogue"])

static func current_mission() -> String:
	var n := current()
	if n == 0:
		return ""
	for id in CHAPTERS[n]["missions"]:
		if QuestManager.is_active(id):
			return id
	return ""

static func begin(n: int) -> bool:
	if available() != n:
		return false
	GameState.chapter = maxi(GameState.chapter, n)
	GameState.set_flag("c%d_started" % n)
	if n == 3:
		Story.ensure_scanner()
	QuestManager.start(String(CHAPTERS[n]["first"]))
	if n == 3:
		QuestManager.start("s11_night_tapes", false)
	refresh()
	RfManager._sources_changed()
	EventBus.rf_changed.emit()
	return true

## The chapter whose closing conversation this is, or 0.
static func closes_with(dialogue: String) -> int:
	for n in CHAPTERS.keys():
		if String(CHAPTERS[n]["last_dialogue"]) == dialogue and complete(n):
			return n
	return 0

## Progress that other systems make for the story. Called when the network,
## the tower or a flag changes.
static func refresh() -> void:
	if QuestManager.is_active("c4_01_table") and not GameState.has_flag("c4_three") and NetGrid.connected_settlements().size() >= TABLE_NEEDS:
		GameState.set_flag("c4_three")
	if GameState.has_flag("c4_started") and nodes_answered() >= QUORUM and not GameState.has_flag("c4_nodes_5"):
		GameState.set_flag("c4_nodes_5")

static func run_action(p: PackedStringArray) -> bool:
	if p.size() < 2:
		return false
	match p[1]:
		"contact":
			contact(p[2])
		"pick":
			pick(p[2])
		"join_one":
			GameState.set_flag("c6_node_one")
		_:
			return false
	return true

## Walk up to a story site. Returns {panel} or {dialogue} or {tape}.
static func interact(id: String) -> Dictionary:
	var s: Dictionary = SITES.get(id, {})
	if s.is_empty() or not site_visible(id):
		return {}
	if s.get("tape", false):
		return {"tape": id}
	match id:
		"dish":
			if not GameState.has_flag("c3_lna_fitted"):
				return {"dialogue": "c3_dish_fit" if InventoryManager.total_count("lna_preamp") > 0 else "c3_dish_deaf"}
			return {"panel": "dish"}
		"door":
			return {"dialogue": "c5_door" if not GameState.has_flag("c5_door_open") else "c5_door_again"}
		"bus":
			return {"panel": "bus"}
		"evidence":
			return {"panel": "evidence"}
		"archive":
			return {"dialogue": "c5_truth"}
		"uplink":
			if not GameState.has_flag("c6_uplink_fitted"):
				return {"dialogue": "c6_uplink_fit"}
			return {"panel": "lantern"}
	return {}

static func site_visible(id: String) -> bool:
	return SITES.has(id) and Cond.check(SITES[id]["if"])

static func sites_in(district: String) -> Array:
	var out: Array = []
	for id in SITES.keys():
		if String(SITES[id]["district"]) == district and site_visible(id):
			out.append(id)
	return out

## Is this site what the current objective wants (or an unheard tape)?
static func site_wanted(id: String) -> bool:
	if SITES[id].get("tape", false):
		return not has_tape(id)
	match id:
		"dish": return QuestManager.is_active("c3_04_pass") or (QuestManager.is_active("c3_03_station") and InventoryManager.total_count("lna_preamp") > 0)
		"door": return not GameState.has_flag("c5_door_open")
		"bus": return not GameState.has_flag("c5_power_on")
		"evidence": return not GameState.has_flag("c5_timeline")
		"archive": return not GameState.has_flag("c5_archive")
		"uplink": return not GameState.has_flag("c6_uplink_fitted") or (GameState.has_flag("c6_chosen") and not GameState.has_flag("c6_sent"))
	return false

# ------------------------------------------------------------ night tapes

static func has_tape(id: String) -> bool:
	return GameState.has_flag("c3_" + id)

static func tape_count() -> int:
	var n := 0
	for id in TAPES:
		if has_tape(id):
			n += 1
	return n

## Keep a tape. Returns true the first time.
static func take_tape(id: String) -> bool:
	if has_tape(id):
		return false
	var s: Dictionary = SITES[id]
	GameState.add_journal(id, String(s["title"]), String(s["body"]), "recording")
	GameState.add_xp("exploration", 15)
	GameState.set_flag("c3_" + id)
	EventBus.toast.emit("Night tape %d of %d." % [tape_count(), TAPES.size()], "item")
	return true

# ------------------------------------------------------------ satellite passes

## "receive" in Chapter 3, "send" for the last transmission, "" otherwise.
static func pass_mode() -> String:
	if QuestManager.is_active("c3_04_pass") and not GameState.has_flag("c3_pass_done"):
		return "receive"
	if QuestManager.is_active("c6_04_last") and GameState.has_flag("c6_chosen") and not GameState.has_flag("c6_sent"):
		return "send"
	return ""

static func pass_number() -> int:
	return int(GameState.world.get("sat_pass", 0))

## Share of the message through so far (0..1), kept between passes.
static func pass_progress() -> float:
	return clampf(float(GameState.world.get("sat_progress_" + pass_mode(), 0.0)), 0.0, 1.0)

## Adds seconds of good lock. Returns true when the message is through.
static func pass_lock(seconds: float) -> bool:
	var mode := pass_mode()
	if mode == "":
		return false
	var p := pass_progress() + seconds / SatPass.LOCK_SECONDS
	GameState.world["sat_progress_" + mode] = minf(p, 1.0)
	if p < 1.0:
		return false
	GameState.world["sat_pass"] = pass_number() + 1
	if mode == "receive":
		GameState.add_xp("rf", 60)
		GameState.set_flag("c3_pass_done")
	else:
		send_last()
	return true

static func pass_over() -> void:
	GameState.world["sat_pass"] = pass_number() + 1

# ------------------------------------------------------------ the table (Chapter 4)

const TABLE_NEEDS := 3
const CHANNELS := 12
## Voice channels on the backbone: what each settlement can live with and
## what it asks for. They ask for more than there is.
const SHARES := {
	"hospital": {"name": "St. Agnes Hospital", "who": "leila", "min": 3, "want": 5, "why": "Ward to ward calls and an open line for emergencies.", "gift": {"first_aid": 2, "antibiotics": 1}},
	"harbor": {"name": "Harbor Settlement", "who": "mara", "min": 2, "want": 4, "why": "Boats at sea and the desalination pump.", "gift": {"canned_food": 3, "coax_cable": 2}},
	"railyard": {"name": "Railyard Camp", "who": "elena", "min": 2, "want": 4, "why": "Train orders. Two crews on one line need two lines to talk.", "gift": {"fuel_can": 2, "mechanical_parts": 3}},
	"maple": {"name": "Maple Row shelter", "who": "bill", "min": 1, "want": 3, "why": "Families looking for families.", "gift": {"water_bottle": 2, "energy_bar": 2}},
	"desk": {"name": "Civil defence desk", "who": "warden", "min": 1, "want": 2, "why": "Warnings that reach everyone at once.", "gift": {"li_battery_pack": 1}},
}
const SHARE_ORDER := ["hospital", "harbor", "railyard", "maple", "desk"]

static func shares() -> Dictionary:
	var saved: Variant = GameState.world.get("c4_shares", {})
	var out := {}
	for g in SHARE_ORDER:
		var v := int((saved as Dictionary).get(g, 0)) if typeof(saved) == TYPE_DICTIONARY else 0
		out[g] = clampi(v, 0, int(SHARES[g]["want"]))
	return out

static func shares_used() -> int:
	var n := 0
	for v in shares().values():
		n += int(v)
	return n

static func shares_locked() -> bool:
	return GameState.has_flag("c4_shares_set")

static func set_share(g: String, n: int) -> bool:
	if shares_locked() or not SHARES.has(g):
		return false
	var s := shares()
	n = clampi(n, 0, int(SHARES[g]["want"]))
	if shares_used() - int(s[g]) + n > CHANNELS:
		return false
	s[g] = n
	GameState.world["c4_shares"] = s
	return true

## Why the plan can't be adopted yet, or "".
static func shares_blocker() -> String:
	if not QuestManager.is_active("c4_02_shares"):
		return "Hold the council first."
	var short: Array = []
	var s := shares()
	for g in SHARE_ORDER:
		if int(s[g]) < int(SHARES[g]["min"]):
			short.append(String(SHARES[g]["name"]))
	if not short.is_empty():
		return "Below what they can live with: %s." % ", ".join(short)
	if shares_used() < CHANNELS:
		return "%d channels are still free. Hand them all out." % (CHANNELS - shares_used())
	return ""

static func share_full(g: String) -> bool:
	return shares_locked() and int(shares()[g]) >= int(SHARES[g]["want"])

static func adopt_shares() -> bool:
	if shares_locked() or shares_blocker() != "":
		return false
	GameState.set_flag("c4_shares_set")
	var got: Array = []
	for g in SHARE_ORDER:
		var d: Dictionary = SHARES[g]
		if share_full(g):
			GameState.change_trust(String(d["who"]), 10)
			got.append(String(d["name"]))
			for k in d["gift"].keys():
				InventoryManager.add_to_storage(String(k), int(d["gift"][k]))
		else:
			GameState.change_trust(String(d["who"]), -3 if int(shares()[g]) <= int(d["min"]) else 3)
	GameState.add_xp("networking", 50)
	GameState.add_journal("c4_shares", "Twelve channels", "The council agreed a plan for the backbone. %s got everything asked for and sent supplies to storage in thanks. The others will manage." % (" and ".join(got) if not got.is_empty() else "Nobody"), "note")
	return true

# ------------------------------------------------------------ the nine nodes

const QUORUM := 5
const NODES := {
	"two": {"n": 2, "city": "Stonebridge", "who": "emil", "km": 240.0, "bearing": 310.0},
	"three": {"n": 3, "city": "Saltmarsh", "who": "june", "km": 620.0, "bearing": 200.0},
	"six": {"n": 6, "city": "Highmoor", "who": "aldous", "km": 1100.0, "bearing": 20.0},
	"seven": {"n": 7, "city": "Port Cass", "who": "teo", "km": 1800.0, "bearing": 140.0},
	"eight": {"n": 8, "city": "Dry Lake", "who": "wren", "km": 2600.0, "bearing": 260.0},
	"nine": {"n": 9, "city": "Northlight", "who": "sigrid", "km": 3400.0, "bearing": 355.0},
}
const NODE_ORDER := ["two", "three", "six", "seven", "eight", "nine"]

static func has_hf() -> bool:
	return InventoryManager.total_count("hf_transceiver") > 0

static func contacted(id: String) -> bool:
	return GameState.has_flag("c4_node_" + id)

static func contact(id: String) -> void:
	if contacted(id) or not NODES.has(id):
		return
	GameState.add_xp("rf", 25)
	GameState.add_xp("networking", 25)
	GameState.set_flag("c4_node_" + id)
	GameState.set_flag("c4_first_contact")
	refresh()
	if distant_count() == NODE_ORDER.size():
		GameState.set_flag("c4_all_distant")
		EventBus.toast.emit("Every city on Lantern's list has answered. Only node one is left.", "mission")

static func distant_count() -> int:
	var n := 0
	for id in NODE_ORDER:
		if contacted(id):
			n += 1
	return n

## Nodes that will speak with us: ours, Rivermouth, the cities on short
## wave, and node one once Halden joins.
static func nodes_answered() -> int:
	var n := 1 + distant_count()
	if Story.complete():
		n += 1
	if GameState.has_flag("c6_node_one"):
		n += 1
	return n

static func hour() -> float:
	return fposmod(GameState.game_minutes + 360.0, 1440.0) / 60.0

static func hf_blocker() -> String:
	if not has_hf():
		return "Build the short wave transceiver at the electronics bench first."
	if Travel.area() != Travel.HOME:
		return "The short wave set and its aerial are at the workshop. Go home to call."
	if not ResourceManager.is_powered():
		return "The workshop has no power."
	return ""

static func hf_path(id: String, band: String, beam: float) -> Dictionary:
	var d: Dictionary = NODES[id]
	return HfBand.path(band, float(d["km"]), float(d["bearing"]), beam, hour())

## Calls a city. Starts its conversation when the path holds.
static func hf_call(id: String, band: String, beam: float) -> Dictionary:
	var why := hf_blocker()
	if why != "":
		return {"ok": false, "why": why}
	var p := hf_path(id, band, beam)
	if p["ok"]:
		DialogueManager.start("c4_node_" + id)
	return p

# ------------------------------------------------------------ Level B power

## The emergency generator holds this many watts, start-up surge included.
const BUS_LIMIT := 1180
const BUS := {
	"air": {"name": "Ventilation", "run": 150, "start": 300, "needs": "", "text": "Moves the stale air."},
	"cool": {"name": "Server cooling", "run": 200, "start": 500, "needs": "air", "text": "Dumps its heat into the ventilation."},
	"servers": {"name": "Archive servers", "run": 400, "start": 800, "needs": "cool", "text": "Eight racks. They cook themselves in a minute without cooling."},
	"lights": {"name": "Corridor lights", "run": 50, "start": 50, "needs": "", "text": "Emergency strips."},
	"locks": {"name": "Archive door locks", "run": 60, "start": 60, "needs": "servers", "text": "They ask the servers who you are."},
	"wall": {"name": "Situation wall", "run": 350, "start": 350, "needs": "", "text": "A room-sized display. Impressive. Hungry."},
}
const BUS_ORDER := ["air", "cool", "servers", "lights", "locks", "wall"]
const BUS_GOAL := ["air", "cool", "servers", "lights", "locks"]

static func bus() -> Array:
	var out: Array = []
	var saved: Variant = GameState.world.get("c5_bus", [])
	if typeof(saved) == TYPE_ARRAY:
		for id in saved:
			if BUS.has(String(id)) and not out.has(String(id)):
				out.append(String(id))
	return out

static func bus_load(on: Array) -> int:
	var w := 0
	for id in on:
		w += int(BUS[id]["run"])
	return w

## Throw one switch. Returns {ok, text}. A trip switches everything off.
static func bus_switch(id: String) -> Dictionary:
	if GameState.has_flag("c5_power_on"):
		return {"ok": true, "text": "The level is running. Leave it alone."}
	var on := bus()
	if on.has(id):
		on.erase(id)
		# What depended on it goes down too.
		var again := true
		while again:
			again = false
			for x in on.duplicate():
				var need := String(BUS[x]["needs"])
				if need != "" and not on.has(need):
					on.erase(x)
					again = true
		GameState.world["c5_bus"] = on
		return {"ok": true, "text": "%s off." % String(BUS[id]["name"])}
	var need := String(BUS[id]["needs"])
	if need != "" and not on.has(need):
		return {"ok": false, "text": "%s won't start: it needs %s running first." % [String(BUS[id]["name"]), String(BUS[need]["name"]).to_lower()]}
	var peak := bus_load(on) + int(BUS[id]["start"])
	if peak > BUS_LIMIT:
		GameState.world["c5_bus"] = []
		return {"ok": false, "trip": true, "text": "TRIPPED. %d W running plus a %d W start is %d W, and the generator holds %d. Everything is off again. Motors and power supplies pull far more in their first second than they do later." % [bus_load(on), int(BUS[id]["start"]), peak, BUS_LIMIT]}
	on.append(id)
	GameState.world["c5_bus"] = on
	for g in BUS_GOAL:
		if not on.has(g):
			return {"ok": true, "text": "%s running. %d W of %d." % [String(BUS[id]["name"]), bus_load(on), BUS_LIMIT]}
	GameState.add_xp("power", 50)
	GameState.set_flag("c5_power_on")
	return {"ok": true, "done": true, "text": "The archive locks click open. Level B is awake."}

# ------------------------------------------------------------ the night in order

## What happened, in order, and the note that proves each step.
const NIGHT := [
	{"id": "found", "text": "Meridian finds a self-copying fault in the firmware of almost everything that talks.", "flag": "read_dn_level_b_greyfield", "where": "the Greyfield briefing, Meridian Level B"},
	{"id": "carrier", "text": "Sixty-six satellites come up together on 104.3.", "flag": "read_dn_university_telescope", "where": "the telescope log, Kestrel University"},
	{"id": "push", "text": "Every regional node accepts a signed firmware push.", "flag": "read_dn_research_lab_memo", "where": "the Lantern memo, Meridian Research Annex"},
	{"id": "trip", "text": "Key 7312 opens the city's breakers by remote control.", "flag": "read_dn_substation_fault", "where": "the relay printout, Eastside Substation"},
	{"id": "mains", "text": "The mains die, forty seconds behind the machines.", "flag": "read_dn_industrial_shift", "where": "the shift log, Cannery Industrial Estate"},
	{"id": "wipe", "text": "The fault's own clock runs out. Nothing is connected, so nothing happens.", "flag": "read_dn_level_b_clock", "where": "the countdown printout, Meridian Level B"},
]

static func night_ids() -> Array:
	var out: Array = []
	for e in NIGHT:
		out.append(String(e["id"]))
	return out

static func night_event(id: String) -> Dictionary:
	for e in NIGHT:
		if String(e["id"]) == id:
			return e
	return {}

## The player's order, shuffled the same way for everyone at the start.
static func night_order() -> Array:
	var saved: Variant = GameState.world.get("c5_order", [])
	var ids := night_ids()
	if typeof(saved) == TYPE_ARRAY and (saved as Array).size() == ids.size():
		var out: Array = []
		for x in saved:
			if ids.has(String(x)) and not out.has(String(x)):
				out.append(String(x))
		if out.size() == ids.size():
			return out
	return ["trip", "wipe", "carrier", "mains", "found", "push"]

static func night_move(id: String, by: int) -> void:
	if GameState.has_flag("c5_timeline"):
		return
	var o := night_order()
	var i := o.find(id)
	var j := clampi(i + by, 0, o.size() - 1)
	if i < 0 or i == j:
		return
	o.remove_at(i)
	o.insert(j, id)
	GameState.world["c5_order"] = o

static func night_missing() -> Array:
	var out: Array = []
	for e in NIGHT:
		if not GameState.has_flag(String(e["flag"])):
			out.append(String(e["where"]))
	return out

static func night_right() -> int:
	var o := night_order()
	var ids := night_ids()
	var n := 0
	for i in ids.size():
		if o[i] == ids[i]:
			n += 1
	return n

static func night_check() -> Dictionary:
	if not night_missing().is_empty():
		return {"ok": false, "text": "Some of these are only guesses. Find the paper that proves each one first."}
	var n := night_right()
	if n < NIGHT.size():
		return {"ok": false, "text": "%d of %d in the right place. The times are in your journal." % [n, NIGHT.size()]}
	GameState.add_xp("exploration", 50)
	GameState.set_flag("c5_timeline")
	return {"ok": true, "text": "That's the night, start to finish."}

# ------------------------------------------------------------ the release key

const RELEASE_KEY := [2, 1, 3, 7]
const RELEASE_TEXT := "LANTERN TO ALL NODES. RELEASE KEY ACCEPTED. STATE YOUR WISH IN PLAIN WORDS. I WILL DO AS THE NODES ASK."

static func release_open() -> bool:
	return GameState.has_flag("c6_rollcall") and QuestManager.is_active("c6_03_rollcall") or released()

static func released() -> bool:
	return GameState.has_flag("c6_key")

static func release_wheels() -> Array:
	var w: Variant = GameState.world.get("c6_wheels", [0, 0, 0, 0])
	var out: Array = []
	if typeof(w) == TYPE_ARRAY and (w as Array).size() == 4:
		for v in w:
			out.append(posmod(int(v), 10))
		return out
	return [0, 0, 0, 0]

static func release_cipher() -> String:
	return Story.encrypt(RELEASE_TEXT, RELEASE_KEY)

static func release_preview() -> String:
	return Story.decrypt(release_cipher(), release_wheels())

static func turn_release(i: int, v: int) -> bool:
	var w := release_wheels()
	w[i] = posmod(v, 10)
	GameState.world["c6_wheels"] = w
	if released() or not release_open() or w != RELEASE_KEY:
		return released()
	GameState.add_xp("rf", 40)
	GameState.set_flag("c6_key")
	return true

# ------------------------------------------------------------ the last word

const ENDINGS := {
	"dawn": {"name": "Dawn Chorus", "short": "ALL CLEAR", "nodes": QUORUM,
		"text": "Lantern lifts the silence. Phones, networks and satellites come back everywhere at once, and so does whatever Greyfield left behind."},
	"nine": {"name": "The Last Network", "short": "OPEN TO THE NINE", "nodes": 9,
		"text": "Lantern hands its keys to the nine nodes together. The silence lifts line by line, each one checked by people first."},
	"empty": {"name": "Empty Sky", "short": "STAND DOWN", "nodes": QUORUM,
		"text": "Lantern lets go and switches itself off for good. No one holds the sky. The world keeps the radios it built by hand."},
	"watch": {"name": "The Long Watch", "short": "KEEP HOLDING", "nodes": 0,
		"text": "The silence stays until the danger is certainly dead. Lantern will wait for you, and this time somebody is listening."},
}
const ENDING_ORDER := ["dawn", "nine", "empty", "watch"]

static func can_pick(id: String) -> bool:
	return ENDINGS.has(id) and nodes_answered() >= int(ENDINGS[id]["nodes"])

static func choice() -> String:
	return String(GameState.world.get("c6_choice", ""))

## Choose what to send. Can be changed until it has been sent.
static func pick(id: String) -> bool:
	if ending() != "" or not can_pick(id) or not QuestManager.is_active("c6_04_last"):
		return false
	GameState.world["c6_choice"] = id
	GameState.world["sat_progress_send"] = 0.0
	GameState.set_flag("c6_chosen")
	return true

static func ending() -> String:
	for id in ENDING_ORDER:
		if GameState.has_flag("ending_" + id):
			return id
	return ""

static func send_last() -> void:
	var id := choice()
	if id == "" or ending() != "":
		return
	GameState.set_flag("ending_" + id)
	NpcManager.set_decision("last_word", id)
	GameState.set_flag("c6_sent")
	RfManager._sources_changed()
	EventBus.power_changed.emit()
	EventBus.network_changed.emit()
	EventBus.rf_changed.emit()

## The 104.3 carrier stops with every ending but the long watch.
static func carrier_on() -> bool:
	return ending() in ["", "watch"]

const DAWN_FEED_W := 60.0
const NINE_WEAR := 0.5
const EMPTY_QUIET_DB := 1.5

## Lasting effects after the ending.
static func feed_bonus_w() -> float:
	return DAWN_FEED_W if ending() == "dawn" else 0.0

static func wear_mult() -> float:
	return NINE_WEAR if ending() == "nine" else 1.0

static func receiver_bonus_db() -> float:
	return EMPTY_QUIET_DB if ending() == "empty" else 0.0

static func effect_text() -> String:
	match ending():
		"dawn": return "The city line brings the workshop %d W more." % int(DAWN_FEED_W)
		"nine": return "Nine cities look after each other's equipment: network nodes wear half as fast."
		"empty": return "With the sky quiet, every receiver hears %.1f dB better." % EMPTY_QUIET_DB
		"watch": return "The carrier still counts on 104.3."
	return ""

## Standing at node one with the uplink fitted.
static func at_uplink() -> bool:
	return Travel.area() == "platform" and GameState.has_flag("c6_uplink_fitted")

static func tape_hint(id: String) -> String:
	var s: Dictionary = SITES[id]
	var d: DistrictData = Data.district(String(s["district"]))
	if String(s["district"]) == "level_b" and not GameState.has_flag("chapter4_complete"):
		return "somewhere at Meridian"
	return "%s, %s" % [String(s["name"]).to_lower(), d.display_name if d else ""]

# ------------------------------------------------------------ text

static func free_roam_text() -> String:
	var n := available()
	if n > 0:
		return ("Rivermouth answers in the east. " if n == 3 else "") + "Chapter %d is ready: open The Lantern file (Workshop menu)." % n
	match ending():
		"dawn": return "The network is back, and the city is loud again. Yours is still the station people trust."
		"nine": return "Nine nodes, one network. Tune to 104.3 and listen to who's there."
		"empty": return "The sky is empty and quiet. The city's own radios carry every word now."
		"watch": return "The carrier still counts. You keep the watch, and you aren't alone in it."
	return ""

static func chapter_card_text(n: int) -> String:
	match n:
		3:
			return "Sixty-six satellites, one name, one order still standing.\nLantern put out the lights, and it is waiting to be told it can stop.\n\nIt will not listen to one voice. It wants a quorum."
		4:
			return "%d of nine nodes will speak with you.\nA city that couldn't light a street now keeps a table, a plan and a promise.\n\nAnd one lamp is still burning at sea, on node one." % nodes_answered()
		5:
			return "It wasn't an attack and it wasn't an accident.\nIt was a tourniquet, and nobody came back to loosen it.\n\nRuth Halden is still at node one."
	return ""

## The epilogue, built from what the player did: [{title, body}].
static func epilogue() -> Array:
	var out: Array = []
	var e := ending()
	var has := func(f: String) -> bool: return GameState.has_flag(f)
	match e:
		"dawn":
			out.append({"title": "DAWN CHORUS", "body": "Lantern says two words to every machine on Earth, and the silence lifts.\n\nA phone rings in a drawer on Maple Row. Then one across the street. Then all of them, eleven million rings, a sound like birds. People stand in the road holding their telephones and crying at the noise."})
			out.append({"title": "WHAT CAME BACK WITH IT", "body": "Greyfield wakes too. It takes the banks in the first hour and a rail network in the second. But this time there are people who know its name, and radios it can't touch.\n\nIt is a hard spring. It is not the end of the world. The world has had practice."})
		"nine":
			out.append({"title": "THE LAST NETWORK", "body": "Lantern reads nine names, one after another, and gives each of them a key.\n\nThe first line opens at 06:40, between a hospital and a harbour. Someone checks it by hand. Then the next. It takes most of a year. Nobody owns it. Nothing crosses it that a person hasn't let through."})
			out.append({"title": "104.3", "body": "The frequency that counted seven, three, one, two is a channel now. Each night one of the nine takes the microphone, reads the news, and hands over to the next city.\n\nThey still begin with the four numbers. Children think it's a song."})
		"empty":
			out.append({"title": "EMPTY SKY", "body": "Sixty-six lights fold their panels. Over the following weeks they fall, one by one, bright and slow, and people climb onto roofs to watch.\n\nThere is no map in anyone's pocket after that, and no voice from nowhere. If you want to reach someone, someone has to build the road."})
			out.append({"title": "HANDMADE", "body": "Your drawings travel by boat, by train and by short wave. A receiver with ten parts. An antenna made of three rods. By autumn there's a mast on every hill you can see, and most of them were put up by people you'll never meet."})
		_:
			out.append({"title": "THE LONG WATCH", "body": "You tell it to hold, and Lantern holds.\n\nSome people never forgive you. The dark goes on, and it is a real dark, with real winters in it. But the thing that was waiting in the wires starves there, machine by machine, and each month the list of clean ones grows."})
			out.append({"title": "SOMEBODY LISTENING", "body": "Every pass, a voice from the workshop reads Lantern the count. It answers with four numbers.\n\nIt was only ever waiting for someone to be there. Now someone always is."})
	# The city
	if Story.relinked():
		out.append({"title": "THE CITY", "body": "%s The streets you relit are full in the evenings, mostly with people who have nowhere to be." % ("The substation carries the whole east side without a flicker." if has.call("restored_substation") else "The feeders still trip when it rains. Tomas says that's character.")})
	else:
		out.append({"title": "THE CITY", "body": "The districts you kept apart learned to stand alone. When they finally joined up, they did it as neighbours, with a switch on both sides."})
	# Settlements
	var s := shares()
	var harbor := "Harbor's pump runs day and night." if int(s["harbor"]) >= 4 else "Harbor shares its channels between the boats and the pump, and argues about it every morning."
	out.append({"title": "HARBOR", "body": "%s Forty-one people became sixty, then ninety. Mara still answers the radio herself. %s" % [harbor, "She says you were the first person who told her the whole truth, and she has held everyone else to it since." if String(NpcManager.decisions.get("harbor_told", "")) == "all" else "She still says yours was the first voice."]})
	var agnes := "St. Agnes runs its wards by radio, and Dr. Okoye finally sleeps." if int(s["hospital"]) >= 5 else "St. Agnes gets by on three wards and stubbornness."
	if String(NpcManager.decisions.get("fuel", "")) == "hospital":
		agnes += " The diesel you sent them lasted exactly as long as it had to."
	if has.call("told_bill_leila"):
		agnes += " On Sundays the number 14 runs again, with one driver and one regular passenger."
	out.append({"title": "ST. AGNES", "body": agnes})
	var rail := "The first train in months left the yard" + (" with fuel to spare." if String(NpcManager.decisions.get("fuel", "")) == "railyard" else ", slowly, on borrowed diesel.")
	if has.call("s13_told_elena"):
		rail += " Arjun came home on it. Elena didn't say anything. She handed him the headphones."
	elif has.call("met_arjun"):
		rail += " Its radio operator is still listed as missing."
	out.append({"title": "THE RAILYARD", "body": rail})
	if has.call("s12_done"):
		out.append({"title": "TWO VARGAS", "body": "Tomas took the river road east with a toolbox and a bottle he'd been saving. Ines met the boat. They argued about the engine within the hour, and he stayed until spring."})
	var n := nodes_answered()
	out.append({"title": "THE NODES", "body": "%d of nine cities answered. %s" % [n, "Emil's bells, June's tides, Aldous and his weather, Teo, Wren, Sigrid under the northern lights. You've never seen any of their faces." if distant_count() == NODE_ORDER.size() else "The others are out there, and the band is open every night for anyone who wants to try."]})
	out.append({"title": "WHO MAY SPEAK", "body": "The network you built stayed open to anyone with a radio. There was nonsense on it, and lies, and singing. Nobody ever voted to close it." if String(NpcManager.decisions.get("charter", "")) == "open" else "On the network you built, every voice gives its name. It's quieter for it. When the desk says get to high ground, people go."})
	# Halden
	var h := "Ruth Halden "
	if String(NpcManager.decisions.get("truth", "")) == "everyone":
		h += "walked into the city hall you'd told everything to, and stood there until the last question had been asked. It took nine days."
	else:
		h += "came ashore under another name. The leaders know. They argue about it once a year, behind a closed door."
	if String(NpcManager.decisions.get("halden", "")) == "forgive":
		h += " She keeps one letter, from you."
	elif String(NpcManager.decisions.get("halden", "")) == "blame":
		h += " She never asked you to change your mind."
	out.append({"title": "NODE ONE", "body": h})
	if tape_count() == TAPES.size():
		out.append({"title": "THE NIGHT TAPES", "body": "You played all six on the air, one after another, on the anniversary. A dial tone. A woman counting. A man looking at the stars. A city stopped what it was doing to listen to itself."})
	var crew: Array = []
	for id in NpcManager.recruited:
		var c: CharacterData = Data.character(String(id))
		if c:
			crew.append(c.display_name.trim_prefix("Dr. ").get_slice(" ", 0))
	out.append({"title": "THE WORKSHOP", "body": "%sThere's a lamp in the window, a battery bank that hums, and a hand-lettered card over the bench: CQ. It means calling anyone.\n\nThe chair is still warm. %s reaches for the dial." % [("%s come and go as if they'd always lived here. " % _join(crew)) if crew.size() > 1 else (("%s never did move out. " % crew[0]) if crew.size() == 1 else ""), GameState.player_name]})
	return out

static func _join(a: Array) -> String:
	if a.size() < 2:
		return "" if a.is_empty() else String(a[0])
	return ", ".join(a.slice(0, -1)) + " and " + String(a[-1])
