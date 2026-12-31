## City network map: node sites, their state, the backbone hops between
## them (coloured by quality, thicker when carrying more traffic) and the
## routes back to the workshop. Tap a node to inspect it.
class_name NetMapView
extends Control

signal node_selected(node_id: String)

var selected := ""
var show_all_hops := false
var _t := 0.0
var _scale := 1.0
var _origin := Vector2.ZERO
var _redraw_t := 0.0

const STATE_COLORS := {
	"online": Color(0.35, 0.95, 0.6), "busy": Color(1.0, 0.78, 0.25), "isolated": Color(1.0, 0.55, 0.2),
	"power": Color(0.7, 0.5, 1.0), "fault": Color(1.0, 0.35, 0.3), "site": Color(0.55, 0.62, 0.72),
}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	NetGrid.changed.connect(queue_redraw)

func _update_transform() -> void:
	_scale = minf(size.x / CityMap.SIZE.x, size.y / CityMap.SIZE.y)
	_origin = (size - CityMap.SIZE * _scale) / 2.0

func to_screen(p: Vector2) -> Vector2:
	return _origin + p * _scale

func visible_ids() -> Array:
	var out: Array = []
	for id in NetSites.ORDER:
		if NetGrid.is_built(id) or NetGrid.site_unlocked(id):
			out.append(id)
	return out

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best := ""
		var best_d := 46.0
		for id in visible_ids():
			var d := to_screen(NetGrid.pos(id)).distance_to(event.position)
			if d < best_d:
				best_d = d
				best = id
		if best != "":
			selected = best
			AudioManager.play_sfx("ui_click", -8.0)
			node_selected.emit(best)
			queue_redraw()
		accept_event()

func _process(delta: float) -> void:
	_t += delta
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 0.1   # pulses only; ten redraws a second is plenty
		queue_redraw()

func _draw() -> void:
	_update_transform()
	var full := Rect2(_origin, CityMap.SIZE * _scale)
	draw_rect(full, Color(0.05, 0.07, 0.1), true)
	for w in CityMap.WATER:
		draw_rect(Rect2(to_screen(w.position), w.size * _scale), Color(0.05, 0.12, 0.22), true)
	for r in CityMap.ROADS:
		draw_line(to_screen(r[0]), to_screen(r[1]), Color(0.14, 0.16, 0.2), maxf(r[2] * _scale, 2.0))
	for o in CityMap.OBSTACLES:
		var rect: Rect2 = o[0]
		draw_rect(Rect2(to_screen(rect.position), rect.size * _scale), Color(0.12, 0.15, 0.21), true)
	draw_rect(full, Color(0.3, 0.8, 1.0, 0.35), false, 1.0)
	var font := UITheme.display_font(true)
	var topo := NetGrid.topology()
	var parent: Dictionary = topo["parent"]
	# Usable hops that the routing doesn't use: thin and dim.
	if show_all_hops:
		for l in topo["edges"]:
			var a: String = l["a"]
			var b: String = l["b"]
			if parent.get(a, "") == b or parent.get(b, "") == a:
				continue
			draw_line(to_screen(NetGrid.pos(a)), to_screen(NetGrid.pos(b)), Color(0.5, 0.6, 0.75, 0.25), 1.5)
	# Routes to the workshop.
	for id in parent.keys():
		var p: String = parent[id]
		var l := NetGrid.link(id, p)
		var c := SignalSimulator.quality_color(float(l["sinr"]))
		var load := NetGrid.hop_load(id)
		var w := 2.0 + clampf(float(load) / 6.0, 0.0, 4.0)
		var a := to_screen(NetGrid.pos(id))
		var b := to_screen(NetGrid.pos(p))
		if NetGrid.congested(id):
			c = Color(1.0, 0.35, 0.3).lerp(Color(1.0, 0.8, 0.3), 0.5 + 0.5 * sin(_t * 6.0))
		draw_line(a, b, Color(c, 0.9), w, true)
		# Traffic dots flowing toward the workshop.
		if load > 0:
			var n := clampi(load / 4 + 1, 1, 5)
			for k in n:
				var f := fmod(_t * 0.35 + float(k) / n, 1.0)
				draw_circle(a.lerp(b, f), 2.5, Color(1, 1, 1, 0.8))
	# Nodes.
	for id in visible_ids():
		var p := to_screen(NetGrid.pos(id))
		var st := String(NetGrid.status(id)["state"])
		var col: Color = STATE_COLORS.get(st, Color(0.6, 0.6, 0.6))
		var r := 9.0 if NetSites.kind_of(id) in ["hub", "relay"] else 7.0
		if id == selected:
			draw_arc(p, r + 7.0 + sin(_t * 4.0) * 1.5, 0, TAU, 28, UITheme.CYAN, 2.0)
		if st == "site":
			draw_arc(p, r, 0, TAU, 20, col, 2.0)
		else:
			draw_circle(p, r, col)
			draw_arc(p, r, 0, TAU, 20, Color(0, 0, 0, 0.6), 1.5)
			if st in ["fault", "power", "isolated"]:
				draw_arc(p, r + 3.0 + 2.0 * sin(_t * 5.0), 0, TAU, 20, Color(col, 0.6), 1.5)
		match NetSites.kind_of(id):
			"relay", "repeater", "hub":
				draw_line(p + Vector2(0, -r - 1), p + Vector2(0, -r - 9), col, 2.0)
				draw_line(p + Vector2(-4, -r - 6), p + Vector2(4, -r - 6), col, 1.5)
		var name := _short(id)
		draw_string(font, p + Vector2(r + 5, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UITheme.TEXT, 0.9 if st != "site" else 0.6))

func _short(id: String) -> String:
	match id:
		"hub": return "Workshop"
		"market": return "Market"
		"maple": return "Maple Row"
		"bunker": return "Bunker"
		"hospital": return "Hospital"
		"substation": return "Substation"
		"industrial": return "Cannery"
		"railyard": return "Railyard"
		"ridge": return "Ridge relay"
		"university": return "University"
		"research": return "Annex"
	return id
