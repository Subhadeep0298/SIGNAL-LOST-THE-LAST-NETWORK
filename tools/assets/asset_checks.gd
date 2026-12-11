## Budget checks shared by the CLI validator and the test suite.
extends RefCounted

func triangles(n: Node) -> Dictionary:
	var tris := 0
	var surfaces := 0
	var max_tex := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			surfaces += 1
			var arr: Array = mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			if mat:
				for t in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture]:
					if t:
						max_tex = maxi(max_tex, maxi(t.get_width(), t.get_height()))
	return {"triangles": tris, "surfaces": surfaces, "max_texture": max_tex}

func check(e: Dictionary, budgets: Dictionary) -> Dictionary:
	var b: Dictionary = budgets.get(e["category"], {})
	var r := {"id": e["id"], "category": e["category"], "ok": true, "problems": [], "triangles": 0, "surfaces": 0, "max_texture": 0, "kb": 0}
	var path: String = e["path"]
	if not FileAccess.file_exists(path):
		r["problems"].append("missing file " + path)
		r["ok"] = false
		return r
	r["kb"] = int(FileAccess.get_file_as_bytes(path).size() / 1024)
	var ps := load(path) as PackedScene
	if ps == null:
		r["problems"].append("does not import (run godot --import)")
		r["ok"] = false
		return r
	var n := ps.instantiate()
	r.merge(triangles(n), true)
	if r["triangles"] > int(b.get("max_triangles", 1 << 30)):
		r["problems"].append("triangles %d > %d" % [r["triangles"], b["max_triangles"]])
	if r["surfaces"] > int(b.get("max_surfaces", 1 << 30)):
		r["problems"].append("surfaces %d > %d" % [r["surfaces"], b["max_surfaces"]])
	if r["max_texture"] > int(b.get("max_texture_px", 1 << 30)):
		r["problems"].append("texture %d px > %d" % [r["max_texture"], b["max_texture_px"]])
	if r["kb"] > int(b.get("max_file_kb", 1 << 30)):
		r["problems"].append("file %d KB > %d" % [r["kb"], b["max_file_kb"]])
	for anim in e.get("animations", []):
		var found := false
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			if (ap as AnimationPlayer).has_animation(anim):
				found = true
		if not found:
			r["problems"].append("missing animation '%s'" % anim)
	if r["triangles"] == 0:
		r["problems"].append("no geometry")
	n.free()
	r["ok"] = r["problems"].is_empty()
	return r

func check_all() -> Array:
	var m: Dictionary = AssetLibrary.manifest()
	var out: Array = []
	for e in m["assets"]:
		out.append(check(e, m["budgets"]))
	return out
