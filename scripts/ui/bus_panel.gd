## Level B's emergency power board (Chapter 5): bring six loads up in an
## order the small generator survives. Starting a motor or a power supply
## takes far more than running it.
extends GamePanel

var body: VBoxContainer
var _msg := "The board is dark. The generator can carry it, if nothing asks for too much at once."
var _bad := false

func _ready() -> void:
	panel_margin = 16
	setup("Emergency power board", "Generator: %d W, start-up surge included" % Saga.BUS_LIMIT)
	body = UITheme.vbox(8)
	var sc := UITheme.scroll(body)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sc)
	_rebuild()

func _rebuild() -> void:
	UITheme.clear(body)
	var on := Saga.bus()
	var done := GameState.has_flag("c5_power_on")
	var used := Saga.bus_load(on)
	body.add_child(UITheme.label("Running load: %d W  ·  room left: %d W" % [used, Saga.BUS_LIMIT - used], 19, UITheme.TEXT))
	var bar := UITheme.bar(UITheme.CYAN, 100.0 * used / Saga.BUS_LIMIT, 20)
	body.add_child(bar)
	body.add_child(UITheme.label(_msg, 17, UITheme.WARN if _bad else UITheme.GOOD, true))
	for id in Saga.BUS_ORDER:
		var k: String = id
		var d: Dictionary = Saga.BUS[k]
		var row := UITheme.hbox(12)
		body.add_child(row)
		var info := UITheme.vbox(0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UITheme.label("%s  ·  start %d W, run %d W" % [String(d["name"]), int(d["start"]), int(d["run"])], 18, UITheme.GOOD if on.has(k) else UITheme.TEXT))
		info.add_child(UITheme.label(String(d["text"]), 15, UITheme.DIM, true))
		var b := UITheme.button("Switch off" if on.has(k) else "Switch on", func(): flip(k), 180, not on.has(k))
		b.custom_minimum_size.y = 62
		b.disabled = done
		row.add_child(b)

func flip(id: String) -> void:
	var r := Saga.bus_switch(id)
	_msg = String(r["text"])
	_bad = not r["ok"]
	AudioManager.play_sfx("spark" if r.get("trip", false) else ("beep_err" if _bad else "relay_click"), -4.0)
	if r.get("done", false):
		AudioManager.play_sfx("power_on")
		close_panel()
		return
	_rebuild()
