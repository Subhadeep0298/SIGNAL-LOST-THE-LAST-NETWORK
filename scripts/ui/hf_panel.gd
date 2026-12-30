## The short wave set (Chapter 4): choose a city, a band and where the beam
## points, and see whether the sky will carry the call at this hour.
extends GamePanel

signal station_requested(panel: String, args: Dictionary)
signal return_requested

var city := ""
var band := "40m"
var beam := 0.0
var list: VBoxContainer
var dial: DfDial
var info: VBoxContainer
var band_row: HBoxContainer
var _msg := ""

func _ready() -> void:
	panel_margin = 16
	setup("Short wave", "")
	var h := UITheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	var left := UITheme.vbox(8)
	left.custom_minimum_size.x = 330
	h.add_child(left)
	list = UITheme.vbox(8)
	var sc := UITheme.scroll(list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sc)
	var mid := UITheme.vbox(8)
	h.add_child(mid)
	mid.add_child(UITheme.label("Beam (drag to turn)", 16, UITheme.DIM))
	dial = DfDial.new()
	dial.custom_minimum_size = Vector2(270, 270)
	dial.bearing_changed.connect(func(d: float):
		beam = d
		_msg = ""
		_refresh_info())
	mid.add_child(dial)
	var right := UITheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	band_row = UITheme.hbox(8)
	right.add_child(band_row)
	info = UITheme.vbox(8)
	var sc2 := UITheme.scroll(info)
	sc2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sc2)
	for id in Saga.NODE_ORDER:
		if not Saga.contacted(id):
			city = id
			break
	if city == "":
		city = Saga.NODE_ORDER[0]
	_refresh()

func _refresh() -> void:
	subtitle_label.visible = true
	subtitle_label.text = "%s  ·  %d of nine nodes answer" % [GameState.clock_string(), Saga.nodes_answered()]
	UITheme.clear(list)
	for id in Saga.NODE_ORDER:
		var nid: String = id
		var d: Dictionary = Saga.NODES[nid]
		var name := String(d["city"]) if Saga.contacted(nid) else "Node %s" % nid
		var b := UITheme.button("%s  ·  %d km" % [name, int(d["km"])] + ("  ·  on the air" if Saga.contacted(nid) else ""), func():
			city = nid
			_msg = ""
			_refresh(), 0, nid == city)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 62
		list.add_child(b)
	UITheme.clear(band_row)
	for bid in HfBand.BAND_ORDER:
		var k: String = bid
		var bb := UITheme.button(String(HfBand.BANDS[k]["name"]), func():
			band = k
			_msg = ""
			_refresh(), 0, k == band)
		bb.custom_minimum_size.y = 62
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		band_row.add_child(bb)
	_refresh_info()

func _refresh_info() -> void:
	UITheme.clear(info)
	var d: Dictionary = Saga.NODES[city]
	var p := Saga.hf_path(city, band, beam)
	info.add_child(UITheme.label("Bearing %d°, distance %d km, %s" % [int(d["bearing"]), int(d["km"]), "one hop off the sky" if HfBand.hops(float(d["km"])) == 1 else "%d hops off the sky" % HfBand.hops(float(d["km"]))], 17, UITheme.TEXT, true))
	info.add_child(UITheme.label("Band: %.1f MHz.  Highest usable frequency now: %.1f MHz." % [float(HfBand.BANDS[band]["mhz"]), float(p["muf"])], 17, UITheme.TEXT if p["open"] else UITheme.WARN, true))
	if p["open"]:
		info.add_child(UITheme.label("Expected signal: %.0f dB (needs %d)" % [float(p["snr"]), int(HfBand.NEED_SNR)], 17, UITheme.GOOD if p["ok"] else UITheme.WARN, true))
	var why := Saga.hf_blocker()
	if why == "":
		why = String(p["why"])
	if why != "":
		info.add_child(UITheme.label(why, 16, UITheme.YELLOW, true))
	if _msg != "":
		info.add_child(UITheme.label(_msg, 17, UITheme.ORANGE, true))
	var done := Saga.contacted(city)
	var call := UITheme.button("Already in touch" if done else "Call CQ", call_city, 0, true)
	call.custom_minimum_size.y = 66
	call.disabled = done or Saga.hf_blocker() != ""
	info.add_child(call)
	var wait := UITheme.button("Wait two hours", func():
		ResourceManager.pass_time(120.0)
		_msg = ""
		_refresh())
	wait.custom_minimum_size.y = 62
	info.add_child(wait)

func call_city() -> void:
	var r := Saga.hf_path(city, band, beam)
	if r["ok"] and Saga.hf_blocker() == "":
		close_panel()
		Saga.hf_call(city, band, beam)
		return
	AudioManager.play_sfx("radio_static", -8.0)
	_msg = "You call for ten minutes. Nothing comes back but the sound of the sky."
	_refresh_info()
