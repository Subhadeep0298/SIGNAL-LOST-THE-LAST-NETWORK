## Fixed-angle follow camera (3/4 top-down), tuned for phone screens.
extends Camera3D

var target: Node3D
var offset_inside := Vector3(0, 8.0, 6.8)
var offset_outside := Vector3(0, 9.0, 7.6)
var _offset := Vector3(0, 9, 8)
var _shake := 0.0

func _ready() -> void:
	fov = 50.0
	near = 0.1
	far = 120.0
	current = true

func shake(amount: float) -> void:
	if Settings.camera_shake:
		_shake = maxf(_shake, amount)

func snap() -> void:
	if target:
		_offset = offset_outside if target.position.z < -6.0 else offset_inside
		global_position = target.global_position + _offset
		look_at(target.global_position + Vector3(0, 1.0, 0))

func _process(delta: float) -> void:
	if target == null:
		return
	var want := offset_outside if target.position.z < -6.0 else offset_inside
	_offset = _offset.lerp(want, 2.5 * delta)
	var goal := target.global_position + _offset
	global_position = global_position.lerp(goal, 6.0 * delta)
	var look := target.global_position + Vector3(0, 1.0, -0.6)
	look_at(look)
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 2.0, 0.0)
		h_offset = randf_range(-1, 1) * _shake * 0.2
		v_offset = randf_range(-1, 1) * _shake * 0.2
	else:
		h_offset = 0.0
		v_offset = 0.0
