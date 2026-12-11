## Vector drawing of schematic symbols and inventory icons.
## Symbols are drawn between local pins (-1, 0) and (1, 0) times `s`.
class_name SchematicDraw
extends RefCounted

static func _p(origin: Vector2, rot: float, s: float, v: Vector2) -> Vector2:
	return origin + (v * s).rotated(rot)

static func _line(ci: CanvasItem, o: Vector2, rot: float, s: float, a: Vector2, b: Vector2, c: Color, w: float) -> void:
	ci.draw_line(_p(o, rot, s, a), _p(o, rot, s, b), c, w, true)

static func _poly(ci: CanvasItem, o: Vector2, rot: float, s: float, pts: Array, c: Color, w: float) -> void:
	var out := PackedVector2Array()
	for v in pts:
		out.append(_p(o, rot, s, v))
	ci.draw_polyline(out, c, w, true)

static func draw_symbol(ci: CanvasItem, symbol: String, o: Vector2, s: float, rot: float, c: Color, w := 3.0) -> void:
	match symbol:
		"resistor":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.6, 0), c, w)
			_poly(ci, o, rot, s, [Vector2(-0.6, 0), Vector2(-0.5, -0.25), Vector2(-0.3, 0.25), Vector2(-0.1, -0.25), Vector2(0.1, 0.25), Vector2(0.3, -0.25), Vector2(0.5, 0.25), Vector2(0.6, 0)], c, w)
			_line(ci, o, rot, s, Vector2(0.6, 0), Vector2(1, 0), c, w)
		"capacitor", "varcap":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.12, 0), c, w)
			_line(ci, o, rot, s, Vector2(-0.12, -0.4), Vector2(-0.12, 0.4), c, w * 1.4)
			_line(ci, o, rot, s, Vector2(0.12, -0.4), Vector2(0.12, 0.4), c, w * 1.4)
			_line(ci, o, rot, s, Vector2(0.12, 0), Vector2(1, 0), c, w)
			if symbol == "varcap":
				_line(ci, o, rot, s, Vector2(-0.45, 0.5), Vector2(0.45, -0.5), c, w * 0.7)
				_poly(ci, o, rot, s, [Vector2(0.25, -0.5), Vector2(0.45, -0.5), Vector2(0.42, -0.3)], c, w * 0.7)
		"inductor":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.6, 0), c, w)
			for i in 4:
				var cx := -0.45 + i * 0.3
				var pts := []
				for k in 9:
					var a := PI - PI * k / 8.0
					pts.append(Vector2(cx + cos(a) * 0.15, -sin(a) * 0.22))
				_poly(ci, o, rot, s, pts, c, w)
			_line(ci, o, rot, s, Vector2(0.6, 0), Vector2(1, 0), c, w)
		"diode", "led":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.25, 0), c, w)
			_poly(ci, o, rot, s, [Vector2(-0.25, -0.3), Vector2(0.25, 0), Vector2(-0.25, 0.3), Vector2(-0.25, -0.3)], c, w)
			_line(ci, o, rot, s, Vector2(0.25, -0.3), Vector2(0.25, 0.3), c, w * 1.3)
			_line(ci, o, rot, s, Vector2(0.25, 0), Vector2(1, 0), c, w)
			if symbol == "led":
				_line(ci, o, rot, s, Vector2(0.0, -0.4), Vector2(0.25, -0.7), c, w * 0.7)
				_line(ci, o, rot, s, Vector2(0.2, -0.35), Vector2(0.45, -0.65), c, w * 0.7)
		"battery":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.15, 0), c, w)
			_line(ci, o, rot, s, Vector2(-0.15, -0.45), Vector2(-0.15, 0.45), c, w * 1.2)
			_line(ci, o, rot, s, Vector2(0.15, -0.22), Vector2(0.15, 0.22), c, w * 2.0)
			_line(ci, o, rot, s, Vector2(0.15, 0), Vector2(1, 0), c, w)
		"switch":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.4, 0), c, w)
			_line(ci, o, rot, s, Vector2(-0.4, 0), Vector2(0.35, -0.35), c, w)
			_line(ci, o, rot, s, Vector2(0.4, 0), Vector2(1, 0), c, w)
			ci.draw_circle(_p(o, rot, s, Vector2(-0.4, 0)), w * 1.3, c)
			ci.draw_circle(_p(o, rot, s, Vector2(0.4, 0)), w * 1.3, c)
		"speaker":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(-0.3, 0), c, w)
			_poly(ci, o, rot, s, [Vector2(-0.3, -0.2), Vector2(0.0, -0.2), Vector2(0.3, -0.5), Vector2(0.3, 0.5), Vector2(0.0, 0.2), Vector2(-0.3, 0.2), Vector2(-0.3, -0.2)], c, w)
			_line(ci, o, rot, s, Vector2(0.3, 0), Vector2(1, 0), c, w * 0.5)
		"antenna":
			_line(ci, o, rot, s, Vector2(1, 0), Vector2(-0.4, 0), c, w)
			_line(ci, o, rot, s, Vector2(-0.4, 0), Vector2(-1, -0.5), c, w)
			_line(ci, o, rot, s, Vector2(-0.4, 0), Vector2(-1, 0.5), c, w)
			_line(ci, o, rot, s, Vector2(-0.4, 0), Vector2(-1, 0), c, w)
		"transistor":
			ci.draw_arc(o, s * 0.6, 0, TAU, 28, c, w * 0.8, true)
			ci.draw_line(o + Vector2(-0.2, -0.35) * s, o + Vector2(-0.2, 0.35) * s, c, w * 1.4, true)
			ci.draw_line(o + Vector2(-0.6, 0) * s, o + Vector2(-0.2, 0) * s, c, w, true)
			ci.draw_line(o + Vector2(-0.2, -0.15) * s, o + Vector2(0.28, -0.5) * s, c, w, true)
			ci.draw_line(o + Vector2(-0.2, 0.15) * s, o + Vector2(0.28, 0.5) * s, c, w, true)
			ci.draw_line(o + Vector2(0.28, 0.5) * s, o + Vector2(0.12, 0.3) * s, c, w, true)
		"rod":
			_line(ci, o, rot, s, Vector2(-1.4, 0), Vector2(1.4, 0), c, w * 2.2)
		"coax":
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(1, 0), c, w * 2.0)
			_line(ci, o, rot, s, Vector2(-1, 0), Vector2(1, 0), Color(0.1, 0.1, 0.1), w * 0.8)
		"ic":
			var r := Rect2(o - Vector2(0.55, 0.4) * s, Vector2(1.1, 0.8) * s)
			ci.draw_rect(r, c, false, w)
			for i in 4:
				var x := -0.4 + i * 0.27
				ci.draw_line(o + Vector2(x, -0.4) * s, o + Vector2(x, -0.6) * s, c, w * 0.8)
				ci.draw_line(o + Vector2(x, 0.4) * s, o + Vector2(x, 0.6) * s, c, w * 0.8)
		"solar":
			var r2 := Rect2(o - Vector2(0.7, 0.45) * s, Vector2(1.4, 0.9) * s)
			ci.draw_rect(r2, c.darkened(0.3), true)
			for i in 3:
				ci.draw_line(o + Vector2(-0.7 + (i + 1) * 0.35, -0.45) * s, o + Vector2(-0.7 + (i + 1) * 0.35, 0.45) * s, c.lightened(0.4), w * 0.5)
			ci.draw_line(o + Vector2(-0.7, 0) * s, o + Vector2(0.7, 0) * s, c.lightened(0.4), w * 0.5)
		"food":
			ci.draw_rect(Rect2(o - Vector2(0.4, 0.5) * s, Vector2(0.8, 1.0) * s), c, true)
			ci.draw_rect(Rect2(o - Vector2(0.4, 0.15) * s, Vector2(0.8, 0.3) * s), c.lightened(0.4), true)
		"water":
			ci.draw_rect(Rect2(o - Vector2(0.3, 0.4) * s, Vector2(0.6, 0.95) * s), c, true)
			ci.draw_rect(Rect2(o - Vector2(0.12, 0.62) * s, Vector2(0.24, 0.24) * s), c.lightened(0.3), true)
		"medkit":
			ci.draw_rect(Rect2(o - Vector2(0.55, 0.45) * s, Vector2(1.1, 0.9) * s), Color(0.9, 0.9, 0.9), true)
			ci.draw_rect(Rect2(o - Vector2(0.1, 0.32) * s, Vector2(0.2, 0.64) * s), c, true)
			ci.draw_rect(Rect2(o - Vector2(0.32, 0.1) * s, Vector2(0.64, 0.2) * s), c, true)
		"device":
			ci.draw_rect(Rect2(o - Vector2(0.65, 0.42) * s, Vector2(1.3, 0.84) * s), c.darkened(0.55), true)
			ci.draw_rect(Rect2(o - Vector2(0.65, 0.42) * s, Vector2(1.3, 0.84) * s), c, false, w * 0.8)
			ci.draw_circle(o + Vector2(0.3, 0.05) * s, 0.18 * s, c)
			ci.draw_rect(Rect2(o + Vector2(-0.5, -0.25) * s, Vector2(0.5, 0.2) * s), c, true)
			ci.draw_line(o + Vector2(-0.5, -0.42) * s, o + Vector2(-0.75, -0.95) * s, c, w * 0.7)
		_:
			# Generic material crate
			var rr := Rect2(o - Vector2(0.5, 0.5) * s, Vector2(1.0, 1.0) * s)
			ci.draw_rect(rr, c.darkened(0.4), true)
			ci.draw_rect(rr, c, false, w * 0.8)
			ci.draw_line(rr.position, rr.end, c, w * 0.6)
			ci.draw_line(Vector2(rr.end.x, rr.position.y), Vector2(rr.position.x, rr.end.y), c, w * 0.6)

## Small control showing an item icon.
class ItemIcon extends Control:
	var item: ItemData
	func _init(it: ItemData = null, sz := 52) -> void:
		item = it
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.07, 0.1, 0.16), true)
		if item:
			draw_rect(r, item.rarity_color().darkened(0.2), false, 2.0)
			SchematicDraw.draw_symbol(self, item.symbol, size / 2.0, size.x * 0.36, 0.0, item.color, 2.5)
