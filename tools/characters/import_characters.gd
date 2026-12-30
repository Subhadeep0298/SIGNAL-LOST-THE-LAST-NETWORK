## Turns the raw .part files from build_characters.py into skinned, compressed
## meshes with LODs in assets/characters/.
## Usage: godot --headless --path . --script res://tools/characters/import_characters.gd -- /tmp/characters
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
		a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(ic * 4).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(60.0, 60.0, [])
		var m := im.get_mesh()
		# Generous box: a swinging arm must not be culled at the screen edge.
		m.custom_aabb = AABB(Vector3(-0.7, -0.1, -0.8), Vector3(1.4, 2.3, 1.6))
		ResourceSaver.save(m, "res://assets/characters/%s.res" % file.get_basename(), ResourceSaver.FLAG_COMPRESS)
	print("done")
	quit()
