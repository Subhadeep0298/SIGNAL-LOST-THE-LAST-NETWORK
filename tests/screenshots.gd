## Visual QA: xvfb-run godot --fixed-fps 60 --path . --script res://tests/screenshots.gd
extends SceneTree

func _init() -> void:
	await process_frame
	var runner: Node = load("res://tests/screenshot_runner.gd").new()
	root.add_child(runner)
	await runner.run()
	quit()
