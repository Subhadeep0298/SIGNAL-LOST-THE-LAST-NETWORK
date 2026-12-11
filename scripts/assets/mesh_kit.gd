## Builds one low-poly mesh from primitive parts with per-part vertex colours.
## Every asset made with it uses a single shared "palette" material, so many
## assets in the same area batch into one draw call.
class_name MeshKit
extends RefCounted

var _st := SurfaceTool.new()
var _parts := 0

func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _add(m: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var arrays: Array = m.get_mesh_arrays()
	var cols := PackedColorArray()
	cols.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(color)
	arrays[Mesh.ARRAY_COLOR] = cols
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_st.append_from(tmp, 0, xf)
	_parts += 1

static func xf(pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(scl)
	return Transform3D(b, pos)

func box(size: Vector3, pos: Vector3, color: Color, rot_deg := Vector3.ZERO) -> MeshKit:
	var m := BoxMesh.new()
	m.size = size
	_add(m, xf(pos, rot_deg), color)
	return self

func cyl(radius: float, height: float, pos: Vector3, color: Color, rot_deg := Vector3.ZERO, segments := 10, top_radius := -1.0) -> MeshKit:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	_add(m, xf(pos, rot_deg), color)
	return self

func sphere(radius: float, pos: Vector3, color: Color, scl := Vector3.ONE, segments := 10) -> MeshKit:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = maxi(segments / 2, 3)
	_add(m, xf(pos, Vector3.ZERO, scl), color)
	return self

func part_count() -> int:
	return _parts

func commit() -> ArrayMesh:
	return _st.commit()

## The shared palette material (vertex colour as albedo).
static var _palette: StandardMaterial3D

static func palette() -> StandardMaterial3D:
	if _palette == null:
		_palette = StandardMaterial3D.new()
		_palette.resource_name = "asset_palette"
		_palette.vertex_color_use_as_albedo = true
		_palette.roughness = 0.55
		_palette.set_meta("palette", true)
	return _palette

## A MeshInstance3D named `name` with the committed mesh and palette material.
func instance(name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = commit()
	mi.material_override = palette()
	return mi
