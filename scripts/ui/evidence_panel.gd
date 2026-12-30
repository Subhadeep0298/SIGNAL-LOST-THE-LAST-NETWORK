## The incident room wall (Chapter 5): six cards, each proved by a note
## found somewhere in the city, to be put in the order they happened.
extends GamePanel

var body: VBoxContainer
var _msg := ""

func _ready() -> void:
	panel_margin = 16
	setup("Incident room wall", "Put the night in order, first at the top")
	body = UITheme.vbox(8)
	var sc := UITheme.scroll(body)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sc)
	_rebuild()

func _rebuild() -> void:
	UITheme.clear(body)
	var done := GameState.has_flag("c5_timeline")
	var order: Array = Saga.night_ids() if done else Saga.night_order()
	for i in order.size():
		var id := String(order[i])
		var e := Saga.night_event(id)
		var known := GameState.has_flag(String(e["flag"]))
		var row := UITheme.hbox(10)
		body.add_child(row)
		var num := UITheme.label(str(i + 1), 28, UITheme.ORANGE)
		num.custom_minimum_size.x = 34
		row.add_child(num)
		var info := UITheme.vbox(0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UITheme.label(String(e["text"]), 18, UITheme.TEXT, true))
		info.add_child(UITheme.label(_proof(e) if known else "A guess. The proof is %s." % String(e["where"]), 15, UITheme.GOOD if known else UITheme.WARN, true))
		if done:
			continue
		var up := UITheme.button("Up", func(): _move(id, -1), 90)
		up.custom_minimum_size.y = 62
		up.disabled = i == 0
		row.add_child(up)
		var down := UITheme.button("Down", func(): _move(id, 1), 90)
		down.custom_minimum_size.y = 62
		down.disabled = i == order.size() - 1
		row.add_child(down)
	if _msg != "":
		body.add_child(UITheme.label(_msg, 18, UITheme.YELLOW, true))
	if not done:
		var b := UITheme.button("That's the order", check_order, 260, true)
		b.custom_minimum_size.y = 64
		body.add_child(b)

## The first line of the note that proves a card.
func _proof(e: Dictionary) -> String:
	var n := Travel.note_def(String(e["flag"]).trim_prefix("read_"))
	return "%s: %s" % [String(n.get("title", "")), String(n.get("body", ""))]

func _move(id: String, by: int) -> void:
	Saga.night_move(id, by)
	AudioManager.play_sfx("tool_use", -10.0)
	_rebuild()

func check_order() -> void:
	var r := Saga.night_check()
	_msg = String(r["text"])
	if r["ok"]:
		close_panel()
		return
	AudioManager.play_sfx("beep_err", -6.0)
	_rebuild()
