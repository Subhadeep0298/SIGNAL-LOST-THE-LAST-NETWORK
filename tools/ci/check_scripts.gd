## CI validation: every GDScript compiles and every data resource loads.
## Run: godot --headless --path . --script res://tools/ci/check_scripts.gd
## (Waits a frame so autoloads exist before class_name scripts compile.)
extends SceneTree

var failures: Array = []
var checked := 0

func _init() -> void:
	await process_frame
	for root in ["res://scripts", "res://tests", "res://tools"]:
		_walk(root)
	print("\nVALIDATION: %d files checked, %d failed" % [checked, failures.size()])
	for f in failures:
		print("  FAILED  ", f)
	quit(1 if failures.size() > 0 else 0)

func _walk(dir_path: String) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		_walk(dir_path.path_join(sub))
	for f in d.get_files():
		var p := dir_path.path_join(f)
		if f.ends_with(".gd"):
			_check_script(p)
		elif f.ends_with(".tres") or f.ends_with(".tscn"):
			_check_resource(p)
	if dir_path == "res://scripts":
		_walk_data("res://data")
		_check_resource("res://scenes/main.tscn")

func _walk_data(dir_path: String) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		_walk_data(dir_path.path_join(sub))
	for f in d.get_files():
		if f.ends_with(".tres"):
			_check_resource(dir_path.path_join(f))

func _check_script(p: String) -> void:
	if p == get_script().resource_path:
		return
	checked += 1
	# A fresh, uncached load compiles the file; a parse/compile error gives
	# null or a script that cannot be instantiated.
	var s := ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	if s == null or not s.can_instantiate():
		failures.append(p + " (compile error)")

func _check_resource(p: String) -> void:
	checked += 1
	if ResourceLoader.load(p) == null:
		failures.append(p + " (resource does not load)")
