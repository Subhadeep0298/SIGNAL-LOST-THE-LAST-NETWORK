## Runtime side of the asset pipeline: loads reusable GLB assets listed in
## data/assets/manifest.json and instantiates them as modular scenes.
##
## - `instantiate(id)` returns the GLB scene, or null if the file is missing.
## - `instantiate_or(id, fallback)` keeps the game working with the original
##   procedural builder when an asset has not been exported or authored yet.
## - Palette assets get the one shared vertex-colour material, set as
##   material_override, so World._merge_static batches them into a single
##   draw call per 12 m cell.
class_name AssetLibrary
extends RefCounted

const MANIFEST := "res://data/assets/manifest.json"

static var _manifest: Dictionary = {}
static var _by_id: Dictionary = {}

static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var txt := FileAccess.get_file_as_string(MANIFEST)
		var parsed = JSON.parse_string(txt)
		_manifest = parsed if parsed is Dictionary else {"assets": [], "budgets": {}}
		for a in _manifest.get("assets", []):
			_by_id[a["id"]] = a
	return _manifest

static func entry(id: String) -> Dictionary:
	manifest()
	return _by_id.get(id, {})

static func ids(category := "") -> Array:
	var out: Array = []
	for a in manifest().get("assets", []):
		if category == "" or a["category"] == category:
			out.append(a["id"])
	return out

static func has_file(id: String) -> bool:
	var e := entry(id)
	return not e.is_empty() and ResourceLoader.exists(e["path"])

static func instantiate(id: String) -> Node3D:
	var e := entry(id)
	if e.is_empty() or not ResourceLoader.exists(e["path"]):
		return null
	var ps := load(e["path"]) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.name = id
	if e.get("material", "") == "palette":
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = MeshKit.palette()
	return n

static func instantiate_or(id: String, fallback: Callable) -> Node3D:
	var n := instantiate(id)
	if n == null and fallback.is_valid():
		n = fallback.call()
	return n
