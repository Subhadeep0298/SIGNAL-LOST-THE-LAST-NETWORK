## Entry point for the automated tests.
## Run: godot --headless --path . --script res://tests/run_tests.gd
extends SceneTree

func _init() -> void:
	await process_frame
	# Load the real runner only now, after autoload singletons exist.
	var runner: Node = load("res://tests/test_runner.gd").new()
	root.add_child(runner)
	runner.finished.connect(func(code): quit(code))
	runner.run()
