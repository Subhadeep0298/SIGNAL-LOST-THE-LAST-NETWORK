## Third-person orbit camera tuned for phones.
##
## - Default view is the 0.1 fixed 3/4 angle (yaw 0), so nothing changes until
##   the player rotates.
## - Touch: one-finger swipe on empty screen orbits, two-finger pinch zooms.
##   Touches that start on buttons, the joystick or panels are consumed by the
##   GUI first and never reach this script (_unhandled_input).
## - Desktop: right or middle mouse drag orbits, wheel zooms, Q/R rotate,
##   +/- (or PageUp/PageDown) zoom, Home recentres.
## - Shape-cast collision keeps walls between the player and the lens out.
## - Frame-rate independent smoothing for position, rotation and zoom.
## All tuning lives in the Settings autoload (sensitivity, inversion, pinch,
## smoothing, collision) and is applied live.
extends Camera3D

const PITCH_MIN := deg_to_rad(18.0)
const PITCH_MAX := deg_to_rad(72.0)
const ZOOM_MIN := 0.55
const ZOOM_MAX := 1.45
const MIN_DISTANCE := 1.6
const PIVOT_HEIGHT := 1.2
const COLLISION_RADIUS := 0.25
## Touch swipe degrees per pixel at sensitivity 1.0 (viewport pixels, 1280 wide).
const TOUCH_DEG_PER_PX := 0.22
const MOUSE_DEG_PER_PX := 0.25
const KEY_DEG_PER_SEC := 110.0
const KEY_ZOOM_PER_SEC := 0.9
const WHEEL_ZOOM_STEP := 0.08

var target: Node3D
## Kept from 0.1: the fixed offsets now define the default pitch and distance.
var offset_inside := Vector3(0, 8.0, 6.8)
var offset_outside := Vector3(0, 9.0, 7.6)

## Wanted values (input writes these) and the smoothed values actually used.
var yaw_goal := 0.0
var pitch_goal := 0.0      # set to the zone default pitch in _ready
var zoom_goal := 1.0
var yaw := 0.0
var pitch := 0.0
var zoom := 1.0
var collision_distance := -1.0   # smoothed distance after collision
var gestures := TouchGestures.new()

var _base_distance := 10.5
var _base_pitch := 0.86
var _shake := 0.0
var _mouse_orbit := false
var _cast_shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	fov = 50.0
	near = 0.1
	far = 120.0
	current = true
	add_to_group("game_camera")
	var o := CameraMath.offset_to_orbit(offset_inside)
	_base_pitch = o.y
	_base_distance = o.z
	pitch_goal = _base_pitch
	pitch = _base_pitch

func shake(amount: float) -> void:
	if Settings.camera_shake:
		_shake = maxf(_shake, amount)

## Back to the default 3/4 view (yaw 0, default zoom and pitch).
func reset_view() -> void:
	yaw_goal = 0.0
	zoom_goal = 1.0
	pitch_goal = _zone_orbit().y

## Jumps straight to the wanted pose (teleports, loading, screenshots).
func snap() -> void:
	if target == null:
		return
	var z := _zone_orbit()
	_base_pitch = z.y
	_base_distance = z.z
	yaw = yaw_goal
	pitch = pitch_goal
	zoom = zoom_goal
	collision_distance = -1.0
	_place(1.0, 1.0)

func _zone_orbit() -> Vector3:
	var outside := target != null and target.position.z < -6.0
	return CameraMath.offset_to_orbit(offset_outside if outside else offset_inside)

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
		if g["zoom"] != 1.0 and Settings.camera_pinch_zoom:
			zoom_by(g["zoom"])
		get_viewport().set_input_as_handled()
		return
	# Desktop mouse. Touch-emulated mouse events are ignored (touch handled above).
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

## Swipe/drag in viewport pixels -> yaw/pitch goal, using the sensitivity setting.
func rotate_by_pixels(drag: Vector2, deg_per_px: float) -> void:
	var r := CameraMath.apply_swipe(yaw_goal, pitch_goal, drag, deg_per_px * Settings.camera_sensitivity, Settings.camera_invert_x, Settings.camera_invert_y)
	yaw_goal = r.x
	pitch_goal = clampf(r.y, PITCH_MIN, PITCH_MAX)

func zoom_by(factor: float) -> void:
	zoom_goal = clampf(zoom_goal * factor, ZOOM_MIN, ZOOM_MAX)

# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	if target == null:
		return
	if _input_allowed():
		var turn := Input.get_axis("camera_left", "camera_right")
		if turn != 0.0:
			yaw_goal = wrapf(yaw_goal - deg_to_rad(KEY_DEG_PER_SEC) * Settings.camera_sensitivity * turn * delta, -PI, PI)
		var zk := Input.get_axis("camera_zoom_in", "camera_zoom_out")
		if zk != 0.0:
			zoom_by(1.0 + zk * KEY_ZOOM_PER_SEC * delta)
	else:
		gestures.clear()
		_mouse_orbit = false
	# Default pitch and distance follow the zone (inside / street).
	var z := _zone_orbit()
	var k_zone := CameraMath.smooth_factor(2.5, delta)
	_base_distance = lerpf(_base_distance, z.z, k_zone)
	var s := Settings.camera_smoothing
	var k_rot := CameraMath.smooth_factor(lerpf(30.0, 6.0, s), delta)
	yaw = lerp_angle(yaw, yaw_goal, k_rot)
	pitch = lerpf(pitch, pitch_goal, k_rot)
	zoom = lerpf(zoom, zoom_goal, k_rot)
	_place(CameraMath.smooth_factor(lerpf(16.0, 2.0, s), delta), CameraMath.smooth_factor(3.0, delta))
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 2.0, 0.0)
		h_offset = randf_range(-1, 1) * _shake * 0.2
		v_offset = randf_range(-1, 1) * _shake * 0.2
	else:
		h_offset = 0.0
		v_offset = 0.0

## Positions the camera. The orbit is measured from the player's feet, so the
## default pose is exactly the 0.1 offset. k_follow smooths following the
## player; k_out smooths the camera moving back out after a wall stops
## blocking it (moving in is instant so the lens never clips through walls).
func _place(k_follow: float, k_out: float) -> void:
	var p := pivot()
	var spot := target.global_position + CameraMath.orbit_offset(yaw, pitch, wanted_distance())
	var seg := spot - p
	var want := seg.length()
	var dist := want
	if Settings.camera_collision:
		dist = _collide(seg)
	if collision_distance < 0.0 or dist < collision_distance:
		collision_distance = dist
	else:
		collision_distance = lerpf(collision_distance, dist, k_out)
	var goal := p + seg.normalized() * collision_distance
	if k_follow >= 1.0:
		global_position = goal
	else:
		# Follow smoothly, but never lag outside the collision-safe sphere.
		global_position = global_position.lerp(goal, k_follow)
		var from_pivot := global_position - p
		if from_pivot.length() > collision_distance + 0.05:
			global_position = p + from_pivot.normalized() * collision_distance
	var look := target.global_position + Vector3(0, 1.0, 0) + CameraMath.camera_relative(Vector2(0, -0.6), yaw)
	if not global_position.is_equal_approx(look):
		look_at(look)

## Sphere-casts from the pivot along `seg` (pivot -> wanted camera spot) and
## returns the longest distance along it that stays clear of static geometry.
func _collide(seg: Vector3) -> float:
	var want := seg.length()
	var space := get_world_3d().direct_space_state if get_world_3d() else null
	if space == null:
		return want
	var p := pivot()
	var q := _query
	_cast_shape.radius = COLLISION_RADIUS
	q.shape = _cast_shape
	q.transform = Transform3D(Basis(), p)
	q.motion = seg
	q.collide_with_areas = false
	if target is CollisionObject3D:
		q.exclude = [(target as CollisionObject3D).get_rid()]
	var r := space.cast_motion(q)
	if r.size() < 1:
		return want
	return CameraMath.collided_distance(want, r[0], MIN_DISTANCE)
