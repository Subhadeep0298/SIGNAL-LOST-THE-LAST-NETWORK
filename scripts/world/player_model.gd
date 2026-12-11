## The engineer: built procedurally with realistic proportions and PBR
## fabric, rubber and skin. Jacket with reflective tape, cargo trousers with
## knee joints, gloves, boots, a field backpack with a whip antenna, scarf,
## beanie and headlamp. Cosmetics come from GameState.cosmetics.
class_name PlayerModel
extends Node3D

const PBR = preload("res://scripts/world/pbr.gd")

const JACKET_COLORS := [Color(0.85, 0.45, 0.15), Color(0.2, 0.45, 0.75), Color(0.25, 0.5, 0.3), Color(0.55, 0.15, 0.2), Color(0.3, 0.3, 0.33)]
const JACKET_NAMES := ["Hi-vis orange", "Field blue", "Olive", "Maroon", "Graphite"]
const SCARF_COLORS := [Color(0.85, 0.8, 0.7), Color(0.2, 0.8, 0.9), Color(0.9, 0.75, 0.2)]

var body: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var _knees: Array = []    # [pivot, side]
var _elbows: Array = []
var beanie: Node3D
var jacket_mat: BaseMaterial3D
var scarf_mat: BaseMaterial3D
var _phase := 0.0
## Set before adding to the tree to cap primitive segment counts (used by
## the GLB exporter to meet the character triangle budget).
var low_poly := false

func _ready() -> void:
	jacket_mat = PBR.make("fabric", JACKET_COLORS[0], 0.85, 0.0, false, 0.6)
	scarf_mat = PBR.make("fabric", SCARF_COLORS[0], 1.0, 0.0, false, 0.4)
	body = Node3D.new()
	add_child(body)
	var pants := PBR.make("fabric", Color(0.17, 0.19, 0.2), 0.95, 0.0, false, 0.5)
	var boots := PBR.make("plastic", Color(0.1, 0.075, 0.06), 0.8, 0.0, false)
	var sole := _mat(Color(0.03, 0.03, 0.03), 0.9)
	var gloves := PBR.make("plastic", Color(0.08, 0.08, 0.085), 0.7, 0.0, false, 0.3)
	var skin := _mat(Color(0.72, 0.53, 0.41), 0.55)
	var tape := _mat(Color(0.8, 0.82, 0.8), 0.25)
	tape.metallic_specular = 1.0
	tape.emission_enabled = true
	tape.emission = Color(0.6, 0.62, 0.6)
	tape.emission_energy_multiplier = 0.15   # retro-reflective glint
	var pack := PBR.make("fabric", Color(0.2, 0.23, 0.18), 0.95, 0.0, false, 0.5)
	var strap := PBR.make("fabric", Color(0.06, 0.06, 0.065), 0.9, 0.0, false, 0.3)
	var metal := _mat(Color(0.6, 0.62, 0.65), 0.3)
	metal.metallic = 0.9

	# Legs: hip pivot -> thigh, knee pivot -> shin -> boot.
	leg_l = _leg(-0.11, pants, boots, sole)
	leg_r = _leg(0.11, pants, boots, sole)
	# Pelvis + belt
	var hips := _capsule(0.17, 0.42, pants)
	hips.rotation_degrees.z = 90
	hips.position = Vector3(0, 0.95, 0)
	hips.scale = Vector3(1.0, 1.0, 0.85)
	body.add_child(hips)
	_box(body, Vector3(0.38, 0.06, 0.26), Vector3(0, 1.02, 0), _mat(Color(0.12, 0.09, 0.06), 0.5))
	_box(body, Vector3(0.07, 0.05, 0.02), Vector3(0, 1.02, -0.135), metal)

	# Torso: jacket, broad at the shoulders, with hem, zip, collar and tape.
	var torso := _capsule(0.21, 0.66, jacket_mat)
	torso.position = Vector3(0, 1.3, 0)
	torso.scale = Vector3(1.18, 1.0, 0.78)
	body.add_child(torso)
	var chest := _capsule(0.2, 0.5, jacket_mat)
	chest.rotation_degrees.z = 90
	chest.position = Vector3(0, 1.48, 0)
	chest.scale = Vector3(1.0, 1.0, 0.8)
	body.add_child(chest)
	var hem := _cyl(0.255, 0.1, jacket_mat)
	hem.position = Vector3(0, 1.04, 0)
	hem.scale = Vector3(1.0, 1.0, 0.78)
	body.add_child(hem)
	_box(body, Vector3(0.025, 0.52, 0.02), Vector3(0, 1.3, -0.165), _mat(Color(0.1, 0.1, 0.1), 0.4))
	for y in [1.16, 1.28]:
		var band := _cyl(0.252, 0.04, tape)
		band.position = Vector3(0, y, 0)
		band.scale = Vector3(1.0, 1.0, 0.8)
		body.add_child(band)
	# Chest pocket with a handheld radio clipped to it.
	_box(body, Vector3(0.12, 0.13, 0.03), Vector3(0.11, 1.42, -0.17), jacket_mat)
	_box(body, Vector3(0.06, 0.12, 0.035), Vector3(-0.12, 1.44, -0.175), _mat(Color(0.05, 0.05, 0.05), 0.4))
	var rled := _mat(Color(0.1, 1.0, 0.3), 0.4)
	rled.emission_enabled = true
	rled.emission = Color(0.1, 1.0, 0.3)
	rled.emission_energy_multiplier = 3.0
	_box(body, Vector3(0.012, 0.012, 0.01), Vector3(-0.1, 1.49, -0.195), rled)
	# Hood folded behind the neck.
	var hood := _sphere(0.15, jacket_mat)
	hood.position = Vector3(0, 1.64, 0.12)
	hood.scale = Vector3(1.2, 0.6, 0.8)
	body.add_child(hood)

	# Arms: shoulder pivot -> upper arm, elbow pivot -> forearm -> glove.
	arm_l = _arm(-0.29, jacket_mat, gloves, tape)
	arm_r = _arm(0.29, jacket_mat, gloves, tape)

	# Neck, head, ears, nose, eyes.
	var neck := _cyl(0.06, 0.12, skin)
	neck.position = Vector3(0, 1.66, 0)
	body.add_child(neck)
	var head := _sphere(0.115, skin)
	head.position = Vector3(0, 1.79, -0.01)
	head.scale = Vector3(0.92, 1.08, 1.0)
	body.add_child(head)
	var jaw := _sphere(0.085, skin)
	jaw.position = Vector3(0, 1.73, -0.035)
	jaw.scale = Vector3(1.0, 0.8, 1.0)
	body.add_child(jaw)
	for sx in [-1.0, 1.0]:
		var ear := _sphere(0.025, skin)
		ear.position = Vector3(sx * 0.105, 1.79, 0.0)
		ear.scale = Vector3(0.5, 1.0, 0.8)
		body.add_child(ear)
		var eye := _sphere(0.012, _mat(Color(0.05, 0.04, 0.035), 0.2))
		eye.position = Vector3(sx * 0.04, 1.8, -0.112)
		body.add_child(eye)
	var nose := _box(body, Vector3(0.03, 0.045, 0.04), Vector3(0, 1.77, -0.125), skin)
	nose.rotation_degrees.x = -15
	var hair := _sphere(0.118, _mat(Color(0.07, 0.05, 0.04), 0.8))
	hair.position = Vector3(0, 1.815, 0.012)
	hair.scale = Vector3(0.95, 0.95, 1.0)
	body.add_child(hair)
	# Scarf wrapped round the neck, one tail hanging.
	var scarf := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.06
	tm.outer_radius = 0.14
	tm.rings = 16
	tm.ring_segments = 8
	scarf.mesh = tm
	scarf.material_override = scarf_mat
	scarf.position = Vector3(0, 1.64, 0)
	scarf.scale = Vector3(1.0, 1.4, 0.9)
	body.add_child(scarf)
	var tail := _box(body, Vector3(0.09, 0.28, 0.03), Vector3(0.06, 1.5, -0.2), scarf_mat)
	tail.rotation_degrees.z = -8
	# Beanie with a folded brim, and a headlamp on an elastic strap.
	beanie = Node3D.new()
	body.add_child(beanie)
	var cap_m := PBR.make("fabric", Color(0.14, 0.16, 0.19), 1.0, 0.0, false, 0.25)
	var cap := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.125
	bm.height = 0.17
	bm.is_hemisphere = true
	cap.mesh = bm
	cap.material_override = cap_m
	cap.position = Vector3(0, 1.84, 0.005)
	beanie.add_child(cap)
	var brim := _cyl(0.127, 0.05, cap_m)
	brim.position = Vector3(0, 1.85, 0.005)
	beanie.add_child(brim)
	var band2 := _cyl(0.121, 0.025, strap)
	band2.position = Vector3(0, 1.88, 0.005)
	body.add_child(band2)
	var lamp := _box(body, Vector3(0.07, 0.045, 0.04), Vector3(0, 1.88, -0.13), _mat(Color(0.1, 0.1, 0.1), 0.4))
	var lens := StandardMaterial3D.new()
	lens.emission_enabled = true
	lens.emission = Color(1, 0.95, 0.8)
	lens.emission_energy_multiplier = 4.0
	var lensm := _cyl(0.016, 0.01, lens)
	lensm.rotation_degrees.x = 90
	lensm.position = Vector3(0, 0, -0.022)
	lamp.add_child(lensm)

	# Backpack: main bag, lid, side pockets, shoulder straps, antenna.
	_box(body, Vector3(0.36, 0.48, 0.2), Vector3(0, 1.32, 0.25), pack)
	var lid := _box(body, Vector3(0.37, 0.08, 0.22), Vector3(0, 1.58, 0.25), pack)
	lid.rotation_degrees.x = 6
	for sx in [-1.0, 1.0]:
		_box(body, Vector3(0.06, 0.24, 0.14), Vector3(sx * 0.21, 1.22, 0.25), pack)
		var st := _box(body, Vector3(0.05, 0.45, 0.02), Vector3(sx * 0.12, 1.4, -0.16), strap)
		st.rotation_degrees.x = -4
		var st2 := _box(body, Vector3(0.05, 0.03, 0.4), Vector3(sx * 0.12, 1.62, 0.04), strap)
		st2.rotation_degrees.x = -8
	_box(body, Vector3(0.28, 0.14, 0.03), Vector3(0, 1.2, 0.36), strap)  # front pocket
	var radio_box := _box(body, Vector3(0.1, 0.06, 0.06), Vector3(0.14, 1.64, 0.32), _mat(Color(0.08, 0.08, 0.08), 0.5))
	radio_box.rotation_degrees.y = 10
	var ant := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.004
	am.bottom_radius = 0.01
	am.height = 0.85
	am.radial_segments = 6
	ant.mesh = am
	ant.material_override = metal
	ant.position = Vector3(0.15, 2.08, 0.33)
	ant.rotation_degrees.z = -4
	body.add_child(ant)
	var tip := _sphere(0.022, null)
	var tipm := StandardMaterial3D.new()
	tipm.emission_enabled = true
	tipm.emission = Color(0.3, 1.0, 1.0)
	tipm.emission_energy_multiplier = 5.0
	tip.material_override = tipm
	tip.position = Vector3(0.18, 2.5, 0.33)
	body.add_child(tip)
	# Stable joint names (used by the GLB exporter's animation tracks).
	body.name = "Body"
	beanie.name = "Beanie"
	for pair in [[leg_l, "LegL"], [leg_r, "LegR"], [arm_l, "ArmL"], [arm_r, "ArmR"]]:
		pair[0].name = pair[1]
	for i in _knees.size():
		_knees[i].name = "Knee" + ["L", "R"][i]
	for i in _elbows.size():
		_elbows[i].name = "Elbow" + ["L", "R"][i]
	if low_poly:
		for mi in find_children("*", "MeshInstance3D", true, false):
			mi.mesh = low_poly_mesh(mi.mesh)
	# Merge the pieces riding on each joint into one mesh per material: the
	# character drops from ~80 draw calls per light pass to ~25.
	for pivot in [body, beanie, lamp] + [leg_l, leg_r, arm_l, arm_r] + _knees + _elbows:
		_merge_parts(pivot)
	apply_cosmetics()
	EventBus.cosmetics_changed.connect(apply_cosmetics)

func apply_cosmetics() -> void:
	var c := GameState.cosmetics
	jacket_mat.albedo_color = _fabric_tint(JACKET_COLORS[clampi(int(c.get("jacket", 0)), 0, JACKET_COLORS.size() - 1)])
	scarf_mat.albedo_color = _fabric_tint(SCARF_COLORS[clampi(int(c.get("scarf", 0)), 0, SCARF_COLORS.size() - 1)])
	beanie.visible = bool(c.get("beanie", true))

## Plain (untextured, non-emissive, opaque) colour materials on one joint
## share a single vertex-colour material, so they merge into one mesh.
static var _plain_shared: StandardMaterial3D

static func _is_plain(m: Material) -> bool:
	var sm := m as StandardMaterial3D
	return sm != null and sm.albedo_texture == null and not sm.emission_enabled \
		and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and sm.metallic < 0.5

## Copy of a primitive mesh with its segment counts capped.
static func low_poly_mesh(m: Mesh) -> Mesh:
	if not (m is PrimitiveMesh):
		return m
	var d: PrimitiveMesh = m.duplicate()
	for prop in ["radial_segments", "ring_segments"]:
		if prop in d:
			d.set(prop, mini(d.get(prop), 8))
	if "rings" in d:
		d.set("rings", mini(d.get("rings"), 8 if d is TorusMesh else 4))
	return d

static func plain_material() -> StandardMaterial3D:
	if _plain_shared == null:
		_plain_shared = StandardMaterial3D.new()
		_plain_shared.vertex_color_use_as_albedo = true
		_plain_shared.roughness = 0.6
	return _plain_shared

func _merge_parts(pivot: Node3D) -> void:
	var groups := {}
	for c in pivot.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_child_count() > 0 or mi.material_override == null:
			continue
		var m: Material = mi.material_override
		var key: Variant = "plain" if _is_plain(m) else m
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	for key in groups:
		var list: Array = groups[key]
		var plain: bool = key is String
		if list.size() < 2 and not plain:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi in list:
			if plain:
				# Bake the part's colour into vertex colours.
				var arrays: Array = mi.mesh.surface_get_arrays(0)
				var cols := PackedColorArray()
				cols.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
				cols.fill((mi.material_override as StandardMaterial3D).albedo_color)
				arrays[Mesh.ARRAY_COLOR] = cols
				var tmp := ArrayMesh.new()
				tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				st.append_from(tmp, 0, mi.transform)
			else:
				st.append_from(mi.mesh, 0, mi.transform)
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		merged.material_override = plain_material() if plain else key
		pivot.add_child(merged)
		for mi in list:
			pivot.remove_child(mi)
			mi.queue_free()

func _fabric_tint(col: Color) -> Color:
	var n: float = PBR.SETS["fabric"][1]
	return Color(minf(col.r / n, 1.6), minf(col.g / n, 1.6), minf(col.b / n, 1.6))

func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _capsule(r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(h, r * 2.0)
	cm.radial_segments = 16
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = m
	return mi

func _cyl(r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	return mi

func _sphere(r: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	if m:
		mi.material_override = m
	return mi

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _leg(x: float, pants: Material, boots: Material, sole: Material) -> Node3D:
	var hip := Node3D.new()
	hip.position = Vector3(x, 0.93, 0)
	body.add_child(hip)
	var thigh := _capsule(0.085, 0.48, pants)
	thigh.position = Vector3(0, -0.22, 0)
	hip.add_child(thigh)
	_box(hip, Vector3(0.05, 0.14, 0.12), Vector3(signf(x) * 0.085, -0.26, 0.0), pants)  # cargo pocket
	var knee := Node3D.new()
	knee.position = Vector3(0, -0.45, 0)
	hip.add_child(knee)
	var shin := _capsule(0.07, 0.44, pants)
	shin.position = Vector3(0, -0.2, 0)
	knee.add_child(shin)
	var boot := _box(knee, Vector3(0.12, 0.12, 0.26), Vector3(0, -0.41, -0.04), boots)
	boot.name = "Boot"
	var ankle := _cyl(0.068, 0.12, boots)
	ankle.position = Vector3(0, -0.36, 0)
	knee.add_child(ankle)
	_box(knee, Vector3(0.13, 0.035, 0.28), Vector3(0, -0.47, -0.04), sole)
	_knees.append(knee)
	return hip

func _arm(x: float, sleeve: Material, glove: Material, tape: Material) -> Node3D:
	var sh := Node3D.new()
	sh.position = Vector3(x, 1.53, 0)
	body.add_child(sh)
	var shoulder := _sphere(0.085, sleeve)
	sh.add_child(shoulder)
	var upper := _capsule(0.068, 0.34, sleeve)
	upper.position = Vector3(0, -0.15, 0)
	upper.rotation_degrees.z = signf(x) * -4
	sh.add_child(upper)
	var elbow := Node3D.new()
	elbow.position = Vector3(signf(x) * 0.01, -0.3, 0)
	sh.add_child(elbow)
	var fore := _capsule(0.058, 0.3, sleeve)
	fore.position = Vector3(0, -0.13, 0)
	elbow.add_child(fore)
	var band := _cyl(0.061, 0.035, tape)
	band.position = Vector3(0, -0.1, 0)
	elbow.add_child(band)
	var cuff := _cyl(0.05, 0.04, glove)
	cuff.position = Vector3(0, -0.28, 0)
	elbow.add_child(cuff)
	var hand := _sphere(0.05, glove)
	hand.position = Vector3(0, -0.33, -0.01)
	hand.scale = Vector3(0.8, 1.2, 1.0)
	elbow.add_child(hand)
	_elbows.append(elbow)
	return sh

func animate(speed: float, running: bool, delta: float) -> void:
	var amp := clampf(speed / 3.5, 0.0, 1.3)
	if speed > 0.2:
		_phase += delta * (11.0 if running else 8.0)
	else:
		_phase = lerpf(_phase, round(_phase / PI) * PI, delta * 8.0)
	var swing := sin(_phase) * 0.55 * amp
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	# Knees bend on the trailing leg; elbows stay slightly bent.
	_knees[0].rotation.x = -maxf(0.0, -sin(_phase)) * 0.9 * amp
	_knees[1].rotation.x = -maxf(0.0, sin(_phase)) * 0.9 * amp
	arm_l.rotation.x = -swing * 0.8
	arm_r.rotation.x = swing * 0.8
	for e in _elbows:
		e.rotation.x = -0.15 - 0.35 * amp
	arm_l.rotation.z = -0.06
	arm_r.rotation.z = 0.06
	body.position.y = absf(sin(_phase)) * 0.04 * amp
	# Idle breathing and a slight torso twist when walking
	body.scale.y = 1.0 + sin(Time.get_ticks_msec() / 700.0) * 0.006
	body.rotation.y = sin(_phase) * 0.06 * amp
	body.rotation.x = -0.1 * amp if running else 0.0
