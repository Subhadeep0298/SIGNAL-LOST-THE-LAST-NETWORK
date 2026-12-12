## Stylized engineer built from primitives: jacket, cargo pants, backpack with
## antenna, beanie and scarf. Cosmetics come from GameState.cosmetics.
class_name PlayerModel
extends Node3D

const JACKET_COLORS := [Color(0.85, 0.45, 0.15), Color(0.2, 0.45, 0.75), Color(0.25, 0.5, 0.3), Color(0.55, 0.15, 0.2), Color(0.3, 0.3, 0.33)]
const JACKET_NAMES := ["Hi-vis orange", "Field blue", "Olive", "Maroon", "Graphite"]
const SCARF_COLORS := [Color(0.85, 0.8, 0.7), Color(0.2, 0.8, 0.9), Color(0.9, 0.75, 0.2)]

var body: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var beanie: MeshInstance3D
var jacket_mat := StandardMaterial3D.new()
var scarf_mat := StandardMaterial3D.new()
var _phase := 0.0
## Overridden by survivor models (NpcModel) before _ready.
var skin_color := Color(0.78, 0.6, 0.47)
var pants_color := Color(0.2, 0.22, 0.25)
## Headlamp and backpack radio: the player's gear.
var gear := true

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	var pants := _mat(pants_color)
	var skin := _mat(skin_color)
	var boots := _mat(Color(0.12, 0.1, 0.09))
	var pack := _mat(Color(0.25, 0.28, 0.22))
	leg_l = _limb(Vector3(-0.13, 0.9, 0), 0.09, 0.85, pants, boots)
	leg_r = _limb(Vector3(0.13, 0.9, 0), 0.09, 0.85, pants, boots)
	# Torso (jacket)
	var torso := _capsule(0.27, 0.75, jacket_mat)
	torso.position = Vector3(0, 1.25, 0)
	body.add_child(torso)
	arm_l = _limb(Vector3(-0.34, 1.52, 0), 0.07, 0.62, jacket_mat, skin)
	arm_r = _limb(Vector3(0.34, 1.52, 0), 0.07, 0.62, jacket_mat, skin)
	# Head
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.36
	head.mesh = sm
	head.material_override = skin
	head.position = Vector3(0, 1.82, 0)
	body.add_child(head)
	# Scarf
	var scarf := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.12
	tm.outer_radius = 0.22
	scarf.mesh = tm
	scarf.material_override = scarf_mat
	scarf.position = Vector3(0, 1.63, 0)
	body.add_child(scarf)
	# Beanie
	beanie = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.18
	bm.height = 0.24
	bm.is_hemisphere = true
	beanie.mesh = bm
	beanie.material_override = _mat(Color(0.15, 0.17, 0.2))
	beanie.position = Vector3(0, 1.88, 0)
	body.add_child(beanie)
	if not gear:
		apply_cosmetics()
		return
	# Headlamp
	var lamp := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.1, 0.06, 0.05)
	lamp.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.emission_enabled = true
	lm.emission = Color(1, 0.95, 0.8)
	lm.emission_energy_multiplier = 3.0
	lamp.material_override = lm
	lamp.position = Vector3(0, 1.9, -0.17)
	body.add_child(lamp)
	# Backpack with a whip antenna
	var bp := MeshInstance3D.new()
	var bpm := BoxMesh.new()
	bpm.size = Vector3(0.42, 0.5, 0.22)
	bp.mesh = bpm
	bp.material_override = pack
	bp.position = Vector3(0, 1.3, 0.28)
	body.add_child(bp)
	var ant := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.008
	am.bottom_radius = 0.015
	am.height = 0.9
	ant.mesh = am
	ant.material_override = _mat(Color(0.1, 0.1, 0.1))
	ant.position = Vector3(0.15, 1.95, 0.32)
	body.add_child(ant)
	var tip := MeshInstance3D.new()
	var tsm := SphereMesh.new()
	tsm.radius = 0.03
	tsm.height = 0.06
	tip.mesh = tsm
	var tipm := StandardMaterial3D.new()
	tipm.emission_enabled = true
	tipm.emission = Color(0.3, 1.0, 1.0)
	tipm.emission_energy_multiplier = 4.0
	tip.material_override = tipm
	tip.position = Vector3(0.15, 2.4, 0.32)
	body.add_child(tip)
	apply_cosmetics()
	EventBus.cosmetics_changed.connect(apply_cosmetics)

## Adds a primitive mesh to the body (used for survivor accessories).
func add_part(mesh: Mesh, color: Color, pos: Vector3, rot := Vector3.ZERO, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := _mat(color)
	if emissive:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.0
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	body.add_child(mi)
	return mi

func apply_cosmetics() -> void:
	var c := GameState.cosmetics
	jacket_mat.albedo_color = JACKET_COLORS[clampi(int(c.get("jacket", 0)), 0, JACKET_COLORS.size() - 1)]
	jacket_mat.roughness = 0.75
	scarf_mat.albedo_color = SCARF_COLORS[clampi(int(c.get("scarf", 0)), 0, SCARF_COLORS.size() - 1)]
	beanie.visible = bool(c.get("beanie", true))

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

func _capsule(r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = m
	return mi

## A limb pivoting at `pivot` (hip/shoulder), hanging down.
func _limb(pivot: Vector3, r: float, length: float, m: Material, end_mat: Material) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	body.add_child(p)
	var seg := _capsule(r, length, m)
	seg.position = Vector3(0, -length / 2.0, 0)
	p.add_child(seg)
	var end := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(r * 2.2, r * 1.4, r * 3.2)
	end.mesh = bm
	end.material_override = end_mat
	end.position = Vector3(0, -length + 0.02, -r * 0.6)
	p.add_child(end)
	return p

func animate(speed: float, running: bool, delta: float) -> void:
	var amp := clampf(speed / 3.5, 0.0, 1.3)
	if speed > 0.2:
		_phase += delta * (11.0 if running else 8.0)
	else:
		_phase = lerpf(_phase, round(_phase / PI) * PI, delta * 8.0)
	var swing := sin(_phase) * 0.6 * amp
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	arm_l.rotation.x = -swing * 0.8
	arm_r.rotation.x = swing * 0.8
	body.position.y = absf(sin(_phase)) * 0.05 * amp
	# Idle breathing
	body.scale.y = 1.0 + sin(Time.get_ticks_msec() / 700.0) * 0.008
	body.rotation.x = -0.08 * amp if running else 0.0
