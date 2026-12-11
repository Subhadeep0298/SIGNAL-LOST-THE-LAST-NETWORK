## Entry point for tests/drawcall_breakdown_runner.gd (needs a renderer).
extends SceneTree

func _init() -> void:
	await process_frame
	var r: Node = load("res://tests/drawcall_breakdown_runner.gd").new()
	root.add_child(r)
	r.run()
