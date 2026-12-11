## Validates every asset in data/assets/manifest.json against its category
## budget: file present and importable, triangles, surfaces, texture size,
## file size, required animations. Runs in CI (tools/ci/validate.sh).
##   godot --headless --path . --script res://tools/assets/validate_assets.gd
extends SceneTree

func _init() -> void:
	await process_frame
	var v: RefCounted = load("res://tools/assets/asset_checks.gd").new()
	var report: Array = v.check_all()
	var bad := 0
	for r in report:
		print("%s  %-20s %-9s tris=%5d surf=%d tex=%4d kb=%4d %s" % ["OK  " if r["ok"] else "FAIL", r["id"], r["category"], r["triangles"], r["surfaces"], r["max_texture"], r["kb"], "; ".join(r["problems"])])
		if not r["ok"]:
			bad += 1
	print("\nASSETS: %d checked, %d failed" % [report.size(), bad])
	quit(1 if bad > 0 else 0)
