## Exports the procedural engineer as a low-poly, palette-coloured GLB with
## baked idle / walk / run animations (characters category of the pipeline).
## Each joint becomes one mesh; colours are the true average colours of the
## in-game PBR materials. Intended for NPC survivors and distant LODs; the
## player keeps the procedural model (runtime cosmetics and animation).
class_name CharacterBaker
extends RefCounted

const PBR = preload("res://scripts/world/pbr.gd")

const FPS := 30.0
## [name, speed m/s, running, seconds]
const CLIPS := [["idle", 0.0, false, 2.0], ["walk", 3.4, false, 2.0 * PI / 8.0], ["run", 5.8, true, 2.0 * PI / 11.0]]

static func joints(model: PlayerModel) -> Array:
	var out: Array = [model.body, model.leg_l, model.leg_r, model.arm_l, model.arm_r]
	out.append_array(model._knees)
	out.append_array(model._elbows)
	return out

static func _avg_color(m: Material) -> Color:
	var bm := m as BaseMaterial3D
	if bm == null:
		return Color(0.5, 0.5, 0.5)
	var c := bm.albedo_color
	if bm.has_meta("pbr_set"):
		var neutral: float = PBR.SETS[bm.get_meta("pbr_set")][1]
		if neutral > 0.0:
			c = Color(c.r * neutral, c.g * neutral, c.b * neutral, c.a)
	if bm.emission_enabled:
		c = c.lerp(bm.emission, 0.5)
	return c

## Replaces every joint's meshes with one palette mesh (vertex colours).
static func _to_palette(pivot: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for c in pivot.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var col := _avg_color(mi.material_override)
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var cols := PackedColorArray()
		cols.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		cols.fill(col)
		arrays[Mesh.ARRAY_COLOR] = cols
		var tmp := ArrayMesh.new()
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		st.append_from(tmp, 0, mi.transform)
		pivot.remove_child(mi)
		mi.free()
		n += 1
	if n == 0:
		return
	var out := MeshInstance3D.new()
	out.name = pivot.name + "Mesh"
	out.mesh = st.commit()
	out.material_override = MeshKit.palette()
	pivot.add_child(out)

## Builds the export scene. `parent` must be inside the tree (PlayerModel
## needs _ready). Caller frees the returned node.
static func bake(parent: Node) -> Node3D:
	var root := Node3D.new()
	root.name = "engineer"
	parent.add_child(root)
	var model := PlayerModel.new()
	model.name = "Model"
	model.low_poly = true
	root.add_child(model)
	var pivots: Array = [model]
	for n in model.find_children("*", "Node3D", true, false):
		if not (n is MeshInstance3D) and not (n is Light3D):
			pivots.append(n)
	for pivot in pivots:
		_to_palette(pivot)
	for l in model.find_children("*", "Light3D", true, false):
		l.get_parent().remove_child(l)
		l.free()
	var js := joints(model)
	var rest := {}
	for j in js:
		rest[j] = [j.position, j.rotation]
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	for clip in CLIPS:
		for j in js:
			j.position = rest[j][0]
			j.rotation = rest[j][1]
		model._phase = 0.0
		var a := Animation.new()
		a.length = clip[3]
		a.loop_mode = Animation.LOOP_LINEAR
		var tracks := {}
		for j in js:
			var path := NodePath(str(root.get_path_to(j)))
			var tr := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr, path)
			tracks[j] = tr
		var bob := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(bob, NodePath(str(root.get_path_to(model.body))))
		var frames := int(round(clip[3] * FPS))
		for f in frames + 1:
			if f > 0:
				model.animate(clip[1], clip[2], 1.0 / FPS)
			var t := minf(f / FPS, clip[3])
			for j in js:
				a.rotation_track_insert_key(tracks[j], t, j.quaternion)
			a.position_track_insert_key(bob, t, model.body.position)
		lib.add_animation(clip[0], a)
	ap.add_animation_library("", lib)
	for j in js:
		j.position = rest[j][0]
		j.rotation = rest[j][1]
	_own(root, root)
	return root

static func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)
