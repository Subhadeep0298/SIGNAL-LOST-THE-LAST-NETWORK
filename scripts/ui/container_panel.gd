## Loot screen for a world container: take items one at a time or all at once.
extends GamePanel

var list: VBoxContainer
var cid := ""
var info: Label

func _ready() -> void:
	cid = args.get("id", "")
	var def: Dictionary = LootTables.container_def(cid)
	if def.is_empty():
		def = {"name": "Container"}
	setup(def["name"], "Choose what is worth carrying. Backpack space is limited.")
	info = UITheme.label("", 17, UITheme.DIM)
	content.add_child(info)
	list = UITheme.vbox(8)
	content.add_child(UITheme.scroll(list))
	var bottom := UITheme.hbox(10)
	bottom.add_child(UITheme.spacer())
	bottom.add_child(UITheme.button("Take all", _take_all, 200, true))
	content.add_child(bottom)
	_refresh()

func _refresh() -> void:
	UITheme.clear(list)
	info.text = "Backpack: %d / %d slots" % [InventoryManager.slots_used(), InventoryManager.capacity()]
	var c := LootTables.contents(cid)
	if c.is_empty():
		list.add_child(UITheme.label("Empty. You've taken everything useful.", 19, UITheme.DIM))
		list.add_child(UITheme.label(_restock_text(), 17, UITheme.DIM, true))
		return
	for id in c.keys():
		var it := Data.item(id)
		var row := UITheme.card(Color(0.07, 0.1, 0.16), Color(0, 0, 0, 0), 10)
		var h := UITheme.hbox(14)
		row.add_child(h)
		h.add_child(SchematicDraw.ItemIcon.new(it, 52))
		var v := UITheme.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UITheme.label("%s  x%d" % [it.display_name, int(c[id])], 20))
		v.add_child(UITheme.label("%s  ·  %s" % [it.rarity_name(), it.description], 15, it.rarity_color(), true))
		h.add_child(v)
		h.add_child(UITheme.button("Take", func(): _take(id), 120))
		list.add_child(row)

func _restock_text() -> String:
	if not Resupply.enabled():
		return "Supply respawn is off (Settings)."
	if Resupply.base_items(cid).is_empty():
		return "Nothing here will turn up again."
	var m := Resupply.minutes_left(cid)
	if m < 0.0:
		return "Supplies turn up here again over time."
	return "Fresh supplies should turn up here in about %d h %02d min." % [int(m) / 60, int(m) % 60]

func _take(id: String) -> void:
	var c := LootTables.contents(cid)
	var n := int(c.get(id, 0))
	var got := InventoryManager.add(id, n)
	if got > 0:
		AudioManager.play_sfx("pickup", -4.0, 0.1)
		GameState.add_xp("exploration", 3 * got)
	c[id] = n - got
	if c[id] <= 0:
		c.erase(id)
	_refresh()

func _take_all() -> void:
	for id in LootTables.contents(cid).keys().duplicate():
		_take(id)
