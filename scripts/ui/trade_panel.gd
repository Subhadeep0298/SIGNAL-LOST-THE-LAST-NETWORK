## Barter with a trader: sell items from the backpack for credit, spend credit
## on the trader's stock. Prices improve as the trader trusts you.
extends GamePanel

var trader := ""
var info: Label
var sell_list: VBoxContainer
var buy_list: VBoxContainer

func _ready() -> void:
	trader = String(args.get("npc", args.get("id", "ravi")))
	var c: CharacterData = Data.character(trader)
	setup("Trade with %s" % (c.display_name if c else trader), "Sell things you don't need for credit, then spend it on stock. Stock refreshes each day.")
	info = UITheme.label("", 18, UITheme.CYAN)
	content.add_child(info)
	var h := UITheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	h.add_child(_column("Your backpack", func(v): sell_list = v))
	h.add_child(_column("%s's stock" % (c.display_name.get_slice(" ", 0) if c else "Trader"), func(v): buy_list = v))
	EventBus.npcs_changed.connect(_refresh)
	EventBus.inventory_changed.connect(_refresh)
	_refresh()

func _column(title: String, assign: Callable) -> Control:
	var col := UITheme.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UITheme.label(title, 20))
	var v := UITheme.vbox(6)
	assign.call(v)
	col.add_child(UITheme.scroll(v))
	return col

func _refresh() -> void:
	if not is_instance_valid(sell_list):
		return
	var st := NpcManager.trader_state(trader)
	var rel := NpcManager.relation(trader)
	info.text = "Credit: %d   ·   %s (%d)   ·   Backpack %d / %d" % [int(st.get("credit", 0)), NpcManager.relation_label(rel), rel,
		InventoryManager.slots_used(), InventoryManager.capacity()]
	UITheme.clear(sell_list)
	var ids := InventoryManager.bag.keys()
	ids.sort()
	var any := false
	for id in ids:
		var v := NpcManager.item_value(id)
		if v <= 0:
			continue
		any = true
		sell_list.add_child(_row(id, InventoryManager.count(id), "Sell +%d" % v, func(): NpcManager.sell(trader, id), true))
	if not any:
		sell_list.add_child(UITheme.label("Nothing here a trader wants.", 17, UITheme.DIM, true))
	UITheme.clear(buy_list)
	var stock: Dictionary = st.get("stock", {})
	if stock.is_empty():
		buy_list.add_child(UITheme.label("Sold out until tomorrow.", 17, UITheme.DIM, true))
	var keys := stock.keys()
	keys.sort()
	for id in keys:
		var price := NpcManager.buy_price(trader, id)
		var ok := int(st.get("credit", 0)) >= price
		buy_list.add_child(_row(id, int(stock[id]), "Buy %d" % price, func():
			if not NpcManager.buy(trader, id):
				AudioManager.play_sfx("beep_err", -8.0), ok))

func _row(id: String, n: int, label: String, cb: Callable, enabled: bool) -> Control:
	var it := Data.item(id)
	var row := UITheme.card(Color(0.07, 0.1, 0.16), Color(0, 0, 0, 0), 8)
	var h := UITheme.hbox(10)
	row.add_child(h)
	h.add_child(SchematicDraw.ItemIcon.new(it, 44))
	var v := UITheme.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UITheme.label("%s  x%d" % [it.display_name, n], 18))
	v.add_child(UITheme.label(it.rarity_name(), 14, it.rarity_color()))
	h.add_child(v)
	var b := UITheme.button(label, cb, 130)
	b.disabled = not enabled
	h.add_child(b)
	return row
