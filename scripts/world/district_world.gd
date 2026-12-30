## One city district, built in code from its DistrictData when you arrive and
## freed when you leave. It sits far from the home street (ORIGIN) so the two
## never overlap, and reuses the home World's mesh and material helpers.
class_name DistrictWorld
extends Node3D

const ORIGIN := Vector3(0, 0, -1000)
## Where you arrive, in district space: the south edge, facing north.
const SPAWN := Vector3(0, 0.05, 9.0)
const EXIT_POS := Vector3(0, 0, 12.0)
const HALF_W := 21.0
const NORTH := -27.0
const SOUTH := 15.0

var data: DistrictData
var kit: World
var interactables: Dictionary = {}   # also registered in kit.interactables
var npcs: Dictionary = {}            # id -> Npc
var hazard_spots: Array = []         # [local pos, radius] for electric hazards
var _spark: CPUParticles3D
var _spark_t := 2.0
var _hazard_warned := false
var _npc_t := 2.0

func setup(d: DistrictData, w: World) -> void:
	data = d
	kit = w
	name = "District_" + d.id
	position = ORIGIN
	add_to_group("district")

func _ready() -> void:
	var root := Node3D.new()
	root.name = "Static"
	add_child(root)
	_build_ground(root)
	_build_edges(root)
	match data.theme:
		"residential": _residential(root)
		"market": _market(root)
		"industrial": _industrial(root)
		"hospital": _hospital(root)
		"university": _university(root)
		"lab": _lab(root)
		"substation": _substation(root)
		"tower": _tower(root)
		"bunker": _bunker(root)
		"settlement": _settlement(root)
		"harbor": _harbor(root)
		"earth_station": _earth_station(root)
		"level_b": _level_b(root)
		"platform": _platform(root)
	_build_exit(root)
	_build_containers(root)
	_build_notes(root)
	_build_cache(root)
	_dress()
	kit._merge_static(root)
	refresh_npcs()
	refresh_hunt_sites()
	refresh_net_site()
	refresh_restoration()
	refresh_story_sites()
	NetGrid.changed.connect(refresh_net_site)
	EventBus.npcs_changed.connect(refresh_npcs)
	EventBus.flag_set.connect(_on_flag)
	EventBus.skills_changed.connect(_refresh_cache_marker)

func _exit_tree() -> void:
	for id in interactables.keys():
		if kit and kit.interactables.get(id) == interactables[id]:
			kit.interactables.erase(id)

func _on_flag(f: String) -> void:
	refresh_npcs()
	refresh_restoration()
	refresh_story_sites()
	_refresh_cache_marker()
	if f.begins_with("rf_located_") or f.begins_with("rf_found_"):
		refresh_hunt_sites()

## Transmitters pinned down with the direction finder appear in their
## district as something to walk up to and investigate.
var _hunt_root: Node3D
func refresh_hunt_sites() -> void:
	if not is_inside_tree() or data == null:
		return
	if _hunt_root:
		for c in _hunt_root.get_children():
			if c is Interactable:
				kit.interactables.erase(c.id)
				interactables.erase(c.id)
		_hunt_root.queue_free()
	_hunt_root = Node3D.new()
	_hunt_root.name = "HuntSites"
	add_child(_hunt_root)
	for id in RfManager.sites_in(data.id):
		var s := RfSources.source(id)
		var pos: Vector3 = s["site"]
		var found: bool = RfManager.found(id)
		var metal := _surf("metal", "rf_site", Color(0.32, 0.34, 0.36), 0.5, 0.6)
		match id:
			"fm_voice":
				kit.box(_hunt_root, Vector3(1.2, 0.8, 0.7), pos + Vector3(0, 0.4, 0), _surf("wood", "rf_table", Color(0.35, 0.25, 0.16)), true)
				kit.box(_hunt_root, Vector3(0.35, 0.25, 0.2), pos + Vector3(-0.3, 0.92, 0), _m("rf_battery", Color(0.1, 0.1, 0.12), 0.6))
				kit.box(_hunt_root, Vector3(0.14, 0.06, 0.22), pos + Vector3(0.25, 0.83, 0), _m("rf_toy", Color(0.9, 0.3, 0.5), 0.5))
				kit.cyl(_hunt_root, 0.01, 0.7, pos + Vector3(0.3, 1.2, 0), metal)
			"vhf_hash":
				kit.box(_hunt_root, Vector3(1.0, 1.6, 0.6), pos + Vector3(0, 0.8, 0), metal, true)
				kit.box(_hunt_root, Vector3(2.4, 0.08, 1.4), pos + Vector3(-1.9, 0.9, 0.0), _m("rf_panel", Color(0.08, 0.12, 0.25), 0.2, 0.6), false, 0.3)
			_:
				kit.cyl(_hunt_root, 0.06, 2.2, pos + Vector3(0, 1.1, 0), metal, true)
				kit.box(_hunt_root, Vector3(0.6, 0.5, 0.3), pos + Vector3(0, 1.4, 0.2), _m("rf_box", Color(0.75, 0.75, 0.7), 0.6))
				kit.box(_hunt_root, Vector3(0.7, 0.04, 0.5), pos + Vector3(0, 2.25, 0), _m("rf_panel", Color(0.08, 0.12, 0.25), 0.2, 0.6))
		var lamp_on: bool = not found or id == "uhf_bursts"
		if lamp_on:
			var b := kit.omni(_hunt_root, pos + Vector3(0, 1.6, 0.4), Color(1.0, 0.25, 0.2) if id != "vhf_hash" else Color(1.0, 0.8, 0.3), 1.2, 4.0, World.BlinkLight)
			b.set("period", 0.8)
		var nm := String(s["site_name"])
		var it := add_interactable("rf_site_" + id, ("Look again: " if found else "Investigate: ") + nm.to_lower(), pos + Vector3(0, 0, 1.0), 2.0)
		it.prompt_provider = func() -> String:
			return ("Look again: " if RfManager.found(id) else "Investigate: ") + nm.to_lower()
		it.set_marker(not found)

## The network node site in this district: survey stakes until something is
## built, then a mast whose status lamp shows how the node is doing.
var _net_root: Node3D
var _net_sig := ""
func refresh_net_site() -> void:
	if not is_inside_tree() or data == null:
		return
	var id := NetSites.site_in(data.id)
	if id == "":
		return
	var st := String(NetGrid.status(id)["state"])
	var sig := "%s|%s" % [st, NetGrid.is_built(id)]
	if sig == _net_sig and _net_root != null:
		return
	_net_sig = sig
	if _net_root:
		_net_root.queue_free()
		_net_root = null
	var old_it: Node = interactables.get("net_node_" + id)
	if old_it:
		kit.interactables.erase("net_node_" + id)
		interactables.erase("net_node_" + id)
		old_it.queue_free()
	if not NetGrid.is_built(id) and not NetGrid.site_unlocked(id):
		return
	_net_root = Node3D.new()
	_net_root.name = "NetSite"
	add_child(_net_root)
	var pos: Vector3 = NetSites.site(id)["site"]
	var metal := _surf("metal", "net_mast", Color(0.55, 0.57, 0.6), 0.45, 0.7)
	if not NetGrid.is_built(id):
		var tape := _m("net_tape", Color(1.0, 0.55, 0.1), 0.6)
		for c in [Vector3(-0.7, 0, -0.7), Vector3(0.7, 0, -0.7), Vector3(-0.7, 0, 0.7), Vector3(0.7, 0, 0.7)]:
			kit.cyl(_net_root, 0.03, 0.8, pos + c + Vector3(0, 0.4, 0), _surf("wood", "net_stake", Color(0.5, 0.38, 0.22)))
		kit.box(_net_root, Vector3(1.45, 0.04, 0.04), pos + Vector3(0, 0.7, -0.7), tape)
		kit.box(_net_root, Vector3(1.45, 0.04, 0.04), pos + Vector3(0, 0.7, 0.7), tape)
		kit.box(_net_root, Vector3(0.04, 0.04, 1.45), pos + Vector3(-0.7, 0.7, 0), tape)
		kit.box(_net_root, Vector3(0.04, 0.04, 1.45), pos + Vector3(0.7, 0.7, 0), tape)
	else:
		var kind := NetSites.kind_of(id)
		var h := 9.0 if kind == "relay" else (6.0 if kind == "repeater" else 4.5)
		kit.box(_net_root, Vector3(1.2, 0.3, 1.2), pos + Vector3(0, 0.15, 0), _surf("concrete", "net_base", Color(0.45, 0.45, 0.45)), true)
		kit.cyl(_net_root, 0.09, h, pos + Vector3(0, h / 2.0, 0), metal, true, 0.06)
		kit.cyl(_net_root, 0.035, 1.8, pos + Vector3(0, h + 0.9, 0), _m("net_whip", Color(0.92, 0.92, 0.9), 0.4))
		kit.box(_net_root, Vector3(0.6, 0.7, 0.35), pos + Vector3(0, 1.3, 0.25), _m("net_box", Color(0.78, 0.78, 0.74), 0.6))
		var lamp := Color(0.3, 1.0, 0.5)
		match st:
			"fault": lamp = Color(1.0, 0.2, 0.15)
			"power": lamp = Color(0.7, 0.4, 1.0)
			"isolated", "busy": lamp = Color(1.0, 0.7, 0.2)
		kit.box(_net_root, Vector3(0.1, 0.1, 0.05), pos + Vector3(0.15, 1.5, 0.44), kit.emissive(lamp, 3.0, true))
		if NetGrid.power_source(id) == "solar":
			var panel := kit.box(_net_root, Vector3(1.6, 0.05, 1.0), pos + Vector3(0, h * 0.55, -0.6), _m("rf_panel", Color(0.08, 0.12, 0.25), 0.2, 0.6))
			panel.rotation.x = -0.6
	var nm := String(NetSites.site(id)["name"])
	var it := add_interactable("net_node_" + id, "", pos + Vector3(0, 0, 1.2), 2.0)
	it.prompt_provider = func() -> String:
		if not NetGrid.is_built(id):
			return "Node site: " + nm.to_lower()
		var f := NetGrid.fault(id)
		return ("Check the fault: " if f != "" else "Network node: ") + nm.to_lower()
	it.set_marker(not NetGrid.is_built(id) or NetGrid.fault(id) != "")

## Restoration projects with a control point here: the place before and
## after you put it back into service.
var _rest_root: Node3D
var _rest_sig := ""
func refresh_restoration() -> void:
	if not is_inside_tree() or data == null:
		return
	var ids := Restoration.in_district(data.id)
	if ids.is_empty():
		return
	var sig := ""
	for id in ids:
		sig += "%s:%s:%s|" % [id, Restoration.is_done(id), Restoration.available(id)]
	if sig == _rest_sig and _rest_root != null:
		return
	_rest_sig = sig
	if _rest_root:
		_rest_root.queue_free()
		_rest_root = null
	for id in ids:
		var key: String = "restore_" + String(id)
		var old_it: Node = interactables.get(key)
		if old_it:
			kit.interactables.erase(key)
			interactables.erase(key)
			old_it.queue_free()
	_rest_root = Node3D.new()
	_rest_root.name = "Restoration"
	add_child(_rest_root)
	for id in ids:
		var rid: String = id
		var p: Dictionary = Restoration.project(rid)
		var pos: Vector3 = p["site"]
		var done := Restoration.is_done(rid)
		match rid:
			"substation": _restore_substation(pos, done)
			"shelter": _restore_shelter(pos, done)
		var it := add_interactable("restore_" + rid, "", pos + Vector3(0, 0, 1.2), 1.8)
		var nm := String(p["name"])
		var site_name := String(p.get("site_name", nm))
		it.prompt_provider = func() -> String:
			if rid == "shelter" and Restoration.pantry_ready():
				return "Shelter pantry: collect today's share"
			if Restoration.is_done(rid):
				return site_name + " (working)"
			return "Restore: " + nm.to_lower()
		it.set_marker((not done and Restoration.available(rid)) or (rid == "shelter" and Restoration.pantry_ready()))

func _restore_substation(pos: Vector3, done: bool) -> void:
	var grey := _surf("metal", "feeder", Color(0.42, 0.46, 0.44), 0.55, 0.5)
	kit.box(_rest_root, Vector3(1.2, 1.7, 0.7), pos + Vector3(0, 0.85, -0.2), grey, true)
	kit.box(_rest_root, Vector3(0.5, 0.08, 0.04), pos + Vector3(0, 1.45, 0.17), _m("feeder_plate", Color(0.9, 0.75, 0.2), 0.5))
	var lamp := Color(0.3, 1.0, 0.45) if done else Color(1.0, 0.2, 0.12)
	kit.box(_rest_root, Vector3(0.1, 0.1, 0.05), pos + Vector3(0.35, 1.25, 0.17), kit.emissive(lamp, 3.0, true))
	# Yard floodlights on poles by the transformers, lit once the bay runs.
	var pole := _surf("metal", "flood_pole", Color(0.3, 0.32, 0.33), 0.6, 0.5)
	for fp in [Vector3(-9, 0, -11), Vector3(9, 0, -11), Vector3(0, 0, -25)]:
		kit.cyl(_rest_root, 0.07, 7.0, fp + Vector3(0, 3.5, 0), pole)
		var head_col := Color(0.95, 0.95, 0.85) if done else Color(0.15, 0.15, 0.15)
		kit.box(_rest_root, Vector3(0.7, 0.3, 0.35), fp + Vector3(0, 7.0, 0.2), kit.emissive(head_col, 3.0 if done else 0.0, true))
		if done:
			kit.omni(_rest_root, fp + Vector3(0, 6.5, 1.0), Color(0.95, 0.95, 0.85), 2.6, 16.0)

func _restore_shelter(pos: Vector3, done: bool) -> void:
	# The church hall's front: a wall with a door, two windows and a sign.
	var brick := _surf("concrete", "hall_wall", Color(0.45, 0.32, 0.28))
	var base := pos + Vector3(1.8, 0, -1.4)
	kit.box(_rest_root, Vector3(4.2, 3.4, 0.4), base + Vector3(0, 1.7, 0), brick, true)
	kit.box(_rest_root, Vector3(4.6, 0.3, 0.8), base + Vector3(0, 3.5, 0.1), _surf("concrete", "hall_eave", Color(0.3, 0.28, 0.27)))
	kit.box(_rest_root, Vector3(1.1, 2.1, 0.06), base + Vector3(-0.9, 1.05, 0.22), _m("hall_door", Color(0.25, 0.17, 0.1), 0.7))
	var win_col := Color(1.0, 0.75, 0.4) if done else Color(0.06, 0.07, 0.09)
	for wx in [0.4, 1.4]:
		kit.box(_rest_root, Vector3(0.75, 0.9, 0.06), base + Vector3(wx, 1.8, 0.22), kit.emissive(win_col, 2.2 if done else 0.0, true))
	var sign_text := "SHELTER  OPEN" if done else "SHELTER"
	kit.label3d(_rest_root, sign_text, base + Vector3(0, 2.9, 0.23), Color(1.0, 0.85, 0.45) if done else Color(0.45, 0.42, 0.38), 34, 0.0, done)
	if done:
		kit.omni(_rest_root, base + Vector3(0, 2.6, 1.4), Color(1.0, 0.72, 0.4), 1.8, 7.0)
		# Pantry crates by the door.
		var crate := _surf("wood", "pantry_crate", Color(0.45, 0.34, 0.2))
		kit.box(_rest_root, Vector3(0.6, 0.45, 0.45), pos + Vector3(-0.9, 0.22, -0.6), crate, true)
		kit.box(_rest_root, Vector3(0.5, 0.4, 0.4), pos + Vector3(-0.9, 0.65, -0.6), crate)
	else:
		# Boards across the door until it reopens.
		var board := _surf("wood", "hall_board", Color(0.4, 0.3, 0.2))
		for k in 2:
			var b := kit.box(_rest_root, Vector3(1.3, 0.14, 0.05), base + Vector3(-0.9, 0.8 + k * 0.7, 0.27), board)
			b.rotation.z = 0.25 if k == 0 else -0.2

## Places and hidden recordings from Chapters 3 to 6 (Saga.SITES).
var _saga_root: Node3D
var _saga_sig := "-"
func refresh_story_sites() -> void:
	if not is_inside_tree() or data == null:
		return
	var ids := Saga.sites_in(data.id)
	var sig := ",".join(ids)
	for id in ids:
		sig += "|%s" % Saga.site_wanted(id)
	if sig == _saga_sig:
		return
	_saga_sig = sig
	if _saga_root:
		_saga_root.queue_free()
	for key in interactables.keys():
		if String(key).begins_with("saga_"):
			var old_it: Node = interactables[key]
			kit.interactables.erase(key)
			interactables.erase(key)
			old_it.queue_free()
	_saga_root = Node3D.new()
	_saga_root.name = "StorySites"
	add_child(_saga_root)
	for id in ids:
		var s: Dictionary = Saga.SITES[id]
		var pos: Vector3 = s["pos"]
		var wanted := Saga.site_wanted(id)
		var dark := _surf("metal", "saga_desk", Color(0.26, 0.29, 0.33), 0.5, 0.5)
		var glow := Color(1.0, 0.75, 0.4) if s.get("tape", false) else Color(0.4, 0.95, 1.0)
		if s.get("tape", false):
			kit.box(_saga_root, Vector3(0.8, 0.8, 0.5), pos + Vector3(0, 0.4, 0), _surf("wood", "saga_stand", Color(0.36, 0.26, 0.17)), true)
			kit.box(_saga_root, Vector3(0.5, 0.2, 0.32), pos + Vector3(0, 0.9, 0), _m("saga_tape", Color(0.12, 0.12, 0.14), 0.4))
			for sx in [-0.12, 0.12]:
				kit.cyl(_saga_root, 0.08, 0.03, pos + Vector3(sx, 1.02, 0), _m("saga_reel", Color(0.75, 0.72, 0.65), 0.4))
			if wanted:
				kit.box(_saga_root, Vector3(0.06, 0.06, 0.04), pos + Vector3(0.18, 0.92, 0.17), kit.emissive(Color(1.0, 0.25, 0.2), 3.0, true))
		elif id == "door":
			kit.box(_saga_root, Vector3(2.2, 2.9, 0.4), pos + Vector3(0, 1.45, 0), dark, true)
			kit.box(_saga_root, Vector3(1.6, 2.4, 0.06), pos + Vector3(0, 1.25, 0.22), _surf("metal", "saga_lift", Color(0.55, 0.58, 0.6), 0.35, 0.7))
			glow = Color(1.0, 0.3, 0.25) if wanted else Color(0.3, 1.0, 0.5)
			kit.box(_saga_root, Vector3(0.12, 0.18, 0.05), pos + Vector3(0.95, 1.4, 0.24), kit.emissive(glow, 3.0, true))
		elif id == "evidence":
			kit.box(_saga_root, Vector3(3.6, 2.2, 0.12), pos + Vector3(0, 1.6, 0), _surf("wood", "saga_board", Color(0.42, 0.3, 0.2)), true)
			for k in 6:
				kit.box(_saga_root, Vector3(0.4, 0.3, 0.02), pos + Vector3(-1.3 + (k % 3) * 1.25, 1.2 + (k / 3) * 0.85, 0.08), _m("paper", Color(0.85, 0.82, 0.7), 0.9))
		else:
			kit.box(_saga_root, Vector3(1.8, 0.9, 0.7), pos + Vector3(0, 0.45, 0), dark, true)
			kit.box(_saga_root, Vector3(1.7, 0.9, 0.2), pos + Vector3(0, 1.35, -0.22), dark)
			for sx in [-0.5, 0.1]:
				kit.box(_saga_root, Vector3(0.5, 0.45, 0.04), pos + Vector3(sx, 1.4, -0.1), kit.emissive(glow, 1.8 if wanted else 0.7, true))
		kit.omni(_saga_root, pos + Vector3(0, 1.9, 0.9), glow, 1.3 if wanted else 0.6, 4.5)
		var nm := String(s["name"])
		var tape: bool = s.get("tape", false)
		var it := add_interactable("saga_" + id, "", pos + Vector3(0, 0, 1.0), 2.0)
		var sid: String = id
		it.prompt_provider = func() -> String:
			return (("Play again: " if Saga.has_tape(sid) else "Play the tape: ") if tape else "Use: ") + nm.to_lower()
		it.set_marker(wanted and not tape)

# ------------------------------------------------------------ helpers

func _m(key: String, color: Color, rough := 0.8, metal := 0.0, emission := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	return kit.mat("d_%s_%s" % [data.id, key], color, rough, metal, emission, e)

func _surf(kind: String, key: String, color: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := _m(key, color, rough, metal)
	m.set_meta("district_kind", kind)
	return m

func _dress() -> void:
	var seen := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).material_override as StandardMaterial3D
		if m == null or seen.has(m) or not m.has_meta("district_kind") or m.has_meta("base_color"):
			continue
		seen[m] = true
		SurfaceKit.dress(m, String(m.get_meta("district_kind")), Settings.graphics_quality >= 1)

func add_interactable(id: String, prompt: String, pos: Vector3, radius := 1.9) -> Interactable:
	var it := Interactable.new()
	it.id = id
	it.prompt = prompt
	it.radius = radius
	it.position = pos
	add_child(it)
	interactables[id] = it
	kit.interactables[id] = it
	return it

## A simple building block with lit or dark windows on the face toward the street.
func _building(root: Node3D, pos: Vector3, size: Vector3, facade: Material, face_dir: Vector3, lit := 0.15) -> void:
	kit.box(root, size, pos + Vector3(0, size.y / 2.0, 0), facade, true)
	var dark := _m("window_dark", Color(0.04, 0.05, 0.07), 0.15, 0.3)
	var warm := _m("window_lit", Color(0.2, 0.15, 0.08), 0.4, 0.0, data.accent.lerp(Color(1.0, 0.75, 0.4), 0.6), 1.6)
	var along := Vector3(face_dir.z, 0, face_dir.x).abs()
	var width := size.x if along.x > 0.5 else size.z
	var depth := size.z if along.x > 0.5 else size.x
	var cols := int(width / 2.4)
	var rows := int((size.y - 1.0) / 2.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(data.id + str(pos))
	for r in rows:
		for c in cols:
			var off := -width / 2.0 + 1.2 + c * 2.4
			var wp := pos + along * off + face_dir * (depth / 2.0 + 0.03) + Vector3(0, 1.8 + r * 2.6, 0)
			var wsize := Vector3(1.1, 1.3, 0.05) if along.x > 0.5 else Vector3(0.05, 1.3, 1.1)
			kit.box(root, wsize, wp, warm if rng.randf() < lit else dark)

func _crate(root: Node3D, pos: Vector3, size := Vector3(1.1, 0.9, 0.9), key := "crate", color := Color(0.42, 0.3, 0.18)) -> void:
	kit.box(root, size, pos + Vector3(0, size.y / 2.0, 0), _surf("wood", key, color), true)

func _lamp(root: Node3D, pos: Vector3, color := Color(1.0, 0.75, 0.45), energy := 2.2, flicker := false) -> void:
	var pole := _surf("metal", "pole", Color(0.22, 0.23, 0.25), 0.5, 0.6)
	kit.cyl(root, 0.08, 4.2, pos + Vector3(0, 2.1, 0), pole, true)
	kit.box(root, Vector3(0.5, 0.12, 0.3), pos + Vector3(0, 4.25, 0), kit.emissive(color, 3.0))
	kit.omni(root, pos + Vector3(0, 3.9, 0), color, energy, 11.0, World.FlickerLight if flicker else null)

# ------------------------------------------------------------ shared layout

func _build_ground(root: Node3D) -> void:
	var kind := "asphalt"
	match data.theme:
		"earth_station", "level_b", "platform": kind = "concrete"
		"residential", "university", "settlement", "tower": kind = "pavers" if data.theme != "settlement" else "concrete"
		"market", "hospital", "lab": kind = "pavers" if data.theme == "market" else "concrete"
		"bunker", "substation", "industrial", "harbor": kind = "concrete"
	var g := _surf(kind, "ground", data.ground, 0.8)
	var slab := kit.box(root, Vector3(HALF_W * 2 + 4, 0.2, SOUTH - NORTH + 6), Vector3(0, -0.12, (SOUTH + NORTH) / 2.0), g, true)
	slab.visible = false
	var x := -HALF_W - 2
	while x < HALF_W + 2:
		var z := NORTH - 3
		while z < SOUTH + 3:
			kit.box(root, Vector3(8, 0.2, 8), Vector3(x + 4, -0.12, z + 4), g)
			z += 8.0
		x += 8.0
	# Invisible bounds; the exit is the only way out.
	var invis := kit.mat("invis", Color(0, 0, 0, 0))
	for sx in [-HALF_W - 1.5, HALF_W + 1.5]:
		kit.box(root, Vector3(0.5, 6, SOUTH - NORTH + 6), Vector3(sx, 3, (SOUTH + NORTH) / 2.0), invis, true).visible = false
	kit.box(root, Vector3(HALF_W * 2 + 4, 6, 0.5), Vector3(0, 3, NORTH - 2.5), invis, true).visible = false
	kit.box(root, Vector3(HALF_W * 2 + 4, 6, 0.5), Vector3(0, 3, SOUTH + 1.0), invis, true).visible = false

## Facades along the west, east and north edges, in the district's colours.
func _build_edges(root: Node3D) -> void:
	if data.theme in ["bunker", "tower", "earth_station", "level_b", "platform"]:
		return
	var fac: Array = data.facade if not data.facade.is_empty() else [Color(0.45, 0.42, 0.4)]
	var i := 0
	var z := SOUTH - 2.0
	while z > NORTH:
		var c: Color = fac[i % fac.size()]
		var depth := 6.0
		var h := 7.0 + float((i * 37) % 9)
		var w := 7.5
		_building(root, Vector3(-HALF_W - depth / 2.0 + 1.0, 0, z - w / 2.0), Vector3(depth, h, w - 0.3), _surf("plaster", "facade_w%d" % (i % fac.size()), c), Vector3(1, 0, 0))
		var c2: Color = fac[(i + 1) % fac.size()]
		_building(root, Vector3(HALF_W + depth / 2.0 - 1.0, 0, z - w / 2.0), Vector3(depth, h + 2.0, w - 0.3), _surf("plaster", "facade_e%d" % ((i + 1) % fac.size()), c2), Vector3(-1, 0, 0))
		z -= w
		i += 1
	var x := -HALF_W
	i = 0
	while x < HALF_W:
		var c3: Color = fac[(i + 2) % fac.size()]
		_building(root, Vector3(x + 4.0, 0, NORTH - 4.0), Vector3(7.7, 9.0 + float((i * 53) % 7), 6.0), _surf("plaster", "facade_n%d" % ((i + 2) % fac.size()), c3), Vector3(0, 0, 1))
		x += 8.0
		i += 1

func _build_exit(root: Node3D) -> void:
	var post := _surf("metal", "pole", Color(0.22, 0.23, 0.25), 0.5, 0.6)
	for sx in [-1.4, 1.4]:
		kit.cyl(root, 0.07, 2.4, EXIT_POS + Vector3(sx, 1.2, 0), post, true)
	kit.box(root, Vector3(3.2, 0.9, 0.08), EXIT_POS + Vector3(0, 2.3, 0), _m("signboard", Color(0.1, 0.12, 0.15), 0.6))
	kit.label3d(root, data.display_name.to_upper(), EXIT_POS + Vector3(0, 2.45, -0.06), data.accent, 26, 0.0)
	kit.label3d(root, "CITY MAP · ROUTE HOME", EXIT_POS + Vector3(0, 2.08, -0.06), Color(0.8, 0.9, 1.0), 18, 0.0)
	kit.omni(root, EXIT_POS + Vector3(0, 3.0, -1.0), Color(0.6, 0.8, 1.0), 1.4, 7.0)
	add_interactable("district_exit", "Open the travel map", EXIT_POS + Vector3(0, 0, -0.6), 2.4)

func _build_containers(root: Node3D) -> void:
	for c in data.containers:
		var id := data.container_id(c["key"])
		var pos: Vector3 = c["pos"]
		var rare: bool = c.get("rare", false)
		var col := Color(0.32, 0.34, 0.37) if not rare else Color(0.3, 0.28, 0.2)
		kit.box(root, Vector3(1.4, 1.3, 0.8), pos + Vector3(0, 0.65, 0), _surf("metal", "cabinet" + ("_rare" if rare else ""), col, 0.5, 0.5), true)
		kit.box(root, Vector3(1.2, 0.08, 0.02), pos + Vector3(0, 1.0, 0.41), kit.emissive(data.accent if rare else Color(0.5, 0.6, 0.7), 1.6 if rare else 0.6))
		if rare:
			kit.omni(root, pos + Vector3(0, 1.6, 0.8), data.accent, 0.8, 3.5)
		var it := add_interactable(id, String(c["name"]), pos + Vector3(0, 0, 0.9), 1.9)
		var cid := id
		var nm := String(c["name"]).to_lower()
		it.prompt_provider = func() -> String:
			return LootTables.search_label(cid, nm)

func _build_notes(root: Node3D) -> void:
	for n in data.notes:
		var nid := Travel.note_id(data.id, n["key"])
		var pos: Vector3 = n["pos"]
		kit.cyl(root, 0.05, 1.2, pos + Vector3(0, 0.6, 0), _surf("metal", "pole", Color(0.22, 0.23, 0.25), 0.5, 0.6))
		kit.box(root, Vector3(0.9, 0.6, 0.04), pos + Vector3(0, 1.35, 0), _m("paper", Color(0.85, 0.82, 0.7), 0.9))
		kit.omni(root, pos + Vector3(0, 2.2, 0.6), Color(1.0, 0.9, 0.7), 0.6, 3.0)
		var it := add_interactable(nid, "Read: " + String(n["title"]), pos + Vector3(0, 0, 0.6), 1.8)
		var title := String(n["title"])
		it.prompt_provider = func() -> String:
			return ("Read again: " if GameState.has_flag("read_" + nid) else "Read: ") + title

func _build_cache(root: Node3D) -> void:
	if data.cache.is_empty():
		return
	var pos: Vector3 = data.cache["pos"]
	kit.box(root, Vector3(0.7, 0.4, 0.5), pos + Vector3(0, 0.2, 0), _surf("wood", "cache", Color(0.3, 0.22, 0.14)), true)
	var cid := Travel.cache_id(data.id)
	var nm := String(data.cache["name"])
	var it := add_interactable(cid, nm, pos + Vector3(0, 0, 0.6), 1.5)
	it.prompt_provider = func() -> String:
		return LootTables.search_label(cid, nm.to_lower())
	_refresh_cache_marker()

## With Noor on the crew, the hidden stash is marked until you've searched it.
func _refresh_cache_marker() -> void:
	var cid := Travel.cache_id(data.id) if data else ""
	if interactables.has(cid):
		var it: Interactable = interactables[cid]
		it.set_marker((NpcManager.has_perk("scout") or Skills.has("cache_sense")) and not GameState.has_flag("searched_" + cid))

func refresh_markers(targets: Array) -> void:
	for id in interactables.keys():
		interactables[id].set_marker(targets.has(id))
	_refresh_cache_marker()

func refresh_npcs() -> void:
	if not is_inside_tree():
		return
	var want: Array = NpcManager.present_in(data.id)
	for id in npcs.keys():
		if not want.has(id):
			kit.interactables.erase("npc_" + id)
			interactables.erase("npc_" + id)
			npcs[id].queue_free()
			npcs.erase(id)
	for id in want:
		if npcs.has(id):
			continue
		var c: CharacterData = Data.character(id)
		var n := Npc.new()
		n.setup(id, c.facing)
		n.position = c.spot
		add_child(n)
		npcs[id] = n
		interactables["npc_" + id] = n.interactable
		kit.interactables["npc_" + id] = n.interactable

func _process(delta: float) -> void:
	_npc_t -= delta
	if _npc_t <= 0.0:
		_npc_t = 2.0
		refresh_npcs()
	if data.hazard == "wind":
		GameState.energy = maxf(GameState.energy - 0.05 * delta, 0.0)
	if hazard_spots.is_empty():
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var local := p.global_position - global_position
	var near := false
	for h in hazard_spots:
		if Vector2(local.x - h[0].x, local.z - h[0].z).length() < h[1]:
			near = true
	if near:
		GameState.health = maxf(GameState.health - 6.0 * delta, 0.0)
		if GameState.health < 0.5:
			GameState.health = 0.0
		EventBus.stats_changed.emit()
		if not _hazard_warned:
			_hazard_warned = true
			EventBus.toast.emit("Live equipment! The air crackles and your hair stands up. Back off.", "warning")
			AudioManager.play_sfx("spark")
	else:
		_hazard_warned = false
	if _spark:
		_spark_t -= delta
		if _spark_t <= 0.0:
			_spark_t = randf_range(1.5, 4.5)
			_spark.restart()
			_spark.emitting = true

# ------------------------------------------------------------ themes

func _residential(root: Node3D) -> void:
	# Washing line, hedges and a bench.
	var hedge := _m("hedge", Color(0.12, 0.22, 0.1), 0.95)
	for z in [-2.0, -9.0, -15.0]:
		kit.box(root, Vector3(1.0, 1.0, 4.0), Vector3(-15.5, 0.5, z), hedge, true)
		kit.box(root, Vector3(1.0, 1.0, 4.0), Vector3(15.5, 0.5, z), hedge, true)
	var post := _surf("wood", "post", Color(0.3, 0.22, 0.15))
	kit.cyl(root, 0.06, 2.4, Vector3(-6, 1.2, -14), post)
	kit.cyl(root, 0.06, 2.4, Vector3(2, 1.2, -14), post)
	for i in 6:
		var cloth := kit.box(root, Vector3(0.9, 0.8, 0.02), Vector3(-5.2 + i * 1.3, 1.85, -14), _m("cloth%d" % (i % 3), [Color(0.7, 0.2, 0.2), Color(0.85, 0.85, 0.8), Color(0.2, 0.35, 0.6)][i % 3], 0.9))
		cloth.add_to_group("no_merge")
	# Abandoned hatchback.
	var car := _surf("metal", "car", Color(0.45, 0.12, 0.1), 0.35, 0.5)
	kit.box(root, Vector3(1.8, 0.8, 3.8), Vector3(4.5, 0.6, -5.5), car, true)
	kit.box(root, Vector3(1.6, 0.6, 2.0), Vector3(4.5, 1.3, -5.8), _m("glass", Color(0.08, 0.1, 0.14), 0.1, 0.5))
	for p in [Vector3(-8, 0, -1), Vector3(8, 0, -17), Vector3(-6, 0, -24)]:
		_lamp(root, p, Color(1.0, 0.72, 0.4), 2.0, p.x > 0)

func _market(root: Node3D) -> void:
	var tin := _surf("metal", "tin", Color(0.5, 0.5, 0.52), 0.5, 0.6)
	var frame := _surf("metal", "frame", Color(0.2, 0.2, 0.22), 0.5, 0.6)
	var counter := _surf("wood", "counter", Color(0.35, 0.25, 0.15))
	for row in [-1.0, 1.0]:
		for i in 4:
			var z := 4.0 - i * 7.0
			var p := Vector3(row * 4.6, 0, z)
			for c in [Vector3(-1.4, 0, -1.2), Vector3(1.4, 0, -1.2), Vector3(-1.4, 0, 1.2), Vector3(1.4, 0, 1.2)]:
				kit.box(root, Vector3(0.1, 2.6, 0.1), p + c + Vector3(0, 1.3, 0), frame)
			kit.box(root, Vector3(3.2, 0.06, 2.8), p + Vector3(0, 2.65, 0), tin)
			kit.box(root, Vector3(0.7, 0.9, 2.4), p + Vector3(-0.6 * row, 0.45, 0), counter, true)
			if i % 2 == 0:
				kit.box(root, Vector3(1.6, 0.35, 0.05), p + Vector3(0, 2.3, 1.42), kit.emissive([Color(0.2, 0.9, 1.0), Color(1.0, 0.25, 0.6), Color(0.4, 1.0, 0.4)][i % 3], 2.4))
	kit.label3d(root, "LAMINGTON ELECTRONICS", Vector3(0, 6.2, NORTH + 0.2), Color(0.3, 0.95, 1.0), 56, 0.0)
	kit.omni(root, Vector3(0, 5.0, NORTH + 2.0), Color(0.3, 0.9, 1.0), 2.0, 12.0, World.FlickerLight)
	kit.omni(root, Vector3(-9, 3.0, -2.0), Color(1.0, 0.3, 0.6), 1.4, 8.0)
	kit.omni(root, Vector3(9, 3.0, -16.0), Color(0.4, 1.0, 0.5), 1.4, 8.0)
	_lamp(root, Vector3(0, 0, 6), Color(1.0, 0.75, 0.45), 1.8)

func _industrial(root: Node3D) -> void:
	var ship := [Color(0.6, 0.2, 0.15), Color(0.15, 0.35, 0.55), Color(0.2, 0.45, 0.25)]
	for i in 3:
		var p := Vector3(-4.5 + i * 0.4, 0, -10.0 - i * 2.8)
		kit.box(root, Vector3(6.0, 2.6, 2.4), p + Vector3(0, 1.3, 0), _surf("shutter", "container%d" % i, ship[i], 0.6, 0.4), true)
	kit.box(root, Vector3(6.0, 2.6, 2.4), Vector3(-4.0, 3.9, -12.8), _surf("shutter", "container1", ship[1], 0.6, 0.4), true)
	# Gantry crane.
	var yellow := _surf("metal", "crane", Color(0.85, 0.65, 0.1), 0.5, 0.5)
	for x in [-9.0, 9.0]:
		kit.box(root, Vector3(0.5, 9.0, 0.5), Vector3(x, 4.5, -22.0), yellow, true)
	kit.box(root, Vector3(19.0, 0.8, 0.8), Vector3(0, 9.2, -22.0), yellow)
	kit.box(root, Vector3(1.2, 1.0, 1.2), Vector3(2.0, 8.4, -22.0), yellow)
	kit.cyl(root, 0.03, 5.5, Vector3(2.0, 5.2, -22.0), _m("cable", Color(0.05, 0.05, 0.05), 0.6))
	# Barrels and pallets.
	var barrel := _surf("metal", "barrel", Color(0.25, 0.3, 0.2), 0.5, 0.4)
	for p in [Vector3(6, 0, 2), Vector3(6.8, 0, 2.4), Vector3(6.3, 0, 3.2), Vector3(-7, 0, -1)]:
		kit.cyl(root, 0.35, 1.0, p + Vector3(0, 0.5, 0), barrel, true)
	for p in [Vector3(-3, 0, 4), Vector3(3, 0, -3)]:
		_crate(root, p, Vector3(1.4, 0.8, 1.2))
	for p in [Vector3(-8, 0, 6), Vector3(8, 0, -8), Vector3(-2, 0, -18)]:
		_lamp(root, p, Color(1.0, 0.6, 0.3), 2.2, p.z < -10)

func _hospital(root: Node3D) -> void:
	var white := _surf("plaster", "facade_hosp", Color(0.75, 0.75, 0.73))
	kit.box(root, Vector3(26.0, 12.0, 5.0), Vector3(0, 6.0, NORTH + 1.0), white, true)
	kit.box(root, Vector3(3.2, 0.9, 0.2), Vector3(0, 9.5, NORTH + 3.6), kit.emissive(Color(1.0, 0.15, 0.15), 3.0))
	kit.box(root, Vector3(0.9, 3.2, 0.2), Vector3(0, 9.5, NORTH + 3.62), kit.emissive(Color(1.0, 0.15, 0.15), 3.0))
	kit.label3d(root, "ST. AGNES · EMERGENCY", Vector3(0, 7.2, NORTH + 3.65), Color(1.0, 0.85, 0.85), 48, 0.0)
	kit.omni(root, Vector3(0, 8.0, NORTH + 6.0), Color(1.0, 0.3, 0.3), 2.2, 14.0)
	# Triage tents in the car park.
	var canvas := _m("canvas", Color(0.55, 0.62, 0.55), 0.95)
	for p in [Vector3(-7, 0, -3), Vector3(-7, 0, -13), Vector3(7, 0, -13)]:
		var pr := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(4.0, 2.6, 5.0)
		pr.mesh = pm
		pr.material_override = canvas
		pr.position = p + Vector3(0, 1.3, 0)
		root.add_child(pr)
		kit.box(root, Vector3(4.0, 2.6, 5.0), p + Vector3(0, 1.3, 0), kit.mat("invis", Color(0, 0, 0, 0)), true).visible = false
		kit.omni(root, p + Vector3(0, 1.5, 2.8), Color(1.0, 0.85, 0.6), 1.2, 5.0, World.FlickerLight)
	# Ambulance.
	kit.box(root, Vector3(2.2, 2.2, 5.0), Vector3(10.5, 1.3, -5.2), _surf("metal", "ambulance", Color(0.85, 0.85, 0.8), 0.4, 0.3), true)
	kit.box(root, Vector3(2.25, 0.3, 5.05), Vector3(10.5, 1.4, -5.2), _m("stripe", Color(0.8, 0.15, 0.1), 0.5))
	var beacon := kit.omni(root, Vector3(10.5, 2.7, -3.2), Color(0.3, 0.5, 1.0), 2.0, 6.0, World.BlinkLight)
	beacon.set("period", 1.0)
	for p in [Vector3(-12, 0, 4), Vector3(12, 0, -10)]:
		_lamp(root, p, Color(0.9, 0.95, 1.0), 1.8)

func _university(root: Node3D) -> void:
	var stone := _surf("plaster", "facade_uni", Color(0.62, 0.55, 0.45))
	kit.box(root, Vector3(20.0, 10.0, 6.0), Vector3(0, 5.0, NORTH + 1.0), stone, true)
	var col := _surf("concrete", "column", Color(0.75, 0.72, 0.65))
	for i in 6:
		kit.cyl(root, 0.4, 7.0, Vector3(-7.5 + i * 3.0, 3.5, NORTH + 4.6), col, true)
	kit.box(root, Vector3(19.0, 1.0, 1.6), Vector3(0, 7.4, NORTH + 4.4), col)
	kit.label3d(root, "KESTREL UNIVERSITY · PHYSICS", Vector3(0, 7.4, NORTH + 5.25), Color(0.9, 0.9, 0.8), 42, 0.0, false)
	# Radio telescope dish on the roof.
	var dish_m := _surf("metal", "dish", Color(0.85, 0.87, 0.9), 0.4, 0.5)
	kit.cyl(root, 0.4, 3.0, Vector3(6, 11.5, NORTH + 1.0), dish_m)
	var dish := kit.cyl(root, 3.2, 0.6, Vector3(6, 13.4, NORTH + 1.6), dish_m, false, 3.6)
	dish.rotation_degrees.x = 55
	dish.add_to_group("no_merge")
	kit.cyl(root, 0.06, 2.4, Vector3(6, 14.2, NORTH + 2.8), dish_m)
	var b := kit.omni(root, Vector3(6, 15.4, NORTH + 3.4), Color(1.0, 0.2, 0.2), 1.5, 8.0, World.BlinkLight)
	b.set("period", 2.0)
	# Benches and trees in the quad.
	var bark := _surf("wood", "bark", Color(0.25, 0.18, 0.12))
	var leaves := _m("leaves", Color(0.12, 0.25, 0.12), 0.95)
	for p in [Vector3(-8, 0, -4), Vector3(8, 0, -2), Vector3(-6, 0, -15), Vector3(10, 0, -15)]:
		kit.cyl(root, 0.25, 3.0, p + Vector3(0, 1.5, 0), bark, true)
		kit.cyl(root, 1.6, 2.6, p + Vector3(0, 4.0, 0), leaves, false, 0.4)
	for p in [Vector3(-3, 0, 3), Vector3(3, 0, -9)]:
		kit.box(root, Vector3(2.0, 0.5, 0.6), p + Vector3(0, 0.45, 0), bark, true)
	for p in [Vector3(-4, 0, 6), Vector3(4, 0, -18)]:
		_lamp(root, p, Color(1.0, 0.85, 0.6), 2.0)

func _lab(root: Node3D) -> void:
	var white := _surf("plaster", "facade_lab", Color(0.82, 0.84, 0.86))
	kit.box(root, Vector3(22.0, 7.0, 6.0), Vector3(0, 3.5, NORTH + 1.0), white, true)
	kit.box(root, Vector3(8.0, 0.4, 0.2), Vector3(0, 5.6, NORTH + 4.05), kit.emissive(Color(0.4, 1.0, 0.7), 2.2))
	kit.label3d(root, "MERIDIAN RESEARCH · AUTHORISED STAFF ONLY", Vector3(0, 4.6, NORTH + 4.1), Color(0.8, 1.0, 0.9), 34, 0.0)
	# Antenna farm with beacons.
	var mast := _surf("metal", "mast", Color(0.7, 0.72, 0.75), 0.4, 0.6)
	for p in [Vector3(-15, 0, -14), Vector3(-7, 0, -23), Vector3(13, 0, -15)]:
		kit.cyl(root, 0.12, 12.0, p + Vector3(0, 6.0, 0), mast, true)
		for k in 3:
			kit.box(root, Vector3(2.2 - k * 0.5, 0.05, 0.05), p + Vector3(0, 8.0 + k * 1.2, 0), mast)
		var b := kit.omni(root, p + Vector3(0, 12.2, 0), Color(1.0, 0.2, 0.2), 1.6, 6.0, World.BlinkLight)
		b.set("period", 1.3 + p.x * 0.01)
	# Security fence.
	var fence := _surf("metal", "fence", Color(0.5, 0.52, 0.55), 0.5, 0.6)
	for x in range(-18, 19, 3):
		if abs(x) < 3:
			continue
		kit.box(root, Vector3(3.0, 2.4, 0.05), Vector3(x, 1.2, 1.0), fence, true)
	for p in [Vector3(-6, 0, 4), Vector3(6, 0, -10)]:
		_lamp(root, p, Color(0.8, 0.95, 1.0), 2.0)
	# Guard booth and a lowered barrier just inside the gate.
	kit.box(root, Vector3(2.4, 2.6, 2.4), Vector3(5.5, 1.3, 4.0), white, true)
	kit.box(root, Vector3(2.5, 0.9, 0.05), Vector3(5.5, 1.8, 2.78), _m("booth_glass", Color(0.35, 0.6, 0.7), 0.1, 0.3))
	kit.box(root, Vector3(2.8, 0.15, 2.8), Vector3(5.5, 2.68, 4.0), mast)
	kit.box(root, Vector3(4.2, 0.14, 0.14), Vector3(2.0, 1.0, 1.6), _m("barrier", Color(0.85, 0.15, 0.12), 0.5))
	kit.box(root, Vector3(0.3, 1.1, 0.3), Vector3(4.2, 0.55, 1.6), mast, true)

func _substation(root: Node3D) -> void:
	var grey := _surf("metal", "trafo", Color(0.38, 0.42, 0.38), 0.5, 0.5)
	var ceramic := _m("insulator", Color(0.55, 0.35, 0.25), 0.3, 0.1)
	for p in [Vector3(-5, 0, -14), Vector3(5, 0, -14), Vector3(0, 0, -21)]:
		kit.box(root, Vector3(3.0, 3.0, 2.2), p + Vector3(0, 1.5, 0), grey, true)
		for k in 5:
			kit.box(root, Vector3(0.08, 2.2, 2.4), p + Vector3(-1.6 + k * 0.8, 1.3, 0), grey)
		for sx in [-0.8, 0.0, 0.8]:
			kit.cyl(root, 0.18, 1.6, p + Vector3(sx, 3.8, 0), ceramic, false, 0.12)
		hazard_spots.append([p, 2.9])
	# Scorched T2 with a ring of warning signs.
	kit.box(root, Vector3(3.1, 0.05, 2.3), Vector3(0, 3.03, -21), _m("scorch", Color(0.03, 0.03, 0.03), 0.95))
	var warn := kit.emissive(Color(1.0, 0.8, 0.1), 1.2)
	for p in [Vector3(-3, 0, -10.5), Vector3(3, 0, -10.5), Vector3(0, 0, -17.5)]:
		kit.box(root, Vector3(0.7, 0.7, 0.04), p + Vector3(0, 1.4, 0), warn)
		kit.cyl(root, 0.04, 1.1, p + Vector3(0, 0.55, 0), _surf("metal", "pole", Color(0.22, 0.23, 0.25), 0.5, 0.6))
	# Perimeter fence and a danger sign at the entrance.
	var mesh_f := _surf("metal", "sub_fence", Color(0.5, 0.52, 0.55), 0.5, 0.6)
	for x in range(-18, 19, 3):
		if abs(x) < 3:
			continue
		kit.box(root, Vector3(3.0, 2.2, 0.05), Vector3(x, 1.1, 2.0), mesh_f, true)
	kit.box(root, Vector3(1.6, 1.0, 0.05), Vector3(-4.0, 1.4, 2.06), warn)
	kit.label3d(root, "DANGER · 33 kV", Vector3(-4.0, 1.4, 2.1), Color(0.1, 0.08, 0.0), 30, 0.0, false)
	for p in [Vector3(-6, 0, 5), Vector3(7, 0, -6)]:
		_lamp(root, p, Color(1.0, 0.85, 0.55), 2.0, true)
	# Gantry and lines.
	var steel := _surf("metal", "gantry", Color(0.45, 0.47, 0.5), 0.5, 0.6)
	for x in [-10.0, 10.0]:
		kit.box(root, Vector3(0.4, 10.0, 0.4), Vector3(x, 5.0, -24), steel, true)
	kit.box(root, Vector3(20.5, 0.4, 0.4), Vector3(0, 10.0, -24), steel)
	_spark = CPUParticles3D.new()
	_spark.position = Vector3(0, 3.6, -21)
	_spark.one_shot = true
	_spark.emitting = false
	_spark.amount = 40
	_spark.lifetime = 0.6
	_spark.explosiveness = 0.9
	_spark.direction = Vector3(0, 1, 0)
	_spark.spread = 70
	_spark.initial_velocity_min = 3.0
	_spark.initial_velocity_max = 6.0
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color(0.6, 0.85, 1.0)
	q.material = sm
	_spark.mesh = q
	add_child(_spark)
	kit.omni(root, Vector3(0, 4.5, -19), Color(0.5, 0.75, 1.0), 1.6, 9.0, World.FlickerLight)
	for p in [Vector3(-12, 0, 4), Vector3(12, 0, -4)]:
		_lamp(root, p, Color(1.0, 0.85, 0.55), 1.8)

func _tower(root: Node3D) -> void:
	# A grassy ridge top: low rocks for edges, one huge lattice mast.
	var rock := _surf("concrete", "rock", Color(0.3, 0.32, 0.28))
	for i in 14:
		var a := float(i) / 14.0 * TAU
		if sin(a) > 0.6:
			continue # leave the path up from the road open
		var p := Vector3(cos(a) * 19.0, 0, -6.0 + sin(a) * 19.0)
		kit.box(root, Vector3(3.0, 1.2 + (i % 3) * 0.5, 2.2), p + Vector3(0, 0.6, 0), rock, true, a)
	var steel := _surf("metal", "lattice", Color(0.62, 0.62, 0.6), 0.5, 0.6)
	var red := _m("mast_red", Color(0.7, 0.15, 0.1), 0.5, 0.3)
	var base := Vector3(0, 0, -16)
	for k in 12:
		var y := k * 5.0
		var half := 2.2 - k * 0.15
		for c in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
			kit.box(root, Vector3(0.2, 5.0, 0.2), base + c * half + Vector3(0, y + 2.5, 0), red if k % 2 == 1 else steel, k == 0)
		kit.box(root, Vector3(half * 2.0, 0.12, 0.12), base + Vector3(0, y + 5.0, half), steel)
		kit.box(root, Vector3(half * 2.0, 0.12, 0.12), base + Vector3(0, y + 5.0, -half), steel)
		kit.box(root, Vector3(0.12, 0.12, half * 2.0), base + Vector3(half, y + 5.0, 0), steel)
		kit.box(root, Vector3(0.12, 0.12, half * 2.0), base + Vector3(-half, y + 5.0, 0), steel)
	for h in [20.0, 40.0, 61.0]:
		var b := kit.omni(root, base + Vector3(0, h, 0), Color(1.0, 0.15, 0.1), 3.0, 14.0, World.BlinkLight)
		b.set("period", 1.8)
	# Equipment shed and generator.
	var shed := _surf("metal", "shed", Color(0.4, 0.42, 0.4), 0.5, 0.5)
	kit.box(root, Vector3(4.0, 2.8, 3.0), Vector3(-10.5, 1.4, -6.0), shed, true)
	kit.box(root, Vector3(2.6, 1.6, 1.6), Vector3(-10, 0.8, -18), shed, true)
	_lamp(root, Vector3(-6, 0, 2), Color(1.0, 0.8, 0.5), 2.0, true)
	_lamp(root, Vector3(6, 0, -8), Color(1.0, 0.8, 0.5), 2.0)

func _bunker(root: Node3D) -> void:
	var concrete := _surf("concrete", "bunker_wall", Color(0.32, 0.32, 0.31))
	# Walls and a low ceiling: it's underground, so no sky, no rain.
	kit.box(root, Vector3(1.0, 4.5, SOUTH - NORTH + 4), Vector3(-HALF_W + 4.0, 2.25, (SOUTH + NORTH) / 2.0), concrete, true)
	kit.box(root, Vector3(1.0, 4.5, SOUTH - NORTH + 4), Vector3(HALF_W - 4.0, 2.25, (SOUTH + NORTH) / 2.0), concrete, true)
	kit.box(root, Vector3(HALF_W * 2 - 6, 4.5, 1.0), Vector3(0, 2.25, NORTH - 0.5), concrete, true)
	var ceiling := kit.box(root, Vector3(HALF_W * 2 - 6, 0.6, SOUTH - NORTH + 4), Vector3(0, 4.8, (SOUTH + NORTH) / 2.0), concrete)
	# The camera looks down from above the roof, so the ceiling only casts
	# shade; drawing it would hide the whole bunker.
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	ceiling.add_to_group("no_merge")
	# Partition walls between rooms.
	for z in [-3.0, -14.0]:
		kit.box(root, Vector3(6.0, 4.5, 0.6), Vector3(-12.0, 2.25, z), concrete, true)
		kit.box(root, Vector3(6.0, 4.5, 0.6), Vector3(12.0, 2.25, z), concrete, true)
	# Blast door frame at the entrance.
	var steel := _surf("metal", "blast", Color(0.4, 0.42, 0.38), 0.4, 0.7)
	kit.box(root, Vector3(1.0, 4.0, 0.8), Vector3(-2.6, 2.0, 14.0), steel, true)
	kit.box(root, Vector3(1.0, 4.0, 0.8), Vector3(2.6, 2.0, 14.0), steel, true)
	kit.cyl(root, 1.8, 0.5, Vector3(4.5, 1.9, 14.3), steel).rotation_degrees.x = 90
	# Caged lamps along the corridor and a stencil.
	for z in [6.0, -2.0, -10.0, -18.0]:
		kit.box(root, Vector3(0.5, 0.15, 0.3), Vector3(0, 4.4, z), kit.emissive(Color(1.0, 0.85, 0.4), 2.6))
		kit.omni(root, Vector3(0, 4.0, z), Color(1.0, 0.8, 0.4), 2.2, 9.0, World.FlickerLight if z < -8 else null)
	kit.label3d(root, "LEVEL B · CIVIL DEFENCE", Vector3(0, 3.2, NORTH + 0.05), Color(1.0, 0.85, 0.3), 46, 0.0)
	kit.box(root, Vector3(0.3, 0.3, 0.3), Vector3(10, 2.6, -10), kit.emissive(Color(0.2, 1.0, 0.4), 2.0))

func _settlement(root: Node3D) -> void:
	# Rail lines with carriages people live in.
	var rail := _surf("metal", "rail", Color(0.35, 0.3, 0.27), 0.4, 0.7)
	var sleeper := _surf("wood", "sleeper", Color(0.25, 0.18, 0.12))
	for x in [-6.0, 6.0]:
		for sx in [-0.7, 0.7]:
			kit.box(root, Vector3(0.1, 0.12, SOUTH - NORTH), Vector3(x + sx, 0.06, (SOUTH + NORTH) / 2.0), rail)
		var z := SOUTH - 1.0
		while z > NORTH:
			kit.box(root, Vector3(2.0, 0.08, 0.3), Vector3(x, 0.02, z), sleeper)
			z -= 1.2
	var cols: Array = data.facade
	for i in 4:
		var x := -6.0 if i % 2 == 0 else 6.0
		var z := -2.0 - floorf(i / 2.0) * 13.0
		var c: Color = cols[i % cols.size()]
		kit.box(root, Vector3(2.8, 2.9, 11.0), Vector3(x, 1.85, z), _surf("metal", "carriage%d" % (i % cols.size()), c, 0.5, 0.4), true)
		for k in 4:
			kit.box(root, Vector3(2.85, 0.8, 1.2), Vector3(x, 2.3, z - 3.6 + k * 2.4), kit.emissive(Color(1.0, 0.7, 0.35), 1.2 if (i + k) % 3 != 0 else 0.0))
	# Camp fire, tarps and the signal box.
	kit.cyl(root, 0.9, 0.3, Vector3(0, 0.15, -8), _surf("concrete", "firering", Color(0.3, 0.3, 0.3)), true)
	kit.cyl(root, 0.4, 0.8, Vector3(0, 0.6, -8), kit.emissive(Color(1.0, 0.45, 0.15), 3.0), false, 0.05)
	kit.omni(root, Vector3(0, 1.4, -8), Color(1.0, 0.55, 0.25), 3.0, 10.0, World.FlickerLight)
	var tarp := _m("tarp", Color(0.2, 0.3, 0.45), 0.9)
	for p in [Vector3(-12, 0, 2), Vector3(12, 0, -14)]:
		kit.box(root, Vector3(4.0, 0.06, 3.0), p + Vector3(0, 2.4, 0), tarp)
		for c in [Vector3(-1.9, 0, -1.4), Vector3(1.9, 0, -1.4), Vector3(-1.9, 0, 1.4), Vector3(1.9, 0, 1.4)]:
			kit.cyl(root, 0.05, 2.4, p + c + Vector3(0, 1.2, 0), sleeper)
	var box_m := _surf("wood", "signalbox", Color(0.45, 0.2, 0.12))
	kit.box(root, Vector3(4.0, 5.0, 3.5), Vector3(-15.0, 2.5, -24.0), box_m, true)
	kit.box(root, Vector3(4.05, 1.2, 3.55), Vector3(-15.0, 3.8, -24.0), kit.emissive(Color(1.0, 0.8, 0.5), 0.8))
	kit.label3d(root, "RAILYARD CAMP · STRANGERS REPORT TO ELENA", Vector3(0, 3.0, 13.6), Color(1.0, 0.75, 0.45), 30, PI, false)
	_lamp(root, Vector3(9, 0, 6), Color(1.0, 0.75, 0.45), 2.0, true)

func _harbor(root: Node3D) -> void:
	# Quay edge and dark water along the north side.
	var water := _m("harbor_water", Color(0.04, 0.09, 0.12), 0.05, 0.3)
	kit.box(root, Vector3(HALF_W * 2 + 4, 0.05, 4.0), Vector3(0, -0.35, NORTH + 1.0), water)
	var edge := _surf("concrete", "quay_edge", Color(0.5, 0.48, 0.44))
	kit.box(root, Vector3(HALF_W * 2, 0.5, 0.6), Vector3(0, 0.1, NORTH + 3.3), edge, true)
	var bollard := _surf("metal", "bollard", Color(0.12, 0.12, 0.13), 0.5, 0.6)
	for x in [-16.0, -8.0, 8.0, 16.0]:
		kit.cyl(root, 0.25, 0.7, Vector3(x, 0.35, NORTH + 4.2), bollard, true)
	# Two gantry cranes.
	var yellow := _surf("metal", "crane", Color(0.85, 0.65, 0.12), 0.5, 0.5)
	for cx in [-13.0, 13.0]:
		for dx in [-2.5, 2.5]:
			kit.box(root, Vector3(0.6, 12.0, 0.6), Vector3(cx + dx, 6.0, -15.0), yellow, true)
		kit.box(root, Vector3(6.2, 0.8, 0.8), Vector3(cx, 12.2, -15.0), yellow)
		kit.box(root, Vector3(0.8, 0.8, 12.0), Vector3(cx, 12.6, -19.0), yellow)
		kit.box(root, Vector3(1.4, 1.2, 1.4), Vector3(cx, 11.6, -21.0), yellow)
		kit.cyl(root, 0.03, 6.0, Vector3(cx, 8.6, -21.0), _m("cable", Color(0.05, 0.05, 0.05), 0.6))
		var b := kit.omni(root, Vector3(cx, 13.4, -15.0), Color(1.0, 0.25, 0.2), 1.2, 6.0, World.BlinkLight)
	# Stacked containers.
	var ship := [Color(0.65, 0.2, 0.15), Color(0.15, 0.35, 0.55), Color(0.2, 0.45, 0.3), Color(0.7, 0.55, 0.2)]
	for i in 3:
		kit.box(root, Vector3(6.0, 2.6, 2.4), Vector3(6.0, 1.3, -2.0 - i * 2.6), _surf("shutter", "container%d" % i, ship[i], 0.6, 0.4), true)
	kit.box(root, Vector3(6.0, 2.6, 2.4), Vector3(6.0, 3.9, -4.6), _surf("shutter", "container3", ship[3], 0.6, 0.4), true)
	# A trawler up on blocks for repairs.
	var hull := _surf("metal", "hull", Color(0.75, 0.75, 0.72), 0.5, 0.3)
	kit.box(root, Vector3(2.8, 1.6, 8.0), Vector3(-5.0, 1.5, -8.0), hull, true)
	kit.box(root, Vector3(2.85, 0.35, 8.05), Vector3(-5.0, 0.85, -8.0), _m("hull_stripe", Color(0.6, 0.12, 0.1), 0.6))
	kit.box(root, Vector3(2.2, 1.8, 2.4), Vector3(-5.0, 3.2, -9.5), _surf("plaster", "wheelhouse", Color(0.85, 0.85, 0.82)), true)
	kit.box(root, Vector3(2.25, 0.5, 2.0), Vector3(-5.0, 3.6, -9.5), _m("glass", Color(0.08, 0.1, 0.14), 0.1, 0.5))
	kit.cyl(root, 0.06, 4.0, Vector3(-5.0, 6.0, -9.5), bollard)
	for z in [-11.0, -8.0, -5.0]:
		kit.box(root, Vector3(1.4, 0.7, 0.6), Vector3(-5.0, 0.35, z), _surf("wood", "blocks", Color(0.35, 0.25, 0.16)))
	# Nets, buoys and a lamp.
	for p in [Vector3(-9, 0, 2), Vector3(-8.2, 0, 2.6)]:
		kit.cyl(root, 0.35, 0.7, p + Vector3(0, 0.35, 0), _m("buoy", Color(1.0, 0.45, 0.1), 0.5), true)
	kit.box(root, Vector3(2.0, 0.4, 1.4), Vector3(-12.0, 0.2, 4.0), _m("nets", Color(0.2, 0.35, 0.3), 0.95), true)
	kit.label3d(root, "HARBOR DOCKS · SETTLEMENT PIER 400 M", Vector3(0, 3.0, 13.6), Color(0.6, 0.9, 1.0), 30, PI, false)
	kit.omni(root, Vector3(0, 4.0, NORTH + 4.0), Color(0.6, 0.85, 1.0), 1.6, 12.0)
	_lamp(root, Vector3(10, 0, 6), Color(0.8, 0.9, 1.0), 2.0, true)

func _earth_station(root: Node3D) -> void:
	# A bare hilltop: rocks for edges, open to the south.
	var rock := _surf("concrete", "rock", Color(0.34, 0.31, 0.27))
	for i in 16:
		var a := float(i) / 16.0 * TAU
		if sin(a) > 0.6:
			continue
		kit.box(root, Vector3(3.2, 1.0 + (i % 3) * 0.6, 2.4), Vector3(cos(a) * 20.0, 0.5, -6.0 + sin(a) * 20.0), rock, true, a)
	# The great dish on its mount, tilted at the sky.
	var white := _surf("metal", "dish", Color(0.86, 0.87, 0.88), 0.4, 0.4)
	var steel := _surf("metal", "mount", Color(0.45, 0.47, 0.5), 0.5, 0.6)
	var base := Vector3(0, 0, -18.5)
	kit.box(root, Vector3(4.4, 0.8, 3.4), base + Vector3(0, 0.5, 0), _surf("concrete", "plinth", Color(0.5, 0.49, 0.46)), true)
	kit.cyl(root, 0.9, 2.4, base + Vector3(0, 1.6, 0), steel, true, 0.7)
	var dish := Node3D.new()
	# Low and tipped towards the camera, which looks down at the hill.
	dish.position = base + Vector3(0, 3.1, 0.3)
	dish.scale = Vector3.ONE * 0.72
	dish.rotation_degrees.x = 38
	root.add_child(dish)
	for k in 4:
		kit.cyl(dish, 2.0 + k * 1.3, 0.35, Vector3(0, k * 0.42, 0), white, false, 2.9 + k * 1.3)
	for k in 3:
		var an := k * TAU / 3.0
		var strut := kit.cyl(dish, 0.06, 5.4, Vector3(cos(an) * 1.7, 3.4, sin(an) * 1.7), steel)
		strut.rotation = Vector3(-sin(an) * 0.62, 0, cos(an) * 0.62)
	kit.cyl(dish, 0.45, 0.8, Vector3(0, 5.6, 0), steel)
	var b := kit.omni(root, base + Vector3(0, 7.0, 2.6), Color(1.0, 0.25, 0.2), 2.4, 12.0, World.BlinkLight)
	b.set("period", 1.9)
	# Control hut, two small dishes and the generator shed.
	var hut := _surf("plaster", "hut", Color(0.68, 0.65, 0.58))
	kit.box(root, Vector3(6.0, 3.0, 4.0), Vector3(12.5, 1.5, -11.5), hut, true)
	kit.box(root, Vector3(6.4, 0.25, 4.4), Vector3(12.5, 3.1, -11.5), steel)
	for wx in [10.8, 12.5, 14.2]:
		kit.box(root, Vector3(1.1, 1.0, 0.05), Vector3(wx, 1.8, -9.47), kit.emissive(Color(1.0, 0.75, 0.45), 1.6))
	kit.omni(root, Vector3(12.5, 2.4, -8.4), Color(1.0, 0.75, 0.45), 1.6, 7.0)
	kit.box(root, Vector3(3.6, 2.4, 2.6), Vector3(-11.5, 1.2, -22.6), _surf("shutter", "genshed", Color(0.35, 0.42, 0.38), 0.6, 0.4), true)
	for p in [Vector3(-13.5, 0, -13.0), Vector3(-15.0, 0, -3.0)]:
		kit.cyl(root, 0.12, 1.8, p + Vector3(0, 0.9, 0), steel, true)
		var small := kit.cyl(root, 0.4, 0.4, p + Vector3(0, 2.2, 0.2), white, false, 1.3)
		small.rotation_degrees.x = 42
	kit.label3d(root, "CINDER HILL EARTH STATION", Vector3(0, 2.1, -18.4), Color(1.0, 0.75, 0.55), 34, 0.0)
	_lamp(root, Vector3(-7, 0, 3), Color(1.0, 0.78, 0.5), 2.0, true)
	_lamp(root, Vector3(7, 0, -3), Color(1.0, 0.78, 0.5), 2.0)
	_lamp(root, Vector3(-5, 0, -17), Color(0.8, 0.9, 1.0), 1.8)

func _level_b(root: Node3D) -> void:
	var live := GameState.has_flag("c5_power_on")
	var wall := _surf("plaster", "b_wall", Color(0.62, 0.65, 0.68))
	var length := SOUTH - NORTH + 4
	var mid := (SOUTH + NORTH) / 2.0
	kit.box(root, Vector3(1.0, 4.2, length), Vector3(-HALF_W + 3.5, 2.1, mid), wall, true)
	kit.box(root, Vector3(1.0, 4.2, length), Vector3(HALF_W - 3.5, 2.1, mid), wall, true)
	kit.box(root, Vector3(HALF_W * 2 - 6, 4.2, 1.0), Vector3(0, 2.1, NORTH - 0.5), wall, true)
	var ceiling := kit.box(root, Vector3(HALF_W * 2 - 6, 0.6, length), Vector3(0, 4.6, mid), wall)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	ceiling.add_to_group("no_merge")
	# Glass partitions between the rooms, low enough to see over.
	var frame := _surf("metal", "b_frame", Color(0.25, 0.28, 0.32), 0.4, 0.6)
	var glass := _m("b_glass", Color(0.35, 0.55, 0.65), 0.1, 0.4)
	for z in [2.0, -13.8]:
		for sx in [-1.0, 1.0]:
			kit.box(root, Vector3(7.0, 1.0, 0.25), Vector3(sx * 13.0, 0.5, z), frame, true)
			kit.box(root, Vector3(7.0, 0.9, 0.08), Vector3(sx * 13.0, 1.45, z), glass)
	# Server racks along the west, desks along the east.
	var rack := _surf("metal", "b_rack", Color(0.1, 0.11, 0.13), 0.4, 0.6)
	for i in 4:
		var rp := Vector3(-15.0, 0, -15.8 - i * 2.4)
		kit.box(root, Vector3(1.2, 2.4, 1.6), rp + Vector3(0, 1.2, 0), rack, true)
		for k in 4:
			var c := Color(0.3, 1.0, 0.6) if (i + k) % 3 else Color(0.4, 0.8, 1.0)
			kit.box(root, Vector3(0.04, 0.08, 1.1), rp + Vector3(0.62, 0.6 + k * 0.45, 0), kit.emissive(c, 2.6 if live else 0.0))
	var desk := _surf("wood", "b_desk", Color(0.6, 0.55, 0.46))
	for p in [Vector3(13.5, 0, -6.5), Vector3(13.5, 0, -11.0), Vector3(-13.5, 0, -3.0), Vector3(4.5, 0, -17.5)]:
		kit.box(root, Vector3(2.2, 0.78, 1.0), p + Vector3(0, 0.39, 0), desk, true)
		kit.box(root, Vector3(0.7, 0.5, 0.06), p + Vector3(0, 1.1, -0.2), kit.emissive(Color(0.45, 0.8, 1.0), 1.4 if live else 0.0))
	# The situation wall.
	kit.box(root, Vector3(9.0, 2.6, 0.15), Vector3(0, 2.4, NORTH + 0.2), kit.emissive(Color(0.12, 0.35, 0.5), 1.2 if live else 0.05))
	kit.label3d(root, "LANTERN · 66 OF 66 HOLDING" if live else "LEVEL B", Vector3(0, 2.5, NORTH + 0.35), Color(0.6, 0.95, 1.0) if live else Color(0.4, 0.45, 0.5), 44, 0.0)
	for z in [8.0, 0.0, -8.0, -16.0, -23.0]:
		var lc := Color(0.75, 0.9, 1.0) if live else Color(1.0, 0.35, 0.25)
		kit.box(root, Vector3(1.6, 0.1, 0.25), Vector3(0, 4.1, z), kit.emissive(lc, 2.4 if live else 1.2))
		kit.omni(root, Vector3(0, 3.7, z), lc, 4.2 if live else 1.8, 15.0 if live else 10.0)
		if live:
			for sx in [-10.0, 10.0]:
				kit.box(root, Vector3(1.6, 0.1, 0.25), Vector3(sx, 4.1, z), kit.emissive(lc, 2.4))
				kit.omni(root, Vector3(sx, 3.6, z), lc, 2.6, 11.0)

func _platform(root: Node3D) -> void:
	# Sea all round, a steel deck with railings, and the keeper's house.
	var sea := _m("sea", Color(0.03, 0.08, 0.12), 0.05, 0.3)
	for p in [Vector3(0, -0.3, NORTH - 14.0), Vector3(-HALF_W - 16.0, -0.3, -6.0), Vector3(HALF_W + 16.0, -0.3, -6.0)]:
		kit.box(root, Vector3(30.0 if p.x != 0.0 else 90.0, 0.1, 26.0 if p.x == 0.0 else 60.0), p, sea)
	var yellow := _surf("metal", "rail", Color(0.85, 0.68, 0.15), 0.5, 0.4)
	for y in [0.55, 1.1]:
		for sx in [-1.0, 1.0]:
			kit.box(root, Vector3(0.08, 0.08, SOUTH - NORTH), Vector3(sx * (HALF_W - 0.5), y, (SOUTH + NORTH) / 2.0), yellow)
		kit.box(root, Vector3(HALF_W * 2 - 1, 0.08, 0.08), Vector3(0, y, NORTH + 0.5), yellow)
	for i in 11:
		kit.box(root, Vector3(0.1, 1.2, 0.1), Vector3(-20.0 + i * 4.0, 0.6, NORTH + 0.5), yellow)
		for sx in [-1.0, 1.0]:
			kit.box(root, Vector3(0.1, 1.2, 0.1), Vector3(sx * (HALF_W - 0.5), 0.6, NORTH + 1.0 + i * 4.0), yellow)
	# The house, with one lit window. The lamp.
	var plank := _surf("wood", "house", Color(0.62, 0.6, 0.54))
	kit.box(root, Vector3(13.0, 4.2, 5.0), Vector3(0, 2.1, -18.5), plank, true)
	kit.box(root, Vector3(14.0, 0.35, 6.0), Vector3(0, 4.35, -18.5), _surf("metal", "roof", Color(0.35, 0.2, 0.17), 0.6, 0.3))
	kit.box(root, Vector3(1.3, 2.3, 0.08), Vector3(-1.5, 1.15, -15.96), _m("door", Color(0.2, 0.32, 0.35), 0.6))
	for wx in [-4.5, 4.8]:
		kit.box(root, Vector3(1.4, 1.2, 0.06), Vector3(wx, 2.2, -15.96), _m("dark_glass", Color(0.05, 0.07, 0.1), 0.1, 0.4))
	kit.box(root, Vector3(1.4, 1.2, 0.08), Vector3(1.8, 2.2, -15.95), kit.emissive(Color(1.0, 0.78, 0.4), 4.0))
	kit.omni(root, Vector3(1.8, 2.4, -14.6), Color(1.0, 0.75, 0.4), 3.4, 13.0)
	kit.label3d(root, "NODE ONE", Vector3(-4.5, 3.5, -15.9), Color(1.0, 0.85, 0.6), 34, 0.0)
	# Mast with the uplink antenna, weather instruments and a crane.
	var steel := _surf("metal", "steel", Color(0.6, 0.62, 0.64), 0.4, 0.6)
	kit.cyl(root, 0.22, 13.0, Vector3(9.0, 6.5, -17.5), steel, true, 0.12)
	for k in 4:
		kit.box(root, Vector3(3.0 - k * 0.5, 0.06, 0.06), Vector3(9.0, 8.0 + k * 1.2, -17.5), steel)
	var up := kit.cyl(root, 0.5, 0.5, Vector3(9.0, 13.4, -17.2), steel, false, 1.7)
	up.rotation_degrees.x = 25
	var beacon := kit.omni(root, Vector3(9.0, 14.4, -17.0), Color(1.0, 0.25, 0.2), 2.4, 12.0, World.BlinkLight)
	beacon.set("period", 2.2)
	kit.box(root, Vector3(1.0, 1.2, 1.0), Vector3(-9.0, 1.3, -20.0), _surf("wood", "screen", Color(0.85, 0.85, 0.82)), true)
	kit.cyl(root, 0.5, 6.0, Vector3(-15.5, 3.0, -16.0), yellow, true)
	kit.box(root, Vector3(0.4, 0.4, 8.0), Vector3(-15.5, 6.0, -18.5), yellow)
	# Arjun's fish rack and a few drums.
	kit.box(root, Vector3(2.6, 0.08, 0.08), Vector3(-8.5, 1.9, -4.5), plank)
	for sx in [-1.2, 1.2]:
		kit.box(root, Vector3(0.1, 1.9, 0.1), Vector3(-8.5 + sx, 0.95, -4.5), plank)
	for k in 5:
		kit.box(root, Vector3(0.12, 0.45, 0.05), Vector3(-9.4 + k * 0.45, 1.6, -4.5), _m("fish", Color(0.6, 0.65, 0.7), 0.3, 0.4))
	for p in [Vector3(13, 0, 2), Vector3(13.8, 0, 2.7), Vector3(-14, 0, 3)]:
		kit.cyl(root, 0.38, 1.0, p + Vector3(0, 0.5, 0), _surf("metal", "drum", Color(0.2, 0.35, 0.45), 0.5, 0.4), true)
	_lamp(root, Vector3(-7, 0, 5), Color(1.0, 0.8, 0.5), 1.8, true)
	_lamp(root, Vector3(10, 0, -3), Color(1.0, 0.8, 0.5), 1.8)
