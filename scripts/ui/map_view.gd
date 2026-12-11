## Interactive city map: buildings, coverage heat-map, interference zones,
## nodes and live links. Tap a node to inspect it.
class_name MapView
extends Control

signal node_selected(node_id: String)

var coverage_tex: ImageTexture
var show_coverage := true
var show_interference := true
var selected := ""
var _t := 0.0
var _scale := 1.0
var _origin := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

func _update_transform() -> void:
	_scale = minf(size.x / CityMap.SIZE.x, size.y / CityMap.SIZE.y)
	_origin = (size - CityMap.SIZE * _scale) / 2.0

func to_screen(p: Vector2) -> Vector2:
	return _origin + p * _scale

func nodes() -> Array:
	var out: Array = []
	out.append({"id": "workshop", "name": "Workshop", "pos": NetworkManager.workshop_pos(), "kind": "home"})
	out.append({"id": "tower", "name": "Cell tower", "pos": NetworkManager.tower_pos(), "kind": "tower"})
	for id in Data.locations.keys():
		var l: LocationData = Data.location(id)
		out.append({"id": id, "name": l.display_name, "pos": l.map_pos, "kind": l.kind})
	return out

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best := ""
		var best_d := 46.0
		for n in nodes():
			var d := to_screen(n["pos"]).distance_to(event.position)
			if d < best_d:
				best_d = d
				best = n["id"]
		if best != "":
			selected = best
			AudioManager.play_sfx("ui_click", -8.0)
			node_selected.emit(best)
		accept_event()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _known(id: String) -> bool:
	match id:
		"workshop", "tower", "eas":
			return true
		"harbor":
			return GameState.has_flag("heard_harbor")
	return GameState.has_flag("chapter1_complete")

func _draw() -> void:
	_update_transform()
	var full := Rect2(_origin, CityMap.SIZE * _scale)
	draw_rect(full, Color(0.05, 0.07, 0.1), true)
	for w in CityMap.WATER:
		draw_rect(Rect2(to_screen(w.position), w.size * _scale), Color(0.05, 0.12, 0.22), true)
	for r in CityMap.ROADS:
		draw_line(to_screen(r[0]), to_screen(r[1]), Color(0.16, 0.18, 0.22), maxf(r[2] * _scale, 2.0))
	for o in CityMap.OBSTACLES:
		var rect: Rect2 = o[0]
		var h: float = o[1]
		var c := Color(0.14, 0.18, 0.26).lerp(Color(0.25, 0.32, 0.45), clampf(h / 45.0, 0.0, 1.0))
		if o[3] == "Kestrel Ridge":
			c = Color(0.16, 0.2, 0.14)
		draw_rect(Rect2(to_screen(rect.position), rect.size * _scale), c, true)
		draw_rect(Rect2(to_screen(rect.position), rect.size * _scale), Color(0.35, 0.45, 0.6, 0.5), false, 1.0)
	if show_coverage and coverage_tex:
		draw_texture_rect(coverage_tex, full, false)
	if show_interference:
		for z in CityMap.INTERFERENCE:
			var c2 := to_screen(z[0])
			var rad: float = z[1] * _scale
			draw_circle(c2, rad, Color(1.0, 0.2, 0.3, 0.08 + sin(_t * 3.0) * 0.03))
			draw_arc(c2, rad, 0, TAU, 48, Color(1.0, 0.3, 0.35, 0.7), 2.0, true)
			draw_string(get_theme_default_font(), c2 + Vector2(-rad * 0.7, 4), "INTERFERENCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.5, 0.5, 0.8))
	# Links
	var wp := to_screen(NetworkManager.workshop_pos())
	var tp := to_screen(NetworkManager.tower_pos())
	if NetworkManager.tower_repaired():
		draw_line(wp, tp, Color(0.4, 0.95, 0.55), 3.0)
	var a := NetworkManager.analyze_link("harbor")
	if NetworkManager.tower_online() and _known("harbor") and not a.is_empty():
		var hp := to_screen(Data.location("harbor").map_pos)
		var c3 := SignalSimulator.quality_color(a["snr"])
		if NetworkManager.link_established("harbor"):
			draw_line(tp, hp, c3, 4.0, true)
			var k := fmod(_t * 0.4, 1.0)
			draw_circle(tp.lerp(hp, k), 5.0, Color.WHITE)
			draw_circle(hp.lerp(tp, k), 5.0, Color.WHITE)
		else:
			_dashed(tp, hp, Color(c3.r, c3.g, c3.b, 0.8))
	# Yagi beam wedge
	if NetworkManager.tower_online() and NetworkManager.tower_config["antenna"] == "yagi":
		var b := deg_to_rad(float(NetworkManager.tower_config["bearing_deg"]))
		var dir := Vector2(sin(b), -cos(b))
		var pts := PackedVector2Array([tp])
		for i in 9:
			var ang := -0.52 + i * 0.13
			pts.append(tp + dir.rotated(ang) * 150.0)
		pts.append(tp)
		draw_colored_polygon(pts, Color(1.0, 0.7, 0.2, 0.12))
		draw_line(tp, tp + dir * 160.0, Color(1.0, 0.7, 0.2, 0.8), 2.0)
	# Nodes
	for n in nodes():
		var p := to_screen(n["pos"])
		var known := _known(n["id"])
		var col := Color(0.5, 0.55, 0.65)
		match n["kind"]:
			"home": col = UITheme.ORANGE
			"tower": col = UITheme.CYAN if NetworkManager.tower_online() else (UITheme.WARN if NetworkManager.tower_repaired() else UITheme.BAD)
			"settlement": col = UITheme.GOOD if NetworkManager.link_established(n["id"]) else (UITheme.TEXT if known else Color(0.5, 0.55, 0.65))
			"beacon": col = Color(1.0, 0.4, 0.4)
		if n["id"] == selected:
			draw_circle(p, 22.0 + sin(_t * 6.0) * 3.0, Color(col.r, col.g, col.b, 0.25))
		draw_circle(p, 11.0, Color(0.02, 0.03, 0.05))
		draw_circle(p, 8.0, col)
		var label: String = n["name"] if known else "?"
		var lp := p + (Vector2(13, 22) if n["id"] == "workshop" else Vector2(13, -2))
		draw_string(get_theme_default_font(), lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col.lightened(0.2))
	draw_rect(full, Color(0.3, 0.8, 1.0, 0.4), false, 1.5)
	draw_string(get_theme_default_font(), _origin + Vector2(10, full.size.y - 10), "1 km", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.DIM)
	draw_line(_origin + Vector2(10, full.size.y - 26), _origin + Vector2(10 + 1000 * _scale, full.size.y - 26), UITheme.DIM, 2.0)

func _dashed(a: Vector2, b: Vector2, c: Color) -> void:
	var n := int(a.distance_to(b) / 10.0)
	for i in range(0, n, 2):
		draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), c, 3.0)
