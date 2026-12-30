## City travel map: pick a district, see what it costs to walk there and how
## much of it you've explored, then go. Locked places say what opens them.
extends GamePanel

signal travel_requested(id: String)

var map: TravelMap
var name_l: Label
var state_l: Label
var desc_l: Label
var cost_l: Label
var prog_l: Label
var go_btn: Button
var list: VBoxContainer
var selected := ""

func _ready() -> void:
	setup("City travel map", "Walking takes time and energy. Search every district; each one hides something.")
	var h := UITheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	map = TravelMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_stretch_ratio = 1.25
	map.custom_minimum_size = Vector2(420, 360)
	map.picked.connect(_select)
	h.add_child(map)
	var right := UITheme.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	var info := UITheme.card(Color(0.07, 0.1, 0.16), Color(0, 0, 0, 0), 12)
	right.add_child(info)
	var iv := UITheme.vbox(4)
	info.add_child(iv)
	name_l = UITheme.label("", 24, UITheme.ORANGE)
	state_l = UITheme.label("", 16, UITheme.CYAN, true)
	desc_l = UITheme.label("", 16, UITheme.TEXT, true)
	cost_l = UITheme.label("", 16, UITheme.YELLOW, true)
	prog_l = UITheme.label("", 15, UITheme.DIM, true)
	for l in [name_l, state_l, desc_l, cost_l, prog_l]:
		iv.add_child(l)
	var btns := UITheme.hbox(10)
	right.add_child(btns)
	go_btn = UITheme.button("Travel here", func(): _go(selected), 220, true)
	btns.add_child(go_btn)
	if Travel.in_district():
		btns.add_child(UITheme.button("Return home", func(): _go(Travel.HOME), 200))
	list = UITheme.vbox(6)
	right.add_child(UITheme.scroll(list))
	_build_list()
	var first := Travel.area()
	if first == Travel.HOME:
		for id in Travel.ids():
			if Travel.unlocked(id) and not GameState.has_flag("visited_" + id):
				first = id
				break
		if first == Travel.HOME:
			first = Travel.ids()[0]
	_select(first)

func _build_list() -> void:
	UITheme.clear(list)
	for id in Travel.ids():
		var d: DistrictData = Data.district(id)
		var open := Travel.unlocked(id)
		var label := d.display_name if open else "Locked: " + d.display_name
		if id == Travel.area():
			label = "You are here: " + d.display_name
		elif open and not GameState.has_flag("visited_" + id):
			label = "New: " + d.display_name
		var b := UITheme.button(label, func(): _select(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 58
		if not open:
			b.modulate = Color(0.7, 0.75, 0.82)
		list.add_child(b)

func _select(id: String) -> void:
	selected = id
	map.selected = id
	if id == Travel.HOME:
		name_l.text = "Your workshop"
		state_l.text = "Home: bench, radio, power and your cot."
		desc_l.text = ""
		prog_l.text = ""
	else:
		var d: DistrictData = Data.district(id)
		name_l.text = d.display_name
		desc_l.text = d.description
		if not Travel.unlocked(id):
			state_l.text = "Locked. " + d.locked_hint
		elif id == Travel.area():
			state_l.text = "You are here."
		else:
			state_l.text = "Open" + (", not visited yet." if not GameState.has_flag("visited_" + id) else ".")
		if d.hazard != "":
			state_l.text += "  Hazard: " + {"electric": "live electrical gear", "wind": "exposed and windy", "dark": "underground, no light"}.get(d.hazard, d.hazard) + "."
		var p := Travel.progress(id)
		if p.get("visited", false):
			var t := "Searched %d of %d places · notes %d of %d" % [p["searched"], p["containers"], p["notes"], p["notes_total"]]
			if p["has_cache"]:
				t += " · hidden stash " + ("found" if p["cache"] else ("not found yet (%s)" % d.cache.get("hint", "") if NpcManager.has_perk("scout") else "not found yet"))
			prog_l.text = t
		else:
			prog_l.text = ""
	var why := Travel.blocker(id)
	if id == Travel.area():
		cost_l.text = ""
	else:
		cost_l.text = ("Mara's boat" if id == "platform" or Travel.area() == "platform" else "Walk") + ": %d min · energy %d (you have %d)" % [int(Travel.minutes_to(id)), int(Travel.energy_to(id)), int(GameState.energy)]
		if Travel.fog_mult() > 1.0:
			cost_l.text += "\nFog: slower going, you keep to streets you can see."
		if Travel.night_mult() > 1.0:
			cost_l.text += "\nDark streets: walking costs more energy at night."
	go_btn.text = "Return home" if id == Travel.HOME else "Travel here"
	go_btn.disabled = why != ""
	go_btn.tooltip_text = why

func _go(id: String) -> void:
	if Travel.blocker(id) != "":
		EventBus.toast.emit(Travel.blocker(id), "warning")
		AudioManager.play_sfx("beep_err", -6.0)
		return
	close_panel()
	travel_requested.emit(id)

## The map drawing: the city, the districts as pins, and where you are.
class TravelMap extends Control:
	signal picked(id: String)
	var selected := ""
	var _t := 0.0
	var _scale := 1.0
	var _origin := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func to_screen(p: Vector2) -> Vector2:
		return _origin + p * _scale

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var best := ""
			var best_d := 48.0
			var all: Array = Travel.ids()
			all.append(Travel.HOME)
			for id in all:
				var d := to_screen(Travel.map_pos_of(id)).distance_to(event.position)
				if d < best_d:
					best_d = d
					best = id
			if best != "":
				AudioManager.play_sfx("ui_click", -8.0)
				picked.emit(best)
			accept_event()

	func _draw() -> void:
		_scale = minf(size.x / CityMap.SIZE.x, size.y / CityMap.SIZE.y)
		_origin = (size - CityMap.SIZE * _scale) / 2.0
		var full := Rect2(_origin, CityMap.SIZE * _scale)
		draw_rect(full, Color(0.05, 0.07, 0.1), true)
		for w in CityMap.WATER:
			draw_rect(Rect2(to_screen(w.position), w.size * _scale), Color(0.05, 0.12, 0.22), true)
		for r in CityMap.ROADS:
			draw_line(to_screen(r[0]), to_screen(r[1]), Color(0.16, 0.18, 0.22), maxf(r[2] * _scale, 2.0))
		for o in CityMap.OBSTACLES:
			var rect: Rect2 = o[0]
			var c := Color(0.13, 0.16, 0.22) if o[3] != "Kestrel Ridge" else Color(0.15, 0.19, 0.13)
			draw_rect(Rect2(to_screen(rect.position), rect.size * _scale), c, true)
		var here := to_screen(Travel.map_pos_of(Travel.area()))
		var font := get_theme_default_font()
		if selected != "" and selected != Travel.area():
			var to := to_screen(Travel.map_pos_of(selected))
			var n := int(here.distance_to(to) / 12.0)
			for i in n:
				if i % 2 == 0:
					draw_line(here.lerp(to, float(i) / n), here.lerp(to, float(i + 1) / n), Color(1.0, 0.8, 0.4, 0.8), 2.0)
		_draw_bearings(font)
		var pins: Array = Travel.ids()
		pins.append(Travel.HOME)
		for id in pins:
			var p := to_screen(Travel.map_pos_of(id))
			var open := Travel.unlocked(id)
			var col := UITheme.ORANGE if id == Travel.HOME else (UITheme.CYAN if open else Color(0.45, 0.5, 0.58))
			if open and id != Travel.HOME and not GameState.has_flag("visited_" + id):
				col = UITheme.YELLOW
			if id == selected:
				draw_circle(p, 20.0 + sin(_t * 6.0) * 3.0, Color(col.r, col.g, col.b, 0.25))
			draw_circle(p, 10.0, Color(0.02, 0.03, 0.05))
			draw_circle(p, 7.0, col)
			if not open:
				draw_line(p + Vector2(-4, -4), p + Vector2(4, 4), Color(0.05, 0.05, 0.08), 2.0)
				draw_line(p + Vector2(4, -4), p + Vector2(-4, 4), Color(0.05, 0.05, 0.08), 2.0)
			var name := "Workshop" if id == Travel.HOME else Data.district(id).display_name
			if not open:
				name = "?"
			draw_string(font, p + Vector2(12, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col.lightened(0.2))
		# You are here.
		draw_arc(here, 15.0 + fmod(_t * 14.0, 12.0), 0, TAU, 32, Color(1, 1, 1, 0.8 - fmod(_t * 14.0, 12.0) / 15.0), 2.0)
		draw_rect(full, Color(0.3, 0.8, 1.0, 0.4), false, 1.5)

	## Direction-finder bearings still being worked on, and where they cross.
	func _draw_bearings(font: Font) -> void:
		var k := 0
		for id in RfManager.bearings.keys():
			if RfManager.found(id) or RfManager.bearings[id].is_empty():
				continue
			var col: Color = [Color(0.4, 0.95, 0.55), Color(1.0, 0.5, 0.8), Color(0.6, 0.7, 1.0), Color(1.0, 0.85, 0.35)][k % 4]
			k += 1
			for b in RfManager.bearings[id]:
				var from := Travel.map_pos_of(String(b["area"]))
				var dv := RfManager.bearing_dir(float(b["bearing"]))
				# Stop the line at the edge of the map.
				var t := 1100.0
				if dv.x > 0.001: t = minf(t, (CityMap.SIZE.x - from.x) / dv.x)
				if dv.x < -0.001: t = minf(t, -from.x / dv.x)
				if dv.y > 0.001: t = minf(t, (CityMap.SIZE.y - from.y) / dv.y)
				if dv.y < -0.001: t = minf(t, -from.y / dv.y)
				var to := from + dv * maxf(t, 0.0)
				draw_line(to_screen(from), to_screen(to), Color(col.r, col.g, col.b, 0.75), 2.0)
			var est := RfManager.estimate(id)
			if est.get("ok", false):
				var c := to_screen(est["pos"])
				draw_arc(c, maxf(float(est["radius"]) * _scale, 8.0), 0, TAU, 40, col, 2.0)
				draw_string(font, c + Vector2(10, -10), RfManager.source_name(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
