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
## All state lives in flags, story decisions and missions, which every save
## already keeps, so saves from before 0.11 load unchanged.
class_name Story
extends RefCounted

const MISSIONS := ["c2_01_echoes", "c2_02_key", "c2_03_voices", "c2_04_quorum"]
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

# ------------------------------------------------------------ state

static func available() -> bool:
	return GameState.has_flag("chapter1_complete") and not started()

static func started() -> bool:
	return QuestManager.is_active(MISSIONS[0]) or QuestManager.is_completed(MISSIONS[0])

static func complete() -> bool:
	return GameState.has_flag("chapter2_complete")

static func decision() -> String:
	return String(NpcManager.decisions.get("quorum", ""))

static func relinked() -> bool:
	return decision() == "relink"

static func islanded() -> bool:
	return decision() == "island"

## The mission in progress, or "" (none started, or all done).
static func current_mission() -> String:
	for id in MISSIONS:
		if QuestManager.is_active(id):
			return id
	return ""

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
	EventBus.rf_changed.emit()
	return out

## Extra watts on the workshop's city line after a relink.
static func feed_bonus_w() -> float:
	return RELINK_FEED_W if relinked() else 0.0

## Multiplier on network node wear.
static func wear_mult() -> float:
	return ISLAND_WEAR if islanded() else 1.0

## The line the HUD shows when no mission is active.
static func free_roam_text() -> String:
	if complete() or decision() != "":
		return "Chapter 2 complete. The carrier still counts, and eight more nodes are out there."
	if started():
		return "Chapter 2 is under way. The 104.3 transmission (Workshop menu) shows where it stands."
	if available():
		return "Chapter 1 complete. Optional: the 104.3 transmission (Workshop menu) begins Chapter 2."
	return "Chapter 1 complete. Explore, research and tune your network."
