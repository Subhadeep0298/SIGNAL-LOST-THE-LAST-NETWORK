## Survivors: who you have met, who is present where, relationships, trading,
## gifts, recruitment and the effects recruited specialists have on the game.
## Relationship values live in GameState.trust (-100..100) next to Mara's.
extends Node

## What each recruited specialist changes. Checked through has_perk().
const PERKS := {
	"bench_assist": "Helps at the electronics bench: builds give 25% more electronics XP, and she can strip circuit board scrap into working parts.",
	"infrastructure_repair": "Repairs damaged infrastructure. Starts with the fallen power line on your street, which then feeds the workshop battery day and night.",
	"channel_monitor": "Keeps a watch on the radio: every receiver you use gains 1.5 dB of sensitivity.",
	"field_medic": "Treats you when you rest (health back to full) and makes first aid kits twice as effective.",
	"scout": "Knows the city: hidden places show up on the travel map, and travel costs less energy.",
	"organizer": "Coordinates settlements: unlocks harder contracts with better rewards.",
}
const VALUE_BY_RARITY := [2, 5, 12, 30]
const SALVAGE_TABLE := ["resistor_220", "resistor_10k", "capacitor_ceramic", "capacitor_ceramic", "led_red",
	"transistor_npn", "diode_germanium", "inductor_coil", "relay", "voltage_regulator"]

var met: Array = []
var recruited: Array = []
var decisions: Dictionary = {}
## trader id -> {"stock": {}, "credit": int, "day": int}
var trade: Dictionary = {}
## npc id -> in-game day of the last gift
var gift_day: Dictionary = {}
var _pending_panel: Dictionary = {}

func reset_new_game() -> void:
	met = []
	recruited = []
	decisions = {}
	trade = {}
	gift_day = {}
	_pending_panel = {}

# ------------------------------------------------------------ lookups

func survivors() -> Array:
	var out: Array = []
	for id in Data.characters.keys():
		var c: CharacterData = Data.character(id)
		if c.is_survivor():
			out.append(String(id))
	out.sort()
	return out

func is_met(id: String) -> bool:
	return met.has(id)

func is_recruited(id: String) -> bool:
	return recruited.has(id)

func has_perk(perk: String) -> bool:
	for id in recruited:
		var c: CharacterData = Data.character(id)
		if c and c.perk == perk:
			return true
	return false

## Where the survivor is right now ("" when they haven't shown up yet).
func area_of(id: String) -> String:
	var c: CharacterData = Data.character(id)
	if c == null or not c.is_survivor():
		return ""
	if is_recruited(id):
		return "workshop"
	if not Cond.check(c.appear_if):
		return ""
	return c.home

func present_in(area: String) -> Array:
	var out: Array = []
	for id in survivors():
		if area_of(id) == area:
			out.append(id)
	return out

func position_of(id: String) -> Vector3:
	var c: CharacterData = Data.character(id)
	return c.work_spot if is_recruited(id) else c.spot

func relation(id: String) -> int:
	return int(GameState.trust.get(id, 0))

static func relation_label(v: int) -> String:
	if v < 0:
		return "Wary"
	if v < 20:
		return "Stranger"
	if v < 50:
		return "Friendly"
	if v < 80:
		return "Trusted"
	return "Close"

# ------------------------------------------------------------ talking

func dialogue_for(id: String) -> String:
	var c: CharacterData = Data.character(id)
	if c == null:
		return ""
	for t in c.talks:
		if Cond.check(t.get("if")) and Data.dialogue(String(t["dialogue"])) != null:
			return String(t["dialogue"])
	return ""

func talk(id: String) -> bool:
	var d := dialogue_for(id)
	if d == "":
		return false
	if not met.has(id):
		met.append(id)
		GameState.set_flag("met_" + id)
		EventBus.npcs_changed.emit()
	DialogueManager.start(d)
	return true

func bark(id: String) -> String:
	var c: CharacterData = Data.character(id)
	if c == null:
		return ""
	var options: Array = []
	for b in c.barks:
		if Cond.check(b.get("if")):
			options.append(String(b["text"]))
	return "" if options.is_empty() else options[randi() % options.size()]

func set_decision(key: String, value: String) -> void:
	decisions[key] = value
	GameState.set_flag("decision_%s_%s" % [key, value])

func request_panel(panel: String, arg: String) -> void:
	_pending_panel = {"panel": panel, "arg": arg}

## The panel a conversation asked to open when it ends (consumed once).
func take_pending_panel() -> Dictionary:
	var p := _pending_panel
	_pending_panel = {}
	return p

## Dialogue actions owned by this manager. Returns false if unknown.
func run_action(p: PackedStringArray) -> bool:
	match p[0]:
		"story":
			return Story.run_action(p)
		"saga":
			return Saga.run_action(p)
		"salvage":
			salvage()
			return true
		"repair_power_line":
			GameState.set_flag("power_line_repaired")
			EventBus.toast.emit("Tomas splices the fallen line. The street feed is live again.", "mission")
			EventBus.power_changed.emit()
			return true
	return false

# ------------------------------------------------------------ recruitment

func can_recruit(id: String) -> bool:
	var c: CharacterData = Data.character(id)
	return c != null and c.recruitable and not is_recruited(id) and Cond.check(c.recruit_if)

func recruit(id: String) -> bool:
	var c: CharacterData = Data.character(id)
	if c == null or not c.recruitable or is_recruited(id):
		return false
	recruited.append(id)
	if not met.has(id):
		met.append(id)
	GameState.set_flag("recruited_" + id)
	GameState.add_xp("communication", 25)
	AudioManager.play_sfx("quest_complete", -4.0)
	EventBus.toast.emit("%s joined you at the workshop. %s" % [c.display_name, _perk_short(c.perk)], "levelup")
	EventBus.npc_recruited.emit(id)
	EventBus.npcs_changed.emit()
	EventBus.network_changed.emit()
	EventBus.power_changed.emit()
	return true

func _perk_short(perk: String) -> String:
	return String(PERKS.get(perk, "")).get_slice(":", 0).get_slice(".", 0) + "."

# ------------------------------------------------------------ specialist effects

func build_xp_mult() -> float:
	return 1.25 if has_perk("bench_assist") else 1.0

func receiver_bonus_db() -> float:
	return (1.5 if has_perk("channel_monitor") else 0.0) + Saga.receiver_bonus_db()

func street_feed_watts() -> float:
	var w := 0.0
	if GameState.has_flag("power_line_repaired"):
		w = 90.0 if GameState.has_flag("restored_substation") else 45.0
	return w + Story.feed_bonus_w() + Saga.feed_bonus_w()

func first_aid_mult() -> float:
	return 2.0 if has_perk("field_medic") else 1.0

## Asha strips 2 circuit board scrap into one useful part.
func salvage() -> String:
	if not InventoryManager.consume_all({"circuit_board_scrap": 2}):
		EventBus.toast.emit("Salvage needs 2 circuit board scrap.", "warning")
		return ""
	var id: String = SALVAGE_TABLE[randi() % SALVAGE_TABLE.size()]
	if InventoryManager.add(id, 1) == 0:
		InventoryManager.add_to_storage(id, 1)
	AudioManager.play_sfx("solder", -6.0)
	EventBus.toast.emit("Salvaged: %s" % Data.item_name(id), "item")
	return id

# ------------------------------------------------------------ gifts

func can_gift(id: String) -> bool:
	return int(gift_day.get(id, -1)) != GameState.day()

func gift(id: String, item_id: String) -> int:
	var c: CharacterData = Data.character(id)
	if c == null or not can_gift(id) or InventoryManager.total_count(item_id) <= 0:
		return 0
	InventoryManager.consume_all({item_id: 1})
	var amount := 8 if c.likes.has(item_id) else 2
	GameState.change_trust(id, amount)
	gift_day[id] = GameState.day()
	EventBus.toast.emit("%s %s the %s." % [c.display_name, "is glad of" if amount > 2 else "accepts", Data.item_name(item_id)], "info")
	EventBus.npcs_changed.emit()
	return amount

# ------------------------------------------------------------ trading

func item_value(item_id: String) -> int:
	var it: ItemData = Data.item(item_id)
	if it == null or it.category == ItemData.Category.NOTE or it.category == ItemData.Category.DEVICE:
		return 0
	return VALUE_BY_RARITY[it.rarity]

## Price to buy from a trader: margin shrinks as they trust you.
func buy_price(trader: String, item_id: String) -> int:
	var margin := clampf(1.6 - relation(trader) / 200.0, 1.15, 1.6)
	return maxi(1, int(ceil(item_value(item_id) * margin)))

func trader_state(trader: String) -> Dictionary:
	var c: CharacterData = Data.character(trader)
	if c == null:
		return {}
	var st: Dictionary = trade.get(trader, {})
	if st.is_empty() or int(st.get("day", -1)) < GameState.day():
		var credit := int(st.get("credit", 0))
		st = {"stock": c.stock.duplicate(), "credit": credit, "day": GameState.day()}
		trade[trader] = st
	return st

func sell(trader: String, item_id: String) -> bool:
	var v := item_value(item_id)
	if v <= 0 or InventoryManager.count(item_id) <= 0:
		return false
	InventoryManager.remove(item_id, 1)
	var st := trader_state(trader)
	st["credit"] = int(st["credit"]) + v
	AudioManager.play_sfx("pickup", -6.0, 0.1)
	EventBus.npcs_changed.emit()
	return true

func buy(trader: String, item_id: String) -> bool:
	var st := trader_state(trader)
	var stock: Dictionary = st["stock"]
	var price := buy_price(trader, item_id)
	if int(stock.get(item_id, 0)) <= 0 or int(st["credit"]) < price:
		return false
	if InventoryManager.add(item_id, 1) == 0:
		EventBus.toast.emit("Your backpack is full.", "warning")
		return false
	stock[item_id] = int(stock[item_id]) - 1
	if stock[item_id] <= 0:
		stock.erase(item_id)
	st["credit"] = int(st["credit"]) - price
	GameState.set_flag("traded_" + trader)
	AudioManager.play_sfx("pickup", -4.0, 0.1)
	EventBus.npcs_changed.emit()
	return true

# ------------------------------------------------------------ save

func get_save_data() -> Dictionary:
	return {"met": met, "recruited": recruited, "decisions": decisions, "trade": trade, "gift_day": gift_day}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	for id in d.get("met", []):
		met.append(String(id))
	for id in d.get("recruited", []):
		if Data.character(String(id)) != null:
			recruited.append(String(id))
	decisions = d.get("decisions", {})
	trade = d.get("trade", {})
	gift_day = d.get("gift_day", {})
