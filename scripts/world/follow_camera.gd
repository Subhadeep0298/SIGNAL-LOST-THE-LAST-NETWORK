## Third-person camera for phones.
##
## Two views, picked in Settings:
## - Street view (default): behind the shoulder, low enough to see the sky and
##   the skyline. It drifts round behind you as you walk, so one thumb is enough.
## - Overhead: the original fixed 3/4 angle.
## Swipe the right of the screen to look, pinch to zoom. Touches that start on
## a button, the joystick or a panel never reach this script.
## Desktop: right or middle mouse drag, wheel, Q/R, +/-, Home to recentre.
extends Camera3D

const STREET := 0
const OVERHEAD := 1
const PITCH_MIN := deg_to_rad(-12.0)
const PITCH_MAX := deg_to_rad(74.0)
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.4
const MIN_DISTANCE := 0.75
const PIVOT_HEIGHT := 1.5
const COLLISION_RADIUS := 0.2
const TOUCH_DEG_PER_PX := 0.24
const MOUSE_DEG_PER_PX := 0.25
const KEY_DEG_PER_SEC := 110.0
const KEY_ZOOM_PER_SEC := 0.9
const WHEEL_ZOOM_STEP := 0.08
## Seconds after a manual look before the camera drifts behind you again.
const DRIFT_DELAY := 1.6
const DRIFT_RATE := 1.25

var target: Node3D
var offset_inside := Vector3(0, 8.58, 6.7)
var offset_outside := Vector3(0, 10.55, 8.35)

## Wanted values (input writes these) and the smoothed values in use.
var yaw_goal := 0.0
var pitch_goal := 0.0
var zoom_goal := 1.0
var yaw := 0.0
var pitch := 0.0
var zoom := 1.0
var collision_distance := -1.0
var gestures := TouchGestures.new()

var _base_distance := 4.4
var _shake := 0.0
var _mouse_orbit := false
var _hands_off := 99.0          # seconds since the player last turned the view
var _style := -1
var _last_spot := Vector3.ZERO
var _speed := 0.0
var _run_fov := 0.0
var _side := 0.38
var _cast_shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	near = 0.08
	far = 420.0
	current = true
	add_to_group("game_camera")
	_check_style()

func overhead() -> bool:
	return Settings.camera_style == OVERHEAD

func shake(amount: float) -> void:
	if Settings.camera_shake:
		_shake = maxf(_shake, amount)

func _check_style() -> void:
	if _style != Settings.camera_style:
		_style = Settings.camera_style
		reset_view()
		pitch = pitch_goal
		yaw = yaw_goal
		_base_distance = _zone().y

## Default pitch and distance for where the player stands.
func _zone() -> Vector2:
	var outside := target != null and target.position.z < -6.0
	if overhead():
		var o := CameraMath.offset_to_orbit(offset_outside if outside else offset_inside)
		return Vector2(o.y, o.z)
	return Vector2(deg_to_rad(9.0), 4.5) if outside else Vector2(deg_to_rad(13.0), 3.7)

func reset_view(face_yaw := 0.0) -> void:
	yaw_goal = face_yaw
	zoom_goal = 1.0
	pitch_goal = _zone().x
	_hands_off = 99.0

## Jumps straight to the wanted pose (teleports, loading, screenshots).
func snap() -> void:
	if target == null:
		return
	_check_style()
	_base_distance = _zone().y
	yaw = yaw_goal
	pitch = pitch_goal
	zoom = zoom_goal
	collision_distance = -1.0
	_last_spot = target.global_position
	_place(1.0, 1.0)

func wanted_distance() -> float:
	return _base_distance * zoom

func pivot() -> Vector3:
	return target.global_position + Vector3(0, PIVOT_HEIGHT, 0)

# ------------------------------------------------------------------ input

func _input_allowed() -> bool:
	return not UIManager.is_blocking() and not DialogueManager.is_active()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _input_allowed():
				gestures.press(event.index, event.position)
		else:
			gestures.release(event.index)
		return
	if event is InputEventScreenDrag:
		if not gestures.owns(event.index):
			return
		if not _input_allowed():
			gestures.clear()
			return
		var g := gestures.drag(event.index, event.position)
		var orbit: Vector2 = g["orbit"]
		if orbit != Vector2.ZERO:
			rotate_by_pixels(orbit, TOUCH_DEG_PER_PX)
		if g["zoom"] != 1.0:
			zoom_by(g["zoom"])
		get_viewport().set_input_as_handled()
		return
	# Desktop mouse. Mouse events emulated from touch are handled above.
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_mouse_orbit = event.pressed and _input_allowed()
		elif event.pressed and _input_allowed():
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom_by(1.0 - WHEEL_ZOOM_STEP)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom_by(1.0 + WHEEL_ZOOM_STEP)
	elif event is InputEventMouseMotion and _mouse_orbit and event.device != InputEvent.DEVICE_ID_EMULATION:
		rotate_by_pixels(event.relative, MOUSE_DEG_PER_PX)
	elif event.is_action_pressed("camera_reset") and _input_allowed():
		reset_view()

func rotate_by_pixels(drag: Vector2, deg_per_px: float) -> void:
	var r := CameraMath.apply_swipe(yaw_goal, pitch_goal, drag, deg_per_px * Settings.camera_sensitivity, Settings.camera_invert_x, Settings.camera_invert_y)
	yaw_goal = r.x
	pitch_goal = clampf(r.y, PITCH_MIN, PITCH_MAX)
	_hands_off = 0.0

func zoom_by(factor: float) -> void:
	zoom_goal = clampf(zoom_goal * factor, ZOOM_MIN, 1.45 if overhead() else ZOOM_MAX)

# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	if target == null or delta <= 0.0:
		return
	_check_style()
	_hands_off += delta
	if _input_allowed():
		var turn := Input.get_axis("camera_left", "camera_right")
		if turn != 0.0:
			yaw_goal = wrapf(yaw_goal - deg_to_rad(KEY_DEG_PER_SEC) * Settings.camera_sensitivity * turn * delta, -PI, PI)
			_hands_off = 0.0
		var zk := Input.get_axis("camera_zoom_in", "camera_zoom_out")
		if zk != 0.0:
			zoom_by(1.0 + zk * KEY_ZOOM_PER_SEC * delta)
	else:
		gestures.clear()
		_mouse_orbit = false
	var moved := target.global_position - _last_spot
	_last_spot = target.global_position
	moved.y = 0.0
	_speed = lerpf(_speed, minf(moved.length() / delta, 8.0), CameraMath.smooth_factor(5.0, delta))
	_drift(moved, delta)
	var z := _zone()
	_base_distance = lerpf(_base_distance, z.y, CameraMath.smooth_factor(2.0, delta))
	var k_rot := CameraMath.smooth_factor(16.0, delta)
	yaw = lerp_angle(yaw, yaw_goal, k_rot)
	pitch = lerpf(pitch, pitch_goal, k_rot)
	zoom = lerpf(zoom, zoom_goal, k_rot)
	# A slight widening at a run sells the speed.
	_run_fov = lerpf(_run_fov, 5.0 if _speed > 4.4 and not overhead() else 0.0, CameraMath.smooth_factor(3.0, delta))
	fov = 52.0 if overhead() else 58.0 + _run_fov
	_place(CameraMath.smooth_factor(11.0, delta), CameraMath.smooth_factor(3.5, delta))
	_shake = maxf(_shake - delta * 2.0, 0.0)
	h_offset = randf_range(-1, 1) * _shake * 0.12
	v_offset = randf_range(-1, 1) * _shake * 0.12

## Swings round behind the player while they walk, fastest when they walk
## sideways and not at all when they walk towards the lens.
func _drift(moved: Vector3, delta: float) -> void:
	if overhead() or not Settings.camera_follow_turn or _hands_off < DRIFT_DELAY or _speed < 1.0 or moved.length() < 0.002:
		return
	var off := wrapf(atan2(-moved.x, -moved.z) - yaw_goal, -PI, PI)
	yaw_goal = wrapf(yaw_goal + sin(off) * DRIFT_RATE * clampf(_speed / 3.4, 0.0, 1.4) * delta, -PI, PI)
	pitch_goal = lerpf(pitch_goal, _zone().x, CameraMath.smooth_factor(0.5, delta))

func _place(k_follow: float, k_out: float) -> void:
	if overhead():
		var goal_o := target.global_position + CameraMath.orbit_offset(yaw, pitch, wanted_distance())
		global_position = goal_o if k_follow >= 1.0 else global_position.lerp(goal_o, k_follow * 0.6)
		look_at(target.global_position + Vector3(0, 1.0, 0) + CameraMath.camera_relative(Vector2(0, -0.6), yaw))
		return
	var p := pivot()
	# The lens sits a little to the right, so the engineer never blocks the view.
	var side := CameraMath.camera_relative(Vector2(1, 0), yaw) * _side * clampf(zoom, 0.6, 1.3)
	var room := _clear(p, side)
	var anchor := p + side * room
	var seg := CameraMath.orbit_offset(yaw, pitch, wanted_distance())
	var dist := maxf(wanted_distance() * _clear(anchor, seg), MIN_DISTANCE)
	if collision_distance < 0.0 or dist < collision_distance:
		collision_distance = dist
	else:
		collision_distance = lerpf(collision_distance, dist, k_out)
	var goal := anchor + seg.normalized() * collision_distance
	goal.y = maxf(goal.y, target.global_position.y + 0.22)
	global_position = goal if k_follow >= 1.0 else global_position.lerp(goal, maxf(k_follow, 0.0))
	var look := anchor + Vector3(0, 0.12, 0)
	var dir := (look - goal).normalized()
	look_at(global_position + dir)

## Safe share (0..1) of the way along `seg` before a wall gets in the way.
func _clear(from: Vector3, seg: Vector3) -> float:
	var space := get_world_3d().direct_space_state if get_world_3d() else null
	if space == null or not Settings.camera_collision:
		return 1.0
	_cast_shape.radius = COLLISION_RADIUS
	_query.shape = _cast_shape
	_query.transform = Transform3D(Basis(), from)
	_query.motion = seg
	_query.collide_with_areas = false
	if target is CollisionObject3D:
		_query.exclude = [(target as CollisionObject3D).get_rid()]
	var r := space.cast_motion(_query)
	return r[0] if r.size() > 0 else 1.0
