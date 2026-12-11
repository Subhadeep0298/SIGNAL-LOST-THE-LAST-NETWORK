## See export_glb.gd.
extends Node

func build(e: Dictionary) -> Node3D:
	match e.get("source", ""):
		"EquipmentModels":
			return EquipmentModels.build(e["id"])
		"ComponentModels":
			return ComponentModels.build(e["id"])
		"CharacterBaker":
			return CharacterBaker.bake(self)
	return null

func run() -> int:
	var failed := 0
	for e in AssetLibrary.manifest()["assets"]:
		if e.get("source", "") == "authored":
			continue
		var n := build(e)
		if n == null:
			print("SKIP  %s (no builder)" % e["id"])
			failed += 1
			continue
		if not n.is_inside_tree():
			add_child(n)
		for c in n.get_children():
			_own(c, n)
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_scene(n, st)
		var path := ProjectSettings.globalize_path(e["path"])
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if err == OK:
			err = doc.write_to_filesystem(st, path)
		print("%s  %-20s -> %s" % ["OK  " if err == OK else "FAIL", e["id"], e["path"]])
		if err != OK:
			failed += 1
		n.queue_free()
		await get_tree().process_frame
	return 1 if failed > 0 else 0

func _own(n: Node, owner: Node) -> void:
	n.owner = owner
	for c in n.get_children():
		_own(c, owner)
