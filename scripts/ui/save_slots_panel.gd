## Save / load / new-game slot picker. args.mode = "save" | "load" | "new"
extends GamePanel

signal slot_chosen(slot: String, player_name: String)

var list: VBoxContainer
var name_edit: LineEdit
var mode := "load"
var confirm_slot := ""
var confirm_delete := ""

func _ready() -> void:
	mode = args.get("mode", "load")
	var titles := {"save": "Save Game", "load": "Load Game", "new": "New Game"}
	setup(titles[mode], "3 manual slots + autosave · saves are checksummed and backed up")
	if mode == "new":
		var row := UITheme.hbox(12)
		row.add_child(UITheme.label("Engineer's name:", 20))
		name_edit = LineEdit.new()
		name_edit.text = "Kai"
		name_edit.max_length = 16
		name_edit.custom_minimum_size = Vector2(300, 52)
		row.add_child(name_edit)
		content.add_child(row)
	list = UITheme.vbox(10)
	content.add_child(UITheme.scroll(list))
	_refresh()

func _refresh() -> void:
	UITheme.clear(list)
	for slot in SaveManager.SLOTS:
		if slot == "auto" and mode != "load":
			continue
		var info := SaveManager.slot_info(slot)
		var card := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER if slot != confirm_slot else UITheme.WARN, 14)
		var h := UITheme.hbox(14)
		card.add_child(h)
		var v := UITheme.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UITheme.label("AUTOSAVE" if slot == "auto" else "SLOT %s" % slot, 16, UITheme.DIM))
		var empty := info.is_empty()
		if empty:
			v.add_child(UITheme.label("Empty", 20, UITheme.DIM))
		elif info.get("corrupt", false):
			v.add_child(UITheme.label("Damaged save (no valid backup)", 20, UITheme.BAD))
		else:
			var pt := int(info.get("play_time", 0))
			v.add_child(UITheme.label("%s  ·  Chapter %d  ·  %s" % [info.get("player_name", "?"), int(info.get("chapter", 1)), info.get("mission", "")], 20))
			v.add_child(UITheme.label("%s  ·  played %dh %02dm  ·  saved %s%s" % [info.get("clock", ""), pt / 3600, (pt / 60) % 60, info.get("date", ""), "  (restored from backup)" if info.get("recovered", false) else ""], 15, UITheme.DIM))
		var label := ""
		var enabled := true
		match mode:
			"save":
				label = "Overwrite" if not empty else "Save here"
			"load":
				label = "Load"
				enabled = not empty and not info.get("corrupt", false)
			"new":
				label = "Start here" if empty else "Overwrite & start"
		if slot == confirm_slot:
			label = "Confirm overwrite?"
		var b := UITheme.button(label, func(): _choose(slot, empty), 220, true)
		b.disabled = not enabled
		h.add_child(b)
		if not empty and slot != "auto" and mode != "save":
			# Two taps to delete: a save is hours of play.
			var del := UITheme.button("Sure? Delete" if confirm_delete == slot else "Delete", func():
				if confirm_delete != slot:
					confirm_delete = slot
					confirm_slot = ""
				else:
					SaveManager.delete_slot(slot)
					confirm_delete = ""
					AudioManager.play_sfx("power_off", -8.0)
				_refresh(), 140)
			if confirm_delete == slot:
				del.add_theme_color_override("font_color", UITheme.BAD)
			h.add_child(del)
		list.add_child(card)

func _choose(slot: String, empty: bool) -> void:
	if not empty and mode != "load" and confirm_slot != slot:
		confirm_slot = slot
		confirm_delete = ""
		_refresh()
		return
	var nm := name_edit.text.strip_edges() if name_edit else ""
	if mode == "save":
		SaveManager.save_game(slot)
		confirm_slot = ""
		_refresh()
		return
	slot_chosen.emit(slot, nm)
	queue_free()
