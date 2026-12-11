## Prints the mobile layout audit.
## Run: godot --headless --path . --script res://tests/ui_audit_report.gd
extends SceneTree

func _init() -> void:
	await process_frame
	var runner: Node = load("res://tests/ui_audit_runner.gd").new()
	root.add_child(runner)
	runner.finished.connect(func(code): quit(code))
	runner.run()
