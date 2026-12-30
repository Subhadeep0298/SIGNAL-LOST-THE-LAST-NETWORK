## Third-person engineer controller for touch (virtual joystick) and keyboard.
class_name Player
extends CharacterBody3D

const WALK_SPEED := 3.4
const RUN_SPEED := 5.8
const ACCEL := 14.0

var model: PlayerModel
var joystick_vector := Vector2.ZERO   # set by the HUD joystick
var run_toggle := false               # set by the HUD run button
var current_target: Interactable = null
var _had_target := false
var controls_enabled := true
var _step_dist := 0.0
## Out of breath: no running until energy recovers (stops run/walk flicker at 0).
var _exhausted := false
var headlamp: SpotLight3D

func _ready() -> void:
	add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	model = PlayerModel.new()
	add_child(model)
	model.rig.set_layer(2)
	headlamp = SpotLight3D.new()
	headlamp.position = Vector3(0, 1.55, 0)
	headlamp.rotation_degrees = Vector3(-13, 0, 0)
	headlamp.light_color = Color(1.0, 0.92, 0.78)
	headlamp.light_energy = 2.6
	headlamp.spot_range = 15.0
	headlamp.spot_attenuation = 0.9
	headlamp.spot_angle = 30.0
	headlamp.spot_angle_attenuation = 1.6
	headlamp.light_specular = 0.8
	# The lamp must not light, or throw a shadow from, the person wearing it.
	headlamp.light_cull_mask = 1
	add_child(headlamp)
	# Soft fill light so the character always reads on small screens.
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.4, 1.3)
	fill.light_color = Color(0.62, 0.76, 1.0)
	fill.light_energy = 0.55
	fill.omni_range = 3.2
	fill.light_specular = 0.2
	fill.light_cull_mask = 2
	add_child(fill)
	# Soft contact shadow so the character sits on the ground even where
	# real shadows are off (Low quality, indoors).
	var blob := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.1, 1.1)
	blob.mesh = pm
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.55))
	g.set_color(1, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_texture = gt
	bm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	blob.material_override = bm
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.position.y = 0.025
	add_child(blob)
	position = GameState.player_position
	model.rotation.y = GameState.player_rotation

func wants_run() -> bool:
	return run_toggle or Input.is_action_pressed("run")

## Yaw of the active camera (0 looks north).
func camera_yaw() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return CameraMath.yaw_from_basis(cam.global_transform.basis) if cam else 0.0

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if controls_enabled and not UIManager.is_blocking() and not DialogueManager.is_active():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if joystick_vector.length() > 0.05:
			input = joystick_vector
	var moving := input.length() > 0.05
	if GameState.energy <= 1.0 and not _exhausted:
		_exhausted = true
		if wants_run():
			EventBus.toast.emit("Out of breath. Walk for a moment to recover.", "info")
	elif _exhausted and GameState.energy >= 30.0:
		_exhausted = false
	var running := moving and wants_run() and not _exhausted
	var speed := (RUN_SPEED if running else WALK_SPEED) * minf(input.length(), 1.0)
	# Up on the stick walks away from the camera, whichever way it looks.
	var dir := CameraMath.camera_relative(input, camera_yaw()).normalized()
	var target_vel := dir * speed
	velocity.x = move_toward(velocity.x, target_vel.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, ACCEL * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	# Never fall out of the world.
	if position.y < -5.0:
		position = Vector3(0, 0.2, 2)

	var flat_speed := Vector2(velocity.x, velocity.z).length()
	if flat_speed > 0.2:
		var want := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, want, 12.0 * delta)
		_step_dist += flat_speed * delta
		var stride := 0.75 if running else 0.62
		if _step_dist > stride:
			_step_dist = 0.0
			AudioManager.play_sfx("footstep" if position.z > -6.0 else "footstep_wet", -10.0 if not running else -7.0, 0.12)
	model.animate(flat_speed, running, delta)
	headlamp.rotation.y = model.rotation.y

	# Energy: running drains, resting recovers (slower when hungry or thirsty).
	if running:
		GameState.energy = maxf(GameState.energy - 6.0 * delta, 0.0)
	else:
		var regen := 4.0 if GameState.food > 0.0 and GameState.water > 0.0 else 1.0
		GameState.energy = minf(GameState.energy + regen * delta, 100.0)

	GameState.player_position = position
	GameState.player_rotation = model.rotation.y
	_update_target()

func _update_target() -> void:
	var best: Interactable = null
	var best_d := 999.0
	var facing := Vector3(-sin(model.rotation.y), 0, -cos(model.rotation.y))
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		var to := it.global_position - global_position
		to.y = 0
		var d := to.length()
		if d > it.radius:
			continue
		# Prefer things in front of the player.
		var score := d - (0.6 * facing.dot(to.normalized()) if d > 0.01 else 0.0)
		if score < best_d:
			best_d = score
			best = it
	# A freed target compares equal to null, so check for it by name: otherwise
	# its prompt would stay on the HUD after leaving the area.
	if best != current_target or (best == null and _had_target):
		_had_target = best != null
		current_target = best
		EventBus.interact_target_changed.emit(best)

func is_outside() -> bool:
	return position.z < -6.0
