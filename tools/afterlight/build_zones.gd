## Converts the raw Afterlight .meshbin files into chunked, compressed scenes
## with automatic LODs: afterlight/zones/<id>.scn. Each chunk is one
## MeshInstance3D covering CELL metres, so the camera only draws what it sees
## and every chunk stays under the renderer's lights-per-mesh limit.
## Usage: godot --headless --path . --script res://tools/afterlight/build_zones.gd -- <raw dir>
extends SceneTree

const CELL := 11.0
const SKIP := ["head", "jacket", "arm", "leg", "boot", "bag"]

## The street's car and van have their own models (tools/vehicles), so the tyres
## and roof racks modelled for the old boxes are left out: [position, yaw].
const VEHICLES := [[Vector3(5.5, 0, -15), -0.6], [Vector3(-10.5, 0, -19), 0.25]]

func _replaced(id: String, cell: String, mid: Vector3) -> bool:
	if id != "home" or not cell in ["paint", "steel"]:
		return false
	for v in VEHICLES:
		var q: Vector3 = Transform3D(Basis(Vector3.UP, v[1]), v[0]).affine_inverse() * mid
		if absf(q.x) < 2.0 and absf(q.z) < 2.6 and q.y > 0.03:
			return true
	return false

func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	var cells: Array = JSON.parse_string(FileAccess.get_file_as_string("res://afterlight/city.json")).cells
	for f in DirAccess.get_files_at(src):
		if f.get_extension() == "meshbin" and not f.get_basename() in SKIP:
			_convert(src.path_join(f), f.get_basename(), cells)
	quit()

func _convert(path: String, id: String, cells: Array) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var chunks := {}   # Vector2i -> {slot: arrays}
	for s in f.get_32():
		var slot := f.get_32()
		var count := f.get_32()
		var icount := f.get_32()
		var v := f.get_buffer(count * 12).to_vector3_array()
		var n := f.get_buffer(count * 12).to_vector3_array()
		var t := f.get_buffer(count * 16).to_float32_array()
		var uv := f.get_buffer(count * 8).to_vector2_array()
		var c := f.get_buffer(count * 16).to_color_array()
		var idx := f.get_buffer(icount * 4).to_int32_array()
		for i in range(0, icount, 3):
			var mid := (v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0
			if _replaced(id, cells[slot], mid):
				continue
			var key := Vector2i(floori(mid.x / CELL), floori(mid.z / CELL))
			if not chunks.has(key):
				chunks[key] = {}
			if not chunks[key].has(slot):
				chunks[key][slot] = {"map": {}, "v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
			var g: Dictionary = chunks[key][slot]
			for k in 3:
				var o := idx[i + k]
				if not g.map.has(o):
					g.map[o] = g.v.size()
					g.v.append(v[o])
					g.n.append(n[o])
					g.t.append_array(t.slice(o * 4, o * 4 + 4))
					g.uv.append(uv[o])
					g.c.append(c[o])
				g.i.append(g.map[o])
	var root := Node3D.new()
	root.name = "Structures"
	var tris := 0
	for key in chunks:
		var im := ImporterMesh.new()
		for slot in chunks[key]:
			var g: Dictionary = chunks[key][slot]
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = g.v
			a[Mesh.ARRAY_NORMAL] = g.n
			a[Mesh.ARRAY_TANGENT] = g.t
			a[Mesh.ARRAY_TEX_UV] = g.uv
			a[Mesh.ARRAY_COLOR] = g.c
			a[Mesh.ARRAY_INDEX] = g.i
			tris += g.i.size() / 3
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, cells[slot], Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(45.0, 60.0, [])
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d_%d" % [key.x + 50, key.y + 50]
		mi.mesh = im.get_mesh()
		root.add_child(mi)
		mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://afterlight/zones/%s.scn" % id, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d chunks, %d triangles" % [id, chunks.size(), tris])
	root.free()
