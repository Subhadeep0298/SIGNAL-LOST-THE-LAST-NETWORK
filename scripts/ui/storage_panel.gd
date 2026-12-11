## Workshop component storage: move items between backpack and storage.
## The bench and research desk draw from both automatically.
extends GamePanel

var bag_col: VBoxContainer
var store_col: VBoxContainer
var bag_title: Label

func _ready() -> void:
	setup("Component Storage", "The bench and research desk use parts from here and your backpack")
	var h := UITheme.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	var left := UITheme.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_title = UITheme.label("", 20, UITheme.ORANGE)
	left.add_child(bag_title)
	bag_col = UITheme.vbox(6)
	left.add_child(UITheme.scroll(bag_col))
	left.add_child(UITheme.button("Store all parts & materials", func():
		InventoryManager.store_all_materials()
		_refresh(), 0, true))
	h.add_child(left)
	var right := UITheme.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(UITheme.label("WORKSHOP STORAGE", 20, UITheme.CYAN))
	store_col = UITheme.vbox(6)
	right.add_child(UITheme.scroll(store_col))
	h.add_child(right)
	_refresh()

func _row(id: String, n: int, to_storage: bool) -> Control:
	var it := Data.item(id)
	var row := UITheme.card(Color(0.07, 0.1, 0.16), Color(0, 0, 0, 0), 8)
	var h := UITheme.hbox(10)
	row.add_child(h)
	h.add_child(SchematicDraw.ItemIcon.new(it, 44))
	var l := UITheme.label("%s  x%d" % [it.display_name, n], 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	if to_storage:
		h.add_child(UITheme.button("Store", func():
			InventoryManager.store(id, InventoryManager.count(id))
			_refresh(), 100))
	else:
		h.add_child(UITheme.button("Take 1", func():
			InventoryManager.retrieve(id, 1)
			_refresh(), 100))
	return row

func _refresh() -> void:
	UITheme.clear(bag_col)
	UITheme.clear(store_col)
	bag_title.text = "BACKPACK  %d/%d" % [InventoryManager.slots_used(), InventoryManager.capacity()]
	for id in InventoryManager.bag.keys():
		bag_col.add_child(_row(id, InventoryManager.count(id), true))
	var ids := InventoryManager.storage.keys()
	ids.sort()
	for id in ids:
		store_col.add_child(_row(id, InventoryManager.storage_count(id), false))
	if ids.is_empty():
		store_col.add_child(UITheme.label("Storage is empty.", 18, UITheme.DIM))
