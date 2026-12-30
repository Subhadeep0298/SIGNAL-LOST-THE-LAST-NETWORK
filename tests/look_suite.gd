## Tests for 4.0: the street camera and touch gestures, the people, the city
## art and shaders, and that every place can really be walked around.
extends RefCounted

const PLACES := ["residential", "electronics_market", "university", "research_lab", "comm_tower", "substation", "hospital", "industrial", "settlement", "harbor", "earth_station", "level_b", "platform", "underground"]

var r # the test runner
var gs
var st

func run(runner) -> void:
	r = runner
	gs = r.A["GameState"]
	st = r.A["Settings"]
	_maths()
	_gestures()
	_settings()
	await _people()
	await _in_game()

func check(ok: bool, label: String) -> void:
	r.check(ok, label)

func _maths() -> void:
	check(CameraMath.camera_relative(Vector2(0, -1), 0.0).is_equal_approx(Vector3(0, 0, -1)), "with the camera facing north, up on the stick walks north")
	check(CameraMath.camera_relative(Vector2(0, -1), PI / 2).is_equal_approx(Vector3(-1, 0, 0)), "turn the camera and up on the stick turns with it")
	var o := CameraMath.offset_to_orbit(Vector3(0, 8.58, 6.7))
	check(CameraMath.orbit_offset(o.x, o.y, o.z).is_equal_approx(Vector3(0, 8.58, 6.7)), "the overhead view keeps the original angle")
	var a := 0.0
	var b := 0.0
	for i in 30:
		a = lerpf(a, 1.0, CameraMath.smooth_factor(8.0, 1.0 / 30.0))
	for i in 60:
		b = lerpf(b, 1.0, CameraMath.smooth_factor(8.0, 1.0 / 60.0))
	check(absf(a - b) < 0.001, "the camera moves the same at 30 and 60 FPS")

func _gestures() -> void:
	var g := TouchGestures.new()
	check(g.drag(0, Vector2(50, 50))["orbit"] == Vector2.ZERO, "a finger that started on a button never turns the view")
	g.press(1, Vector2(100, 100))
	check(g.drag(1, Vector2(130, 90))["orbit"] == Vector2(30, -10), "one finger looks around")
	g.press(2, Vector2(230, 90))
	var z: Dictionary = g.drag(2, Vector2(330, 90))
	check(z["orbit"] == Vector2.ZERO and is_equal_approx(z["zoom"], 0.5), "spreading two fingers zooms in and does not turn")
	g.release(2)
	check(g.drag(1, Vector2(140, 90))["orbit"] == Vector2(10, 0), "lifting one finger goes back to looking without a jump")

func _settings() -> void:
	var path := "user://settings.cfg"
	var had := FileAccess.file_exists(path)
	var old := FileAccess.get_file_as_string(path) if had else ""
	var before := [st.camera_style, st.camera_sensitivity, st.camera_invert_y, st.fps_limit]
	st.camera_style = 1
	st.camera_sensitivity = 1.6
	st.camera_invert_y = true
	st.fps_limit = 30
	st.save_settings()
	st.camera_style = 0
	st.camera_sensitivity = 1.0
	st.camera_invert_y = false
	st.fps_limit = 60
	st.load_settings()
	check(st.camera_style == 1 and is_equal_approx(st.camera_sensitivity, 1.6) and st.camera_invert_y and st.fps_limit == 30, "camera and frame rate choices are remembered")
	st.camera_style = before[0]
	st.camera_sensitivity = before[1]
	st.camera_invert_y = before[2]
	st.fps_limit = before[3]
	if had:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(old)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	st.apply_fps_limit()

func _people() -> void:
	var bad: Array = []
	var looks := {}
	for id in NpcModel.STYLES:
		var ch = r.A["Data"].character(id)
		var m := NpcModel.new(ch.look if ch else {}, id)
		r.add_child(m)
		await r.get_tree().process_frame
		for part in ["head", "hands", "pants", "boots"]:
			if not m.rig.parts.has(part) or m.rig.parts[part].mesh == null:
				bad.append("%s/%s" % [id, part])
		var sig := ",".join(m.rig.parts.keys()) + str(m.rig.materials.map(func(x): return x.get_shader_parameter("base")))
		if looks.has(sig):
			bad.append("%s looks like %s" % [id, looks[sig]])
		looks[sig] = id
		m.animate(0.0, false, 0.1)
		m.queue_free()
	check(bad.is_empty() and looks.size() >= 11, "all %d named survivors are complete people and no two look alike %s" % [looks.size(), str(bad)])
	var p := PlayerModel.new()
	r.add_child(p)
	var foot: int = p.rig.ids["foot_l"]
	var lo := 9.0
	var hi := -9.0
	for i in 60:
		p.animate(3.4, false, 1.0 / 30.0)
		p.rig.force_update_all_bone_transforms()
		var y := p.rig.get_bone_global_pose(foot).origin.z
		lo = minf(lo, y)
		hi = maxf(hi, y)
	check(hi - lo > 0.3, "walking swings the feet (%.2f m)" % (hi - lo))
	p.queue_free()

func _touch(index: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _swipe(index: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = to
	e.relative = to - from
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _in_game() -> void:
	r.get_tree().root.size = Vector2i(1280, 720)
	var quality: int = st.graphics_quality
	st.graphics_quality = 2
	st.camera_style = 0
	var main = load("res://scripts/main.gd").new()
	r.get_tree().root.add_child(main)
	await r.get_tree().process_frame
	main.start_new("3", "Look")
	await r.create_timer(0.4).timeout
	var game = main.current
	for c in game.ui.root.get_children():
		if c is ChapterCard:
			c.queue_free()
	r.A["DialogueManager"].reset()
	await r.create_timer(0.3).timeout
	r.A["DialogueManager"].reset()
	await r.create_timer(0.2).timeout
	var cam = game.camera
	var city = r.get_tree().root.get_node("Afterlight").city
	# Look with the right thumb while the left one walks.
	var y0: float = cam.yaw_goal
	_touch(3, Vector2(760, 330), true)
	_swipe(3, Vector2(760, 330), Vector2(860, 330))
	_touch(3, Vector2(860, 330), false)
	check(absf(cam.yaw_goal - y0) > 0.2, "a swipe on the open screen turns the view")
	cam.reset_view()
	cam.snap()
	# Backed up against the south wall, the camera stays inside the room.
	game.player.position = Vector3(0, 0.05, 4.6)
	await r.get_tree().physics_frame
	await r.get_tree().physics_frame
	cam.snap()
	check(cam.global_position.z < 5.95, "the camera does not go through the wall behind you (z %.2f)" % cam.global_position.z)
	var shells: Array = r.get_tree().root.find_children("Shell", "Node3D", true, false)
	check(shells.size() > 0 and shells.all(func(s): return s.visible), "the workshop has a roof in the street view")
	st.camera_style = 1
	st.changed.emit()
	cam.snap()
	check(shells.all(func(s): return not s.visible) and cam.global_position.y > 7.0, "the overhead view looks in through the roof")
	st.camera_style = 0
	st.changed.emit()
	cam.snap()
	# Changing graphics quality must not strip the textures.
	for q in [0, 1, 2]:
		st.graphics_quality = q
		st.changed.emit()
		await r.get_tree().process_frame
	var bare: Array = []
	for key in city.world_mats:
		if city.world_mats[key].get_shader_parameter("albedo_tex") == null:
			bare.append(key)
	var worn: int = game.world.find_children("*", "MeshInstance3D", true, false).filter(func(n): return city.world_mats.values().has(n.material_override)).size()
	check(bare.is_empty() and worn > 20, "every surface keeps its texture when graphics quality changes (%d worn) %s" % [worn, str(bare)])
	# The city lights up as the network comes back.
	var dark: float = city.city_life()
	for i in 6:
		gs.set_flag("chapter%d_complete" % (i + 1))
	gs.set_flag("tower_online")
	check(dark < 0.1 and city.city_life() > 0.5, "windows come back on across the city as the story goes on (%.2f to %.2f)" % [dark, city.city_life()])
	r.A["DialogueManager"].reset()
	# Everything that can be used can be walked to.
	for f in ["c3_started", "c4_started", "c5_started", "c5_door_open", "c5_power_on", "c5_timeline", "c6_passage", "c6_met_halden", "rf_located_ghost_uhf", "visited_earth_station", "c3_lna_fitted", "met_asha", "read_dn_university_telescope", "visited_underground"]:
		gs.set_flag(f)
	r.A["DialogueManager"].reset()
	var stuck: Array = []
	var empty: Array = []
	for id in PLACES:
		gs.world["area"] = id
		game._apply_area()
		r.A["DialogueManager"].reset()
		for i in 5:
			await r.get_tree().physics_frame
		if game.district == null or game.district.data.id != id or not game.district.has_node("DistrictArt"):
			empty.append(id)
			continue
		var seen := _flood(game)
		for key in game.district.interactables:
			var it = game.district.interactables[key]
			var at: Vector3 = it.global_position
			var ok := false
			for c in seen:
				if Vector2(c.x, c.y).distance_to(Vector2(at.x, at.z)) < it.radius - 0.15:
					ok = true
					break
			if not ok:
				stuck.append("%s/%s" % [id, key])
	check(empty.is_empty(), "all %d places load their new scenery %s" % [PLACES.size(), str(empty)])
	check(stuck.is_empty(), "everything you can use can be walked to %s" % str(stuck))
	st.graphics_quality = quality
	st.changed.emit()
	r.A["SaveManager"].delete_slot("3")
	r.A["SaveManager"].delete_slot("auto")
	main.queue_free()
	await r.get_tree().process_frame

## Every half metre a player-sized body can reach from where it arrived.
func _flood(game) -> Array:
	const STEP := 0.5
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.exclude = [game.player.get_rid()]
	var from := Vector2(game.player.global_position.x, game.player.global_position.z)
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty() and seen.size() < 12000:
		var c: Vector2i = todo.pop_back()
		for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + s
			if seen.has(n) or absi(n.x) > 60 or absi(n.y) > 90:
				continue
			seen[n] = false
			var p := from + Vector2(n) * STEP
			q.transform = Transform3D(Basis(), Vector3(p.x, 1.0, p.y))
			if space.intersect_shape(q, 1).is_empty():
				seen[n] = true
				todo.append(n)
	var out: Array = []
	for n in seen:
		if seen[n]:
			out.append(from + Vector2(n) * STEP)
	return out
