## Asset exporter: builds every manifest asset from its procedural source and
## writes it as a GLB. Re-run after changing a builder, then import:
##   godot --headless --path . --script res://tools/assets/export_glb.gd
##   godot --headless --path . --import
## Hand-made assets (Blender) are simply dropped at the manifest path instead;
## the exporter skips entries whose source is "authored".
extends SceneTree

func _init() -> void:
	await process_frame
	var runner: Node = load("res://tools/assets/export_runner.gd").new()
	root.add_child(runner)
	var code: int = await runner.run()
	quit(code)
