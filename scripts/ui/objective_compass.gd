## Points to the current objective: an arrow at the screen edge with the
## distance when the quest marker is off-screen, and a small distance tag
## above the marker when it is visible but far away.
class_name ObjectiveCompass
extends Control

const EDGE := 56.0
const ARROW_COL := Color(1.0, 0.68, 0.25)
const MAX_RANGE := 200.0

var player: Node3D
var _target: Interactable
var _scan_t := 0.0
var _t := 0.0
var _screen_pos := Vector2.ZERO
var _on_screen := false
var _dist := 0.0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_t += delta
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.5
		_target = _nearest_marked()
	var cam := get_viewport().get_camera_3d()
	var was_visible := visible
	visible = _target != null and is_instance_valid(_target) and cam != null and player != null \
		and not DialogueManager.is_active()
	if not visible:
		if was_visible:
			queue_redraw()
		return
	var world_pos := _target.global_position + Vector3(0, 2.4, 0)
	var flat := world_pos - player.global_position
	flat.y = 0.0
	_dist = flat.length()
	var rect := Rect2(Vector2.ZERO, size)
	var behind := cam.is_position_behind(world_pos)
	var p := cam.unproject_position(world_pos)
	if behind:
		p = size - p  # mirror so the arrow still points the right way
	_on_screen = not behind and rect.grow(-EDGE).has_point(p)
	_screen_pos = p
	queue_redraw()

func _nearest_marked() -> Interactable:
	if player == null:
		return null
	var best: Interactable = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		if it == null or not it.is_marked():
			continue
		var d := it.global_position.distance_squared_to(player.global_position)
		# Markers in another area (home while you're out in a district) are
		# hundreds of metres away and only confuse: point at local ones only.
		if d > MAX_RANGE * MAX_RANGE:
			continue
		if d < best_d:
			best_d = d
			best = it
	return best

func _draw() -> void:
	if not visible:
		return
	var font := get_theme_default_font()
	var pulse := 0.75 + 0.25 * sin(_t * 4.0)
	if _on_screen:
		# Marker already bobs in the world: only label it when it is far off.
		if _dist > 6.0:
			var txt := "%d m" % int(_dist)
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(font, _screen_pos + Vector2(-w / 2.0, -16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(ARROW_COL, 0.9))
		return
	var center := size / 2.0
	var dir := (_screen_pos - center)
	if dir.length() < 1.0:
		dir = Vector2.UP
	dir = dir.normalized()
	# Intersect the ray from the centre with the screen rectangle inset by EDGE.
	var half := center - Vector2(EDGE, EDGE + 20.0)
	var k := INF
	if absf(dir.x) > 0.001:
		k = minf(k, half.x / absf(dir.x))
	if absf(dir.y) > 0.001:
		k = minf(k, half.y / absf(dir.y))
	var pos := center + dir * k
	var tip := pos + dir * 18.0
	var pts := PackedVector2Array([tip, pos + dir.rotated(2.5) * 16.0, pos + dir.rotated(-2.5) * 16.0])
	draw_circle(pos, 28.0, Color(0.03, 0.05, 0.1, 0.7))
	draw_arc(pos, 28.0, 0.0, TAU, 32, Color(ARROW_COL, 0.5 * pulse), 2.0, true)
	draw_colored_polygon(pts, Color(ARROW_COL, pulse))
	var label := "%d m" % int(_dist)
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var lp := pos - dir * 44.0 + Vector2(-lw / 2.0, 5)
	draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.9))
