## Chapter 2, FIRST CONNECTION: the optional storyline about the encrypted
## transmission. It only opens after Chapter 1 is complete and never changes
## Chapter 1 missions or their outcomes.
##
## Flow:
##   1. Echoes in the Carrier  log the carrier's data bursts in three
##      districts (record 104.3 with the field scanner there, or connect a
##      settlement node whose operators log them for you)
##   2. The Key                decrypt the bursts: a repeating four digit
##      shift, the same four numbers the carrier has always counted
##   3. Two Answers            hear a survivor group that wants the city
##      relinked and one that fears it
##   4. Quorum                 decide: answer the sync (relink) or send HOLD
##      (keep the districts islanded). The choice changes the world.
##
## Part two, THE OTHER EIGHT (0.12):
##   5. Brownout (after SYNC)  bring every network node back to 75% and
##      get a backup battery pack to St. Agnes
##      Holding Out (after HOLD) build the civil defence desk a solar charger
##      and send Harbor medical supplies as a peace offering
##   6. Node Five              record a new burst from beyond the city and
##      decrypt it (its key is the minute the lights went out, 0 3 1 2)
##   7. Carrier East           aim the tower Yagi east and send the carrier
##      at dawn. Rivermouth (node five) answers, and from then on sends a
##      parcel of parts every morning.
##
## All state lives in flags, story decisions and missions, which every save
## already keeps, so saves from before 0.11 load unchanged.
class_name Story
extends RefCounted

const MISSIONS := ["c2_01_echoes", "c2_02_key", "c2_03_voices", "c2_04_quorum"]
## Part two. The fifth mission depends on the decision.
const PART2 := ["c2_05_brownout", "c2_05_holdout", "c2_06_node_five", "c2_07_east"]
const AFTER_MISSION := {"relink": "c2_05_brownout", "island": "c2_05_holdout"}
const BURSTS_NEEDED := 3
const KEY := [7, 3, 1, 2]
const PLAINTEXT := "CONTINUITY NODE FOUR OF NINE. CITY GRID ISLANDED AT THREE TWELVE BY CASCADE GUARD. HOLDING FOR QUORUM. ANSWER SYNC TO RELINK ALL FEEDERS AT ONCE."

## Survivor groups and how to reach them. side "relink" wants the network
## and the grid reconnected; side "island" fears what that will do.
const GROUPS := {
	"mara": {"name": "Harbor Settlement", "who": "Mara", "side": "relink", "node": "", "district": ""},
	"elena": {"name": "Railyard Camp", "who": "Elena", "side": "relink", "node": "railyard", "district": "settlement"},
	"leila": {"name": "St. Agnes Hospital", "who": "Dr. Leila Okoye", "side": "island", "node": "hospital", "district": "hospital"},
	"warden": {"name": "Civil defence desk", "who": "Imani Reyes", "side": "island", "node": "bunker", "district": "underground"},
}
const GROUP_ORDER := ["mara", "elena", "leila", "warden"]
const SIDE_TEXT := {"relink": "Wants the city relinked", "island": "Fears relinking the city"}

## Relinking switches every feeder back on at once. Network nodes take a
## surge; a restored substation absorbs most of it.
const SURGE_DAMAGE := 35.0
const SURGE_DAMAGE_PREPARED := 10.0
## Power the relinked city feeder adds to the workshop (watts).
const RELINK_FEED_W := 60.0
## With the city held islanded the guard stops polling the nodes, so they
## wear more slowly.
const ISLAND_WEAR := 0.75
const ISLAND_SUPPLIES := {"first_aid": 2, "antibiotics": 1, "li_battery_pack": 1}

## Part two: what each side asks of you after the decision. Each task is a
## conversation that hands the parts over.
const AFTERMATH := {
	"relink": [
		{"g": "leila", "dlg": "c2_leila_backup", "flag": "c2_backup_given", "needs": {"li_battery_pack": 1},
			"what": "A backup battery pack for St. Agnes, so a brownout can't stop the fridges"},
	],
	"island": [
		{"g": "warden", "dlg": "c2_warden_charger", "flag": "c2_charger_given", "needs": {"solar_cell": 2, "copper_wire": 2, "battery_9v": 1},
			"what": "A solar charger for the civil defence desk"},
		{"g": "mara", "dlg": "c2_mara_peace", "flag": "c2_peace_sent", "needs": {"first_aid": 1, "water_bottle": 2},
			"what": "Medical supplies for Harbor on the coast run, as a peace offering"},
	],
}
const NODES_OK_PCT := 75.0

## Node five's message, by what you sent. Key: the minute it all went dark.
const KEY5 := [0, 3, 1, 2]
const PLAINTEXT5 := {
	"relink": "NODE FIVE OF NINE TO NODE FOUR. WE HEARD YOUR SYNC. OUR GUARD WILL NOT RELINK US. POINT YOUR CARRIER EAST AT DAWN.",
	"island": "NODE FIVE OF NINE TO NODE FOUR. WE HEARD YOUR HOLD. WE HELD TOO AND WE ARE ALONE. POINT YOUR CARRIER EAST AT DAWN.",
}
## Carrier East: the tower Yagi pointed east, sent at dawn.
const EAST_MIN_DEG := 60.0
const EAST_MAX_DEG := 120.0
const DAWN_FROM := 5
const DAWN_TO := 8
## Rivermouth's morning parcel (after Chapter 2), delivered at 07:00.
const PARCEL_HOUR := 7
const PARCEL_COMMON := ["resistor_220", "resistor_10k", "capacitor_ceramic", "capacitor_electrolytic", "led_red", "rectifier_diode", "copper_wire", "switch_toggle"]
const PARCEL_RARE := ["transistor_npn", "capacitor_variable", "diode_germanium", "inductor_coil", "opamp", "voltage_regulator", "mosfet"]

# ------------------------------------------------------------ state

static func available() -> bool:
	return GameState.has_flag("chapter1_complete") and not started()

static func started() -> bool:
	return QuestManager.is_active(MISSIONS[0]) or QuestManager.is_completed(MISSIONS[0])

## The whole chapter, part two included.
static func complete() -> bool:
	return GameState.has_flag("chapter2_complete")

## Part one (the four missions up to the decision) is over.
static func part1_complete() -> bool:
	return GameState.has_flag("c2_part1_complete") or complete()

static func decision() -> String:
	return String(NpcManager.decisions.get("quorum", ""))

static func relinked() -> bool:
	return decision() == "relink"

static func islanded() -> bool:
	return decision() == "island"

## The mission in progress, or "" (none started, or all done).
static func current_mission() -> String:
	for id in MISSIONS + PART2:
		if QuestManager.is_active(id):
			return id
	return ""

## Saves from 0.11 ended Chapter 2 at the decision and set
## "chapter2_complete" there. Turn that into "part one complete" and open
## part two, so those players get the new missions.
static func migrate() -> void:
	if GameState.has_flag("chapter2_complete") and not QuestManager.is_completed("c2_07_east") and not GameState.has_flag("c2_part2_done"):
		GameState.flags.erase("chapter2_complete")
		GameState.set_flag("c2_part1_complete")
	if decision() != "" and GameState.has_flag("c2_decided"):
		start_part2()
	refresh()

## Starts the decision's fifth mission once (no-op when already under way).
static func start_part2() -> void:
	var d := decision()
	if not AFTER_MISSION.has(d):
		return
	var id := String(AFTER_MISSION[d])
	if QuestManager.is_active(id) or QuestManager.is_completed(id):
		return
	QuestManager.start(id, false)

## Starts Chapter 2. Gives the field scanner if the player has never had it.
static func begin() -> bool:
	if not available():
		return false
	GameState.chapter = maxi(GameState.chapter, 2)
	ensure_scanner()
	QuestManager.start(MISSIONS[0])
	refresh()
	EventBus.rf_changed.emit()
	return true

static func ensure_scanner() -> void:
	if InventoryManager.total_count(RfManager.SCANNER_ITEM) > 0:
		return
	if InventoryManager.add(RfManager.SCANNER_ITEM, 1) < 1:
		InventoryManager.add_to_storage(RfManager.SCANNER_ITEM, 1)
	EventBus.toast.emit("You dig the field scanner out of the comm lab drawer.", "item")

## Dialogue actions "story:begin", "story:relink" and so on.
static func run_action(p: PackedStringArray) -> bool:
	if p.size() < 2:
		return false
	match p[1]:
		"begin":
			begin()
		"ensure_scanner":
			ensure_scanner()
		"relink":
			choose("relink")
		"island":
			choose("island")
		"part1":
			GameState.set_flag("c2_part1_complete")
		"send_east":
			send_east()
		_:
			return false
	return true

# ------------------------------------------------------------ bursts

## Districts whose copy of the bursts you hold: [{area, how}], where how is
## "recorded" or "network".
static func burst_log() -> Array:
	var out: Array = []
	var seen := {}
	for f in GameState.flags.keys():
		var fs := String(f)
		if fs.begins_with("c2_burst_") and GameState.has_flag(fs):
			var a := fs.substr(9)
			if not seen.has(a):
				seen[a] = true
				out.append({"area": a, "how": "recorded"})
	if started():
		for sid in NetGrid.connected_settlements():
			var a := String(NetSites.site(sid)["district"])
			if not seen.has(a):
				seen[a] = true
				out.append({"area": a, "how": "network", "node": sid})
	return out

static func burst_count() -> int:
	return burst_log().size()

## Called when the field scanner saves a recording.
static func note_recording(id: String, area: String) -> void:
	if id == "carrier" and QuestManager.is_active("c2_06_node_five") and not GameState.has_flag("c2_burst5"):
		GameState.set_flag("c2_burst5")
		EventBus.toast.emit("A new burst on 104.3, longer than the others. It doesn't come from this city.", "info")
		return
	if id != "carrier" or not QuestManager.is_active(MISSIONS[0]):
		return
	var f := "c2_burst_" + area
	if GameState.has_flag(f):
		return
	GameState.set_flag(f)
	refresh()
	EventBus.toast.emit("Burst logged in %s (%d of %d)." % [RfManager.area_name(area), mini(burst_count(), BURSTS_NEEDED), BURSTS_NEEDED], "info")

## Sets the progress flags the first mission checks.
static func refresh() -> void:
	_refresh_part2()
	if not QuestManager.is_active(MISSIONS[0]):
		return
	var n := burst_count()
	for i in range(1, BURSTS_NEEDED + 1):
		if n >= i and not GameState.has_flag("c2_bursts_%d" % i):
			GameState.set_flag("c2_bursts_%d" % i)

# ------------------------------------------------------------ cipher

static func _shift(text: String, key: Array, sign: int) -> String:
	var out := ""
	var k := 0
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 65 and c <= 90:
			var s := int(key[k % key.size()]) * sign
			out += String.chr(65 + posmod(c - 65 + s, 26))
			k += 1
		else:
			out += String.chr(c)
	return out

static func encrypt(text: String, key: Array) -> String:
	return _shift(text, key, 1)

static func decrypt(text: String, key: Array) -> String:
	return _shift(text, key, -1)

static func ciphertext() -> String:
	return encrypt(PLAINTEXT, KEY)

static func can_decrypt() -> bool:
	return QuestManager.is_active(MISSIONS[1]) or decrypted()

static func decrypted() -> bool:
	return GameState.has_flag("c2_decrypted")

## The key wheels the player has set (saved with the game).
static func wheels() -> Array:
	var w: Variant = GameState.world.get("c2_wheels", [0, 0, 0, 0])
	if typeof(w) != TYPE_ARRAY or (w as Array).size() != 4:
		return [0, 0, 0, 0]
	var out: Array = []
	for v in w:
		out.append(posmod(int(v), 10))
	return out

static func set_wheel(i: int, v: int) -> void:
	var w := wheels()
	w[i] = posmod(v, 10)
	GameState.world["c2_wheels"] = w
	try_key(w)

static func preview() -> String:
	return decrypt(ciphertext(), wheels())

## How many of the four wheels are right (each fixes every fourth letter).
static func wheels_right(key: Array) -> int:
	var n := 0
	for i in 4:
		if int(key[i]) == int(KEY[i]):
			n += 1
	return n

static func try_key(key: Array) -> bool:
	if decrypted():
		return true
	if not can_decrypt() or wheels_right(key) < 4:
		return false
	GameState.set_flag("c2_decrypted")
	GameState.add_xp("electronics", 20)
	GameState.add_xp("rf", 20)
	GameState.add_journal("c2_plaintext", "The bursts, decrypted", "Key 7 3 1 2, a four digit shift. The message: %s" % PLAINTEXT, "clue")
	return true

## A hint that gets plainer the longer you have been stuck.
static func hint() -> String:
	if GameState.has_flag("rf_carrier_analysed") or GameState.has_flag("chapter1_complete"):
		return "Every fourth letter moves by the same amount. The carrier has counted the same four numbers since the first night."
	return "Every fourth letter moves by the same amount. Listen to what the carrier counts."

# ------------------------------------------------------------ survivor groups

## {ok, how}: whether you can talk to a group right now, and how.
static func reach(g: String) -> Dictionary:
	var d: Dictionary = GROUPS.get(g, {})
	if d.is_empty():
		return {"ok": false, "how": ""}
	if g == "mara":
		if NetworkManager.link_established("harbor"):
			return {"ok": true, "how": "Radio link to Harbor"}
		return {"ok": false, "how": "Needs the Harbor radio link"}
	if NpcManager.is_recruited(g):
		return {"ok": true, "how": "In your workshop crew"}
	var node := String(d["node"])
	if node != "" and NetGrid.connected(node):
		return {"ok": true, "how": "Over your network (%s)" % String(NetSites.site(node)["name"])}
	if Travel.area() == String(d["district"]):
		return {"ok": true, "how": "In person"}
	return {"ok": false, "how": "Connect %s, or travel to %s" % [String(NetSites.site(node)["name"]), RfManager.area_name(String(d["district"]))]}

static func dialogue_of(g: String) -> String:
	return "c2_view_" + g

static func heard(g: String) -> bool:
	return GameState.has_flag("dlg_" + dialogue_of(g))

static func heard_side(side: String) -> bool:
	return GameState.has_flag("c2_heard_" + side)

static func can_talk(g: String) -> bool:
	return (QuestManager.is_active(MISSIONS[2]) or QuestManager.is_completed(MISSIONS[2])) and bool(reach(g)["ok"])

static func talk(g: String) -> bool:
	if not can_talk(g):
		return false
	DialogueManager.start(dialogue_of(g))
	return true

# ------------------------------------------------------------ the decision

static func can_decide() -> bool:
	return QuestManager.is_active(MISSIONS[3]) and decision() == ""

## Applies the decision once. Returns a summary of what changed.
static func choose(choice: String) -> Dictionary:
	if decision() != "" or not (choice == "relink" or choice == "island"):
		return {"ok": false}
	NpcManager.set_decision("quorum", choice)
	var out := {"ok": true, "choice": choice}
	if choice == "relink":
		var dmg := SURGE_DAMAGE_PREPARED if GameState.has_flag("restored_substation") else SURGE_DAMAGE
		out["damage"] = dmg
		out["nodes_hit"] = NetGrid.surge(dmg)
		GameState.change_trust("mara", 10)
		GameState.change_trust("elena", 10)
		GameState.change_trust("leila", -10)
		GameState.change_trust("warden", -10)
		GameState.add_journal("c2_outcome", "We answered the sync", "The city feeders came back at once. %s The workshop now draws %d W from the city line." % [
			"The restored substation took the surge, and the network barely flickered." if dmg < SURGE_DAMAGE else "The surge ran through every node on the network. Some will need repairs.",
			int(RELINK_FEED_W)], "note")
		EventBus.power_changed.emit()
	else:
		GameState.change_trust("leila", 10)
		GameState.change_trust("warden", 10)
		GameState.change_trust("mara", -5)
		GameState.change_trust("elena", -10)
		for k in ISLAND_SUPPLIES.keys():
			var n := int(ISLAND_SUPPLIES[k])
			if InventoryManager.add(String(k), n) < n:
				InventoryManager.add_to_storage(String(k), n)
		GameState.add_journal("c2_outcome", "We held the city apart", "We sent HOLD. The guard stopped polling, the bursts went quiet and the network nodes wear more slowly. St. Agnes and the civil defence desk sent supplies. The carrier still counts.", "note")
	GameState.set_flag("c2_decided")
	start_part2()
	EventBus.rf_changed.emit()
	return out

# ------------------------------------------------------------ part two

static func _refresh_part2() -> void:
	if QuestManager.is_active("c2_05_brownout") and not GameState.has_flag("c2_nodes_ok") and nodes_ok():
		GameState.set_flag("c2_nodes_ok")
	if QuestManager.is_active("c2_06_node_five") and not GameState.has_flag("c2_burst5") and not NetGrid.connected_settlements().is_empty():
		GameState.set_flag("c2_burst5")
	if QuestManager.is_active("c2_07_east") and not GameState.has_flag("c2_aimed_east") and aimed_east():
		GameState.set_flag("c2_aimed_east")

## Built network nodes (the hub aside) below the Brownout threshold.
static func weak_nodes() -> Array:
	var out: Array = []
	for id in NetSites.ORDER:
		var sid := String(id)
		if NetGrid.is_built(sid) and NetGrid.condition(sid) < NODES_OK_PCT:
			out.append(sid)
	return out

static func nodes_ok() -> bool:
	return weak_nodes().is_empty()

static func aftermath() -> Array:
	return AFTERMATH.get(decision(), [])

static func aftermath_task(dlg: String) -> Dictionary:
	for t in aftermath():
		if String(t["dlg"]) == dlg:
			return t
	return {}

static func aftermath_done(t: Dictionary) -> bool:
	return GameState.has_flag(String(t["flag"]))

static func aftermath_open() -> bool:
	return QuestManager.is_active(String(AFTER_MISSION.get(decision(), "")))

## Talk to a group about its part-two task. Mara needs the Harbor link;
## the others are reached as in part one.
static func can_talk_after(t: Dictionary) -> bool:
	return aftermath_open() and not aftermath_done(t) and bool(reach(String(t["g"]))["ok"])

static func talk_after(t: Dictionary) -> bool:
	if not can_talk_after(t):
		return false
	DialogueManager.start(String(t["dlg"]))
	return true

# ---- node five's message

static func plaintext5() -> String:
	return String(PLAINTEXT5.get(decision(), PLAINTEXT5["island"]))

static func ciphertext5() -> String:
	return encrypt(plaintext5(), KEY5)

static func decrypted5() -> bool:
	return GameState.has_flag("c2_decrypted_5")

static func can_decrypt5() -> bool:
	return (QuestManager.is_active("c2_06_node_five") and GameState.has_flag("c2_burst5")) or decrypted5()

static func wheels5() -> Array:
	var w: Variant = GameState.world.get("c2_wheels5", [0, 0, 0, 0])
	if typeof(w) != TYPE_ARRAY or (w as Array).size() != 4:
		return [0, 0, 0, 0]
	var out: Array = []
	for v in w:
		out.append(posmod(int(v), 10))
	return out

static func set_wheel5(i: int, v: int) -> void:
	var w := wheels5()
	w[i] = posmod(v, 10)
	GameState.world["c2_wheels5"] = w
	try_key5(w)

static func preview5() -> String:
	return decrypt(ciphertext5(), wheels5())

static func try_key5(key: Array) -> bool:
	if decrypted5():
		return true
	if not can_decrypt5():
		return false
	for i in 4:
		if int(key[i]) != int(KEY5[i]):
			return false
	GameState.set_flag("c2_decrypted_5")
	GameState.add_xp("rf", 30)
	GameState.add_xp("electronics", 15)
	GameState.add_journal("c2_node_five", "Node five answers", "Key 0 3 1 2: the minute the lights went out. The message: %s" % plaintext5(), "clue")
	return true

static func hint5() -> String:
	return "This sender doesn't count the carrier's numbers. It counts the minute everything went dark."

# ---- carrier east

static func aimed_east() -> bool:
	if not NetworkManager.tower_online() or String(NetworkManager.tower_config.get("antenna", "")) != "yagi":
		return false
	var b := fposmod(float(NetworkManager.tower_config.get("bearing_deg", 0.0)), 360.0)
	return b >= EAST_MIN_DEG and b <= EAST_MAX_DEG

static func hour_now() -> int:
	return int(GameState.game_minutes + 360.0) % 1440 / 60

static func dawn() -> bool:
	var h := hour_now()
	return h >= DAWN_FROM and h < DAWN_TO

## Why the carrier can't be sent east yet ("" when it can).
static func east_blocker() -> String:
	if not QuestManager.is_active("c2_07_east"):
		return "Not yet."
	if not NetworkManager.tower_online():
		return "The tower needs to be repaired and powered (TOWER circuit on)."
	if String(NetworkManager.tower_config.get("antenna", "")) != "yagi":
		return "Mount the Yagi on the tower first."
	if not aimed_east():
		return "Aim the tower Yagi east, between %d and %d degrees (network console)." % [int(EAST_MIN_DEG), int(EAST_MAX_DEG)]
	if not dawn():
		return "Wait for dawn, %02d:00 to %02d:00. Resting passes three hours." % [DAWN_FROM, DAWN_TO]
	return ""

static func send_east() -> bool:
	if east_blocker() != "":
		return false
	GameState.set_flag("c2_aimed_east")
	GameState.set_flag("c2_sent_east")
	GameState.add_xp("rf", 40)
	GameState.add_xp("networking", 30)
	return true

# ---- Rivermouth's parcel

## Runs once a game hour (from Automation.tick). At 07:00, after Chapter 2,
## a parcel of parts from Rivermouth goes into workshop storage.
static func hourly(h: int) -> bool:
	if not complete() or posmod(h + 6, 24) != PARCEL_HOUR:
		return false
	var day := int(floor(float(h + 6) / 24.0))
	if int(GameState.world.get("rivermouth_day", -1)) >= day:
		return false
	GameState.world["rivermouth_day"] = day
	var got := parcel(day)
	var names: Array = []
	for k in got.keys():
		InventoryManager.add_to_storage(String(k), int(got[k]))
		names.append("%d %s" % [int(got[k]), Data.item_name(String(k))])
	EventBus.toast.emit("Rivermouth's morning parcel is in storage: %s." % ", ".join(names), "item")
	return true

## The parcel for a given day (deterministic).
static func parcel(day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("rivermouth#%d" % day)
	var out := {}
	for i in 3:
		var k: String = PARCEL_COMMON[rng.randi_range(0, PARCEL_COMMON.size() - 1)]
		out[k] = int(out.get(k, 0)) + rng.randi_range(1, 2)
	var r: String = PARCEL_RARE[rng.randi_range(0, PARCEL_RARE.size() - 1)]
	out[r] = int(out.get(r, 0)) + 1
	return out

## Extra watts on the workshop's city line after a relink.
static func feed_bonus_w() -> float:
	return RELINK_FEED_W if relinked() else 0.0

## Multiplier on network node wear.
static func wear_mult() -> float:
	return ISLAND_WEAR if islanded() else 1.0

## The line the HUD shows when no mission is active.
static func free_roam_text() -> String:
	if complete():
		return "Chapter 2 complete. Rivermouth answers in the east, and seven more nodes are out there."
	if decision() != "":
		return "Chapter 2, part two: the 104.3 transmission (Workshop menu) shows what's next."
	if started():
		return "Chapter 2 is under way. The 104.3 transmission (Workshop menu) shows where it stands."
	if available():
		return "Chapter 1 complete. Optional: the 104.3 transmission (Workshop menu) begins Chapter 2."
	return "Chapter 1 complete. Explore, research and tune your network."
