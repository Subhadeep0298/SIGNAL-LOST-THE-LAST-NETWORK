## The skeleton shared by every person, and a procedural walk, run, idle and
## talk animation. Meshes come from tools/characters (one per garment or hair
## style), all skinned to these bones, which rest unrotated.
class_name HumanRig
extends Skeleton3D

const DIR := "res://assets/characters/"
## name, parent, rest position in model space.
const BONES := [
	["hips", "", Vector3(0, 0.95, 0)], ["spine", "hips", Vector3(0, 1.08, 0)], ["chest", "spine", Vector3(0, 1.22, 0)],
	["neck", "chest", Vector3(0, 1.485, 0.018)], ["head", "neck", Vector3(0, 1.575, 0.012)],
	["arm_l", "chest", Vector3(-0.160, 1.408, 0.012)], ["fore_l", "arm_l", Vector3(-0.216, 1.150, 0.022)], ["hand_l", "fore_l", Vector3(-0.246, 0.905, -0.022)],
	["arm_r", "chest", Vector3(0.160, 1.408, 0.012)], ["fore_r", "arm_r", Vector3(0.216, 1.150, 0.022)], ["hand_r", "fore_r", Vector3(0.246, 0.905, -0.022)],
	["thigh_l", "hips", Vector3(-0.092, 0.93, 0.005)], ["shin_l", "thigh_l", Vector3(-0.102, 0.50, -0.008)], ["foot_l", "shin_l", Vector3(-0.108, 0.09, 0.022)],
	["thigh_r", "hips", Vector3(0.092, 0.93, 0.005)], ["shin_r", "thigh_r", Vector3(0.102, 0.50, -0.008)], ["foot_r", "shin_r", Vector3(0.108, 0.09, 0.022)],
]

static var _skin: Skin
static var _shader: Shader
static var _meshes: Dictionary = {}
var ids: Dictionary = {}
var parts: Dictionary = {}
var materials: Array[ShaderMaterial] = []
## Where the head should turn, in radians (yaw, pitch); smoothed here.
var look_goal := Vector2.ZERO
var _look := Vector2.ZERO
var _phase := 0.0
var _move := 0.0          # 0 standing .. 1 moving
var _run := 0.0
var _clock := randf() * 20.0
## Holds a phone, radio or cane still instead of swinging this arm.
var still_right_arm := false

func _init() -> void:
	var abs_pos := {}
	for b in BONES:
		var i := add_bone(b[0])
		ids[b[0]] = i
		abs_pos[b[0]] = b[2]
		var local: Vector3 = b[2]
		if b[1] != "":
			set_bone_parent(i, ids[b[1]])
			local -= abs_pos[b[1]]
		set_bone_rest(i, Transform3D(Basis(), local))
		set_bone_pose_position(i, local)
	if _skin == null:
		_skin = Skin.new()
		for i in BONES.size():
			_skin.add_bind(i, Transform3D(Basis(), -(BONES[i][2] as Vector3)))
		_shader = load("res://assets/shaders/character.gdshader")

func material(base: Color, rough := 0.8, weave := 0.0, skin := 0.0, rim := 0.25) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("weave", weave)
	m.set_shader_parameter("skin", skin)
	m.set_shader_parameter("rim", rim)
	materials.append(m)
	return m

func wear(part: String, m: Material, shadow := true) -> MeshInstance3D:
	if not _meshes.has(part):
		_meshes[part] = load(DIR + part + ".res")
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = _meshes[part]
	mi.material_override = m
	mi.skin = _skin
	add_child(mi)
	mi.skeleton = NodePath("..")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts[part] = mi
	return mi

## Render layer for this person's own lights (see Player). Layer 1 stays off
## so the headlamp does not blind the back of the wearer's head.
func set_layer(layer: int) -> void:
	for p in parts.values():
		(p as MeshInstance3D).layers = 1 << (layer - 1)

func set_wet(v: float) -> void:
	for m in materials:
		m.set_shader_parameter("wet", v)

func _turn(bone: String, x: float, y := 0.0, z := 0.0) -> void:
	set_bone_pose_rotation(ids[bone], Quaternion.from_euler(Vector3(x, y, z)))

## speed in m/s. Steps are timed by distance, so feet do not slide.
func animate(speed: float, running: bool, delta: float) -> void:
	_clock += delta
	var k := 1.0 - exp(-delta * 9.0)
	_move = lerpf(_move, clampf(speed / 1.6, 0.0, 1.0), k)
	_run = lerpf(_run, 1.0 if running and speed > 3.6 else 0.0, 1.0 - exp(-delta * 6.0))
	var stride := lerpf(1.62, 2.6, _run)            # metres per full cycle
	_phase = fposmod(_phase + speed * delta / stride * TAU, TAU)
	_look = _look.lerp(look_goal, 1.0 - exp(-delta * 4.0))
	var s := sin(_phase)
	var c := cos(_phase)
	var br := sin(_clock * 1.7)                       # breathing
	var sw := sin(_clock * 0.55) * (1.0 - _move)      # idle weight shift
	var hip_amp := lerpf(0.41, 0.80, _run) * _move
	# Forward is -Z, so a positive x rotation swings a leg forward.
	for side in [["_l", 1.0, 0.0], ["_r", -1.0, PI]]:
		var n: String = side[0]
		var sg: float = side[1]
		var p: float = _phase + side[2]
		var thigh := sin(p) * hip_amp + lerpf(0.05, 0.22, _run) * _move
		# The knee folds while the leg travels forward and is nearly straight
		# under load, with a small give as the weight lands.
		var lift := maxf(cos(p + 0.25), 0.0)
		var knee := (pow(lift, 1.5) * lerpf(1.02, 1.75, _run) + 0.10 + 0.14 * maxf(-cos(p - 0.6), 0.0)) * _move + 0.035 * (1.0 - _move)
		var ankle := (-thigh * 0.35 + knee * 0.45 - 0.35 * maxf(-sin(p), 0.0) * (1.0 - lift)) * _move
		_turn("thigh" + n, thigh, 0.0, sg * -0.012 + sw * 0.018)
		_turn("shin" + n, -knee)
		_turn("foot" + n, ankle, sg * 0.10)
		# Arms swing against the legs; elbows bend more at a run.
		var arm := -sin(p) * lerpf(0.36, 0.72, _run) * _move
		var elbow := lerpf(0.16, 1.45, _run) * _move + 0.17 * (1.0 - _move) + maxf(-sin(p), 0.0) * 0.28 * _move
		if still_right_arm and n == "_r":
			arm *= 0.25
			elbow = 0.35
		var out := lerpf(0.0, 0.10, _run) + br * 0.008
		_turn("arm" + n, arm - 0.03 * _move, 0.0, -sg * out + sw * 0.01)
		_turn("fore" + n, elbow, sg * -0.12 * _run)
		_turn("hand" + n, 0.05, 0.0, 0.0)
	var twist := s * lerpf(0.10, 0.17, _run) * _move
	var lean := lerpf(0.035, 0.20, _run) * _move
	var bob := -absf(s) * lerpf(0.030, 0.050, _run) * _move + 0.012 * _move
	set_bone_pose_position(ids["hips"], Vector3(sw * 0.014 + c * 0.012 * _move, 0.95 + bob - 0.004 * absf(sw), 0.0))
	_turn("hips", -lean * 0.4, twist, c * 0.035 * _move + sw * 0.02)
	_turn("spine", -lean * 0.5 + br * 0.006, -twist * 0.9, -c * 0.030 * _move - sw * 0.026)
	_turn("chest", -lean * 0.35 - br * 0.014, -twist * 0.95, sw * 0.008)
	_turn("neck", lean * 0.4 + _look.y * 0.4, twist * 0.5 + _look.x * 0.4, 0.0)
	_turn("head", lean * 0.55 + _look.y * 0.6 + sin(_clock * 0.41) * 0.02, twist * 0.35 + _look.x * 0.6 + sin(_clock * 0.33) * 0.07 * (1.0 - _move), 0.0)
