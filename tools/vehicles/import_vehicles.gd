## Turns the raw .part files from build_vehicles.py into meshes with LODs in
## assets/vehicles/.
## Usage: godot --headless --path . --script res://tools/vehicles/import_vehicles.gd -- /tmp/vehicles
extends SceneTree

func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(src):
		if file.get_extension() != "part":
			continue
		var f := FileAccess.open(src.path_join(file), FileAccess.READ)
		var n := f.get_32()
		var ic := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(ic * 4).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(60.0, 60.0, [])
		ResourceSaver.save(im.get_mesh(), "res://assets/vehicles/%s.res" % file.get_basename(), ResourceSaver.FLAG_COMPRESS)
	print("done")
	quit()
