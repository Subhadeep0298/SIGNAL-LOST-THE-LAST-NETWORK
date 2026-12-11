## Pure maths for the orbit camera and camera-relative movement.
## No scene or autoload access, so every function is unit tested directly.
class_name CameraMath
extends RefCounted

## Frame-rate independent smoothing factor: lerp(a, b, smooth_factor(k, dt))
## converges at the same speed at 30 and 60 FPS.
static func smooth_factor(rate: float, delta: float) -> float:
	if rate <= 0.0:
		return 1.0
	return 1.0 - exp(-rate * delta)

## Offset from the pivot to the camera. yaw = 0 puts the camera south (+z) of
## the pivot looking north; pitch is the elevation angle above the ground.
static func orbit_offset(yaw: float, pitch: float, distance: float) -> Vector3:
	var c := cos(pitch)
	return Vector3(sin(yaw) * c, sin(pitch), cos(yaw) * c) * distance

## Converts an existing fixed offset (the 0.1 follow camera) into yaw, pitch
## and distance, so the default view matches what players already know.
static func offset_to_orbit(offset: Vector3) -> Vector3:
	var dist := offset.length()
	var flat := Vector2(offset.x, offset.z).length()
	return Vector3(atan2(offset.x, offset.z), atan2(offset.y, flat), dist)

## Camera yaw read back from a camera basis (the direction it looks along,
## flattened). Returns `fallback` when the camera looks straight down.
static func yaw_from_basis(b: Basis, fallback := 0.0) -> float:
	var back := Vector3(b.z.x, 0.0, b.z.z)
	if back.length_squared() < 0.0001:
		return fallback
	return atan2(back.x, back.z)

## Turns stick/keyboard input (x = right, y = down/back, like Input.get_vector)
## into a world-space ground direction relative to the camera yaw. With yaw 0
## this is exactly the old fixed-camera mapping (up on the stick = north).
static func camera_relative(input: Vector2, yaw: float) -> Vector3:
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	return right * input.x + back * input.y

## Applies a swipe in pixels to yaw/pitch (radians). Dragging right turns the
## view right; dragging down raises the camera, unless inverted.
static func apply_swipe(yaw: float, pitch: float, drag: Vector2, deg_per_px: float, invert_x := false, invert_y := false) -> Vector2:
	var sx := -1.0 if invert_x else 1.0
	var sy := -1.0 if invert_y else 1.0
	yaw -= deg_to_rad(drag.x * deg_per_px) * sx
	pitch += deg_to_rad(drag.y * deg_per_px) * sy
	return Vector2(wrapf(yaw, -PI, PI), pitch)

## Distance a camera may sit at, given the safe fraction returned by a shape
## cast from pivot to the wanted spot, never closer than `min_dist`.
static func collided_distance(wanted: float, safe_fraction: float, min_dist: float) -> float:
	return clampf(wanted * clampf(safe_fraction, 0.0, 1.0), minf(min_dist, wanted), wanted)
