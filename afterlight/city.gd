extends Node
## Dresses the campaign's places: loads each district's modelled scenery
## (afterlight/zones), gives it the shared surface shader, closes the roofs of
## indoor places for the street-level camera, and feeds the weather to the
## shaders. The district scripts keep the story, hazards, loot and people.
## Layout, textures and models began as Astra's Afterlight 3.0 edition.
const ROOT = "res://afterlight/"
const SCALES = [3.4, 4., 2.6, 2.7, 2.7, 2.5, 3., 3.5, 2.6, 3., 4., 3., 3., 2.5, 4., 8.]
## Which texture cell each of the workshop street's own materials uses.
const HOME = {"ws_floor": 3, "ws_wall": 14, "ws_brick": 2, "asphalt": 0, "concrete": 1, "sidewalk": 1, "wood": 3, "shutter": 7, "desk": 3, "store": 2, "steel": 5, "cabinet": 7, "dumpster": 5, "crate": 3, "metal": 5, "bboard": 30, "peg": 3, "rack": 5, "inverter": 27, "blanket": 7}
const GROUND = ["tar", "cast", "tile", "grass", "ballast", "earth", "paver", "deck"]
const METAL = ["steel", "oxide", "tin", "deck", "radio", "data", "gear", "roll", "freight", "fan"]
const DEPTH = {"tar": .4, "ballast": 1.0, "stone": 1.3, "brick": 1.1, "paver": 1.0, "deck": 1.0}
const WINDOWS = {"apart": 1, "tenement": 2, "curtain": 3, "factory": 4}
const INDOORS = ["labs", "level_b", "underground"]

var manifest
var app
var mats = {}                 # cell name -> material
var world_mats = {}           # "cell|colour" -> world-projected material
var settings
var quality = 1
var refresh_t = 0.0
var room_id = ""
var local_grade = null
var home_env = null
var wet = 0.0

func start(host):
	app = host
	settings = get_node("/root/Settings")
	quality = int(settings.graphics_quality)
	manifest = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "city.json"))
	# Loot, notes and caches stand where the new scenery leaves room for them.
	for id in app.data.districts:
		var zone = app.data.district(id)
		var moves = manifest.zones[id].pos
		for obj in zone.containers + zone.notes:
			if moves.has(obj.key):
				obj.pos = Vector3(moves[obj.key][0], 0, moves[obj.key][1])
		zone.cache.pos = Vector3(moves.cache[0], 0, moves.cache[1])
	get_tree().node_added.connect(added)
	settings.changed.connect(options_changed)

func added(n):
	if not (n is Node3D) or not n.get_script():
		return
	match n.get_script().resource_path:
		"res://scripts/world/district_world.gd": load_district.call_deferred(n)
		"res://scripts/world/labs_world.gd": load_labs.call_deferred(n)

func options_changed():
	quality = int(settings.graphics_quality)
	for m in mats.values() + world_mats.values():
		if m is ShaderMaterial:
			m.set_shader_parameter("detail", 1.0 if quality > 0 else 0.0)
	if app.playing():
		show_shells()
		for l in app.game.find_children("LocationLight*", "OmniLight3D", true, false):
			l.visible = quality > 0 or int(l.get_meta("index", 0)) < 3

# ---------------------------------------------------------------- materials

func _surface(cell, projected):
	var m = ShaderMaterial.new()
	m.shader = load("res://assets/shaders/surface_world.gdshader" if projected else "res://assets/shaders/surface_uv.gdshader")
	if ResourceLoader.exists(ROOT + "tex/" + cell + ".png"):
		m.set_shader_parameter("albedo_tex", load(ROOT + "tex/" + cell + ".png"))
		m.set_shader_parameter("normal_tex", load(ROOT + "tex/" + cell + "_n.png"))
	m.set_shader_parameter("puddle_tex", load("res://assets/shaders/puddles.png"))
	m.set_shader_parameter("rough", 0.46 if cell in METAL else (0.14 if cell in ["curtain", "glass"] else (0.62 if cell == "tar" else 0.78)))
	m.set_shader_parameter("metal", 0.33 if cell in METAL else (0.24 if cell in ["curtain", "glass"] else 0.0))
	m.set_shader_parameter("normal_depth", DEPTH.get(cell, 0.75))
	m.set_shader_parameter("tarmac", 1.0 if cell == "tar" else 0.0)
	m.set_shader_parameter("ground", 1.0 if cell in GROUND else 0.0)
	m.set_shader_parameter("windows", WINDOWS.get(cell, 0))
	m.set_shader_parameter("detail", 1.0 if quality > 0 else 0.0)
	return m

func prepare():
	if not mats.is_empty():
		return
	for cell in manifest.cells:
		if cell == "leaf":
			var leaf = ShaderMaterial.new()
			leaf.shader = load("res://assets/shaders/leaf.gdshader")
			mats[cell] = leaf
		elif cell == "sea":
			var sea = ShaderMaterial.new()
			sea.shader = load("res://assets/shaders/sea.gdshader")
			sea.set_shader_parameter("normal_tex", load(ROOT + "tex/sea_n.png"))
			sea.set_shader_parameter("albedo_tex", load(ROOT + "tex/sea.png"))
			mats[cell] = sea
		elif cell in ["glow", "lamp"]:
			var glow = StandardMaterial3D.new()
			glow.vertex_color_use_as_albedo = true
			glow.vertex_color_is_srgb = true
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glow.albedo_color = Color(1.7, 1.5, 1.3) if cell == "lamp" else Color(1.25, 1.15, 1.05)
			mats[cell] = glow
		else:
			mats[cell] = _surface(cell, false)

## A texture laid on by world position, for the street's untextured blocks.
func world_material(cell_index, color, indoor):
	var cell = manifest.cells[cell_index]
	var key = "%s|%s|%s" % [cell, color.to_html(), indoor]
	if not world_mats.has(key):
		var m = _surface(cell, true)
		var s = SCALES[cell_index] if cell_index < SCALES.size() else 5.0
		m.set_shader_parameter("uv_scale", 1.0 / s)
		m.set_shader_parameter("tint", color)
		if indoor:
			m.set_shader_parameter("ground", 0.0)
		world_mats[key] = m
	return world_mats[key]

## Swaps every mesh under `root` that wears one of `from`'s materials.
func swap(root, table):
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if table.has(mi.material_override):
			mi.material_override = table[mi.material_override]

# ------------------------------------------------------------------- places

func place(n, id):
	var d = manifest.zones[id]
	n.set_meta("zone", id)
	var root3 = Node3D.new()
	root3.name = "DistrictArt"
	n.add_child(root3)
	if d.triangles > 0:
		var part = load(ROOT + "zones/" + id + ".scn").instantiate()
		for mi in part.get_children():
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, mats[mi.mesh.surface_get_name(i)])
			# Grass and gravel far away need no shadow pass of their own.
			mi.visibility_range_end = 95.0
		root3.add_child(part)
	if d.walls.size() > 0:
		var body = StaticBody3D.new()
		root3.add_child(body)
		var floor_shape = CollisionShape3D.new()
		floor_shape.name = "Floor"
		floor_shape.shape = BoxShape3D.new()
		floor_shape.shape.size = Vector3(46, .2, 48)
		floor_shape.position = Vector3(0, -.1, -6)
		body.add_child(floor_shape)
		for r in d.walls:
			var shape = CollisionShape3D.new()
			var box = BoxShape3D.new()
			box.size = Vector3(r[2], 3.8, r[3])
			shape.shape = box
			shape.position = Vector3(r[0], 1.8, r[1])
			body.add_child(shape)
	for v in d.signs:
		var label = Label3D.new()
		label.font = preload("res://assets/fonts/Rajdhani-Bold.ttf")
		label.text = v[3]
		label.font_size = 64
		label.pixel_size = min(v[4] * .88 / max(1.0, label.font.get_string_size(v[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x), v[5] / 87.)
		label.modulate = Color(v[6])
		label.outline_size = 2
		label.position = Vector3(v[0], v[1], v[2] + .01)
		label.double_sided = false
		root3.add_child(label)
	for i in d.lights.size():
		var v = d.lights[i]
		var lamp = OmniLight3D.new()
		lamp.name = "LocationLight" + str(i)
		lamp.set_meta("index", i)
		lamp.visible = quality > 0 or i < 3
		lamp.position = Vector3(v[0], v[1], v[2])
		lamp.light_color = Color(v[3])
		lamp.light_energy = v[4] * 2.0
		lamp.omni_range = v[5] * 1.6
		lamp.omni_attenuation = 1.3
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 32
		lamp.distance_fade_length = 10
		root3.add_child(lamp)
	if id in INDOORS or id == "home":
		build_shell(root3, id)
	show_shells()

## Roof, beams and any missing wall. Hidden in the overhead view, which looks
## down through where the roof would be.
func build_shell(root3, id):
	var shell = Node3D.new()
	shell.name = "Shell"
	root3.add_child(shell)
	var b = [-8.2, -6.2, 8.2, 6.2] if id == "home" else manifest.zones[id].bounds
	var h = 4.15 if id == "home" else (3.35 if id == "labs" else 4.4)
	var mid = Vector3((b[0] + b[2]) * .5, 0, (b[1] + b[3]) * .5)
	var size = Vector3(b[2] - b[0], 0, b[3] - b[1])
	var ceil_m = world_material(7 if id == "home" else 1, Color(.50, .50, .52), true)
	var beam_m = world_material(3 if id == "home" else 5, Color(.62, .56, .50), true)
	_slab(shell, Vector3(size.x, .14, size.z), mid + Vector3(0, h + .07, 0), ceil_m, true)
	var n = int(size.z / 2.6)
	for i in n:
		_slab(shell, Vector3(size.x, .24, .17), Vector3(mid.x, h - .12, b[1] + (i + .5) * size.z / n), beam_m)
	if id == "home":
		# South wall above the old knee wall, with a strip of dark windows.
		var brick = world_material(2, Color(.86, .82, .80), true)
		_slab(shell, Vector3(16.4, 1.1, .4), Vector3(0, 1.42, 6.0), brick, true)
		_slab(shell, Vector3(16.4, .95, .4), Vector3(0, 3.70, 6.0), brick, true)
		for i in 5:
			_slab(shell, Vector3(.5, 1.4, .4), Vector3(-7.95 + i * 3.975, 2.6, 6.0), brick, true)
		var pane = StandardMaterial3D.new()
		pane.albedo_color = Color(.10, .14, .19, .45)
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pane.roughness = .08
		pane.metallic = .3
		_slab(shell, Vector3(15.6, 1.4, .03), Vector3(0, 2.6, 5.95), pane)
		for i in 15:
			_slab(shell, Vector3(.05, 1.4, .07), Vector3(-7.3 + i * 1.04, 2.6, 5.93), beam_m)
		_slab(shell, Vector3(15.6, .05, .07), Vector3(0, 2.6, 5.93), beam_m)
	else:
		var wall = world_material(1, Color(.72, .74, .76), true)
		for s in [[Vector3(size.x, h, .3), Vector3(mid.x, h * .5, b[3] + .3)], [Vector3(size.x, h, .3), Vector3(mid.x, h * .5, b[1] - .5)],
				[Vector3(.3, h, size.z), Vector3(b[0] - .3, h * .5, mid.z)], [Vector3(.3, h, size.z), Vector3(b[2] + .3, h * .5, mid.z)]]:
			_slab(shell, s[0], s[1], wall, true)
		if id != "labs":
			for i in 4:
				_slab(shell, Vector3(.12, .07, 5.0), Vector3(mid.x + (1.7 if i % 2 else -1.7), h - .28, b[1] + 5.0 + i * 9.0), beam_m)

func _slab(parent, size, pos, m, solid = false):
	var mi = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var body = StaticBody3D.new()
		var cs = CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = size
		body.add_child(cs)
		mi.add_child(body)

func show_shells():
	for s in app.game.find_children("Shell", "Node3D", true, false) if app.playing() else []:
		s.visible = settings.camera_style == 0

func load_district(n):
	if not is_instance_valid(n) or not n.is_inside_tree() or n.has_node("DistrictArt"):
		return
	prepare()
	# Replace the old scenery and its collision boxes. Keep weather and quest nodes.
	var original = n.get_node("Static")
	original.hide()
	for c in original.find_children("*", "CollisionShape3D", true, false):
		c.disabled = true
	place(n, n.data.id)
	if is_instance_valid(app.nav):
		app.nav.owner_world = null
	check_spawn.call_deferred(n)

func check_spawn(n):
	if not app.playing() or not is_instance_valid(n) or app.game.district != n:
		return
	var g = app.game
	var p = n.to_local(g.player.global_position)
	if abs(p.z) > 70:
		return
	var b = manifest.zones[n.data.id].bounds
	var blocked = p.x < b[0] or p.x > b[2] or p.z < b[1] or p.z > b[3]
	for w in manifest.zones[n.data.id].walls:
		if abs(w[0] - p.x) < w[2] * .5 + .325 and abs(w[1] - p.z) < w[3] * .5 + .325:
			blocked = true
	if blocked:
		g.player.global_position = n.to_global(Vector3(0, .05, 9))
	g.camera.snap()

func load_labs(n):
	if not is_instance_valid(n) or not n.is_inside_tree() or n.has_node("DistrictArt"):
		return
	prepare()
	var table = {}
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if not m.mesh or m.mesh.get_surface_count() == 0 or not m.material_override is StandardMaterial3D:
			continue
		var b = m.mesh.get_aabb().size
		if b.x > 6 or b.z > 6:
			table[m.material_override] = world_material(4 if b.y < .3 else 1, Color(.9, .91, .92), true)
	swap(n, table)
	place(n, "labs")

func home(g):
	room_id = ""
	local_grade = null
	home_env = g.world.env
	prepare()
	var w = g.world
	var table = {}
	for key in w._mats:
		var m = w._mats[key]
		if key in HOME:
			var col = Color(.9, .91, .92)
			if key in ["dumpster", "blanket"]:
				col = m.albedo_color.lightened(.28)
			elif key == "steel" or key == "metal":
				col = Color(.77, .81, .84)
			table[m] = world_material(HOME[key], col, key.begins_with("ws_") or key in ["wood", "desk", "peg", "rack"])
		elif key.begins_with("facade_"):
			table[m] = world_material(16 if key.hash() % 2 else 17, Color(.9, .9, .9), false)
	swap(w, table)
	place(w, "home")

## Which place the player is in: outdoors uses the world's own sky and light.
## Indoor places get an even, artificial fill instead.
func atmosphere(g):
	var id = "home"
	if is_instance_valid(g.labs_world) and g.in_labs():
		id = "labs"
	elif is_instance_valid(g.district) and g.district.is_visible_in_tree():
		id = g.district.get_meta("zone", "home")
	if room_id == id:
		return
	room_id = id
	g.world.place_sky(id)
	if not id in INDOORS:
		g.camera.environment = null
		g.world.moon.visible = true
		local_grade = null
		return
	local_grade = home_env.duplicate()
	local_grade.background_mode = Environment.BG_COLOR
	local_grade.background_color = Color(.01, .012, .016)
	local_grade.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	local_grade.ambient_light_color = Color("b4c2cc") if id == "labs" else (Color("7fa0b4") if id == "level_b" else Color("a9a49c"))
	local_grade.ambient_light_energy = .80 if id == "labs" else 1.35
	local_grade.fog_light_color = Color(.045, .055, .065)
	local_grade.fog_density = .012
	local_grade.tonemap_exposure = 1.55
	g.camera.environment = local_grade
	g.world.moon.visible = false

func _process(delta):
	if not app.playing() or mats.is_empty() or get_tree().paused:
		return
	refresh_t += delta
	if refresh_t < .1:
		return
	refresh_t = 0.
	var g = app.game
	atmosphere(g)
	if room_id == "level_b" and local_grade:
		# Emergency lights only, until the bus is closed.
		local_grade.ambient_light_energy = 1.3 if app.gs.has_flag("c5_power_on") else .5
	var p = app.resources.weather_params()
	var indoors = room_id in INDOORS
	var rain = 0.0 if indoors else float(p.rain)
	# Streets soak in half a minute and take a few minutes to dry.
	var goal = 1.0 if rain > 0 else (.22 if not indoors else 0.0)
	wet = goal if indoors or wet == 0.0 else move_toward(wet, goal, .1 / (20.0 if goal > wet else 120.0))
	var hour = app.resources.hour()
	RenderingServer.global_shader_parameter_set("sl_wet", wet)
	RenderingServer.global_shader_parameter_set("sl_rain", rain)
	RenderingServer.global_shader_parameter_set("sl_wind", clampf(float(p.get("wind", 0.0)) + rain * .35 + .1, 0., 1.4))
	RenderingServer.global_shader_parameter_set("sl_dark", 1.0 if indoors else 1.0 - World.day_amount(hour) * .93)
	RenderingServer.global_shader_parameter_set("sl_life", city_life())
	var outside = g.player.is_outside() and not indoors
	g.player.model.rig.set_wet(wet if outside and rain > 0 else 0.0)

## 0 in the blackout, 1 once the story is done: how much of the city has its
## lights back. Every chapter, connected settlement and repair counts.
func city_life():
	var v = 0.0
	for i in 6:
		if app.gs.has_flag("chapter%d_complete" % (i + 1)):
			v += .09
	if app.gs.has_flag("tower_online"):
		v += .05
	v += .035 * NetGrid.connected_settlements().size()
	v += .05 * Restoration.done_count()
	return clampf(v, 0.0, 1.0)
