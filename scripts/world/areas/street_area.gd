## The street outside the workshop as a scene component
## (scenes/world/street.tscn): buildings, store, vehicles, the cell tower
## and street props. Uses the shared World helpers; state stays in World.
class_name StreetArea
extends Node3D

var _w: World

## Builds the street. Called by World after this node is added.
func build(world: World) -> void:
	_w = world
	var out: Node3D = self
	var asphalt := _w.mat("asphalt", Color(0.1, 0.105, 0.12), 0.55, 0.1)
	var sidewalk := _w.mat("sidewalk", Color(0.3, 0.31, 0.32), 0.85)
	var concrete := _w.mat("concrete", Color(0.42, 0.42, 0.4), 0.9)
	var metal_m := _w.mat("metal", Color(0.45, 0.48, 0.52), 0.45, 0.6)
	var dark_m := _w.mat("dark", Color(0.08, 0.09, 0.1), 0.6, 0.2)

	# Ground: one collision slab, visuals split into tiles so each tile only
	# receives the few lights near it (mobile renderers cap lights per mesh).
	var slab := _w.box(out, Vector3(52, 0.2, 40), Vector3(0, -0.12, -26), asphalt, true)
	slab.visible = false
	for gx in range(-26, 26, 8):
		for gz in range(-46, -6, 8):
			_w.box(out, Vector3(8, 0.2, 8), Vector3(gx + 4, -0.12, gz + 4), asphalt)
	_w.box(out, Vector3(52, 0.05, 3.0), Vector3(0, 0.0, -7.6), sidewalk)
	_w.box(out, Vector3(52, 0.05, 3.0), Vector3(0, 0.0, -38.0), sidewalk)
	# Road markings
	for i in 9:
		_w.box(out, Vector3(2.2, 0.01, 0.18), Vector3(-20 + i * 5.0, 0.0, -23), _w.mat("marking", Color(0.75, 0.7, 0.55), 0.8))
	# Puddles live in the asphalt texture (glossy patches) plus the light
	# reflections added by World.Props.
	# Boundary: low barriers + invisible walls
	for x in [-24.0, 24.0]:
		_w.box(out, Vector3(0.5, 6, 40), Vector3(x, 3, -26), _w.mat("invis", Color(0, 0, 0, 0)), true).visible = false
	_w.box(out, Vector3(52, 6, 0.5), Vector3(0, 3, -45.5), _w.mat("invis", Color(0, 0, 0, 0)), true).visible = false
	for i in 6:
		_w.box(out, Vector3(1.8, 0.8, 0.5), Vector3(-21 + i * 0.1, 0.4, -12 - i * 4.5), concrete, true, PI / 2)
		_w.box(out, Vector3(1.8, 0.8, 0.5), Vector3(21 - i * 0.1, 0.4, -12 - i * 4.5), concrete, true, PI / 2)

	# Workshop exterior sign over the door
	_w.box(out, Vector3(4.0, 0.7, 0.1), Vector3(0, 3.5, -6.28), _w.mat("signboard", Color(0.12, 0.13, 0.16), 0.6))
	_w.label3d(out, "VOLT & WIRE REPAIRS", Vector3(0, 3.5, -6.35), Color(1.0, 0.7, 0.3), 34, PI)
	# Workshop roof edge + solar panels visible from the street
	_w.box(out, Vector3(16.4, 0.3, 0.6), Vector3(0, 4.1, -6.0), concrete)
	for i in 4:
		var sp := _w.box(out, Vector3(1.6, 0.05, 1.0), Vector3(-5 + i * 1.8, 4.6, -4.8), _w.mat("solar", Color(0.1, 0.15, 0.4), 0.2, 0.6))
		sp.rotation_degrees.x = -25

	_build_buildings(out, concrete, dark_m)
	_build_store(out, dark_m, metal_m)
	_build_signs(out)
	_build_vehicles(out, metal_m, dark_m)
	_build_tower(out, metal_m, dark_m)
	_build_street_props(out, metal_m, dark_m, concrete)

func _build_buildings(out: Node3D, concrete: Material, dark_m: Material) -> void:
	var facades := [
		# [pos, size, color]
		[Vector3(-14, 2.25, -5.5), Vector3(11, 4.5, 1.0), Color(0.24, 0.26, 0.3)],
		[Vector3(14, 2.25, -5.5), Vector3(11, 4.5, 1.0), Color(0.28, 0.24, 0.22)],
		[Vector3(-23.5, 8, -26), Vector3(1, 16, 36), Color(0.22, 0.24, 0.28)],
		[Vector3(23.5, 10, -26), Vector3(1, 20, 36), Color(0.26, 0.25, 0.27)],
		[Vector3(9, 9, -44.5), Vector3(14, 18, 1), Color(0.25, 0.27, 0.32)],
		[Vector3(-19, 7, -44.5), Vector3(8, 14, 1), Color(0.3, 0.26, 0.22)],
	]
	var win_warm: Material = _w.props.shader_mat("window", {"tint": Color(1.0, 0.72, 0.38), "energy": 1.5})
	var win_cold: Material = _w.props.shader_mat("window", {"tint": Color(0.45, 0.65, 1.0), "energy": 1.1})
	var win_dark := StandardMaterial3D.new()  # glass: mirrors the sky and neon
	win_dark.albedo_color = Color(0.02, 0.025, 0.035)
	win_dark.roughness = 0.06
	win_dark.metallic = 0.85
	var frame_m := _w.mat("metal_frame", Color(0.1, 0.1, 0.11), 0.5, 0.6)
	var sill_m := _w.mat("concrete_sill", Color(0.5, 0.5, 0.48), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 312
	for f in facades:
		var pos: Vector3 = f[0]
		var size: Vector3 = f[1]
		_w.box(out, size, pos, _w.mat("facade_%s" % str(f[2]), f[2], 0.9), true)
		# Windows grid on the face toward the street
		var along_x := size.x > size.z
		var count := int((size.x if along_x else size.z) / 2.2)
		for row in max(int(size.y / 3.0) - 1, 1):
			for i in count:
				var off := -((size.x if along_x else size.z) / 2.0) + 1.2 + i * 2.2
				var y: float = 2.5 + row * 3.0
				var r := rng.randf()
				var m: Material = win_dark
				if r > 0.82:
					m = win_warm
				elif r > 0.72:
					m = win_cold
				var wp: Vector3
				var ws: Vector3
				if along_x:
					wp = Vector3(pos.x + off, y, pos.z + (0.51 if pos.z < -40 else -0.51))
					ws = Vector3(1.2, 1.4, 0.05)
				else:
					wp = Vector3(pos.x + (0.51 if pos.x < 0 else -0.51), y, pos.z + off)
					ws = Vector3(0.05, 1.4, 1.2)
				_w.box(out, ws, wp, m)
				# Frame, mullion and sill around each window.
				var nrm := Vector3(0, 0, 0.02 if pos.z < -40 else -0.02) if along_x else Vector3(0.02 if pos.x < 0 else -0.02, 0, 0)
				var fw := ws + (Vector3(0.12, 0.12, 0.0) if along_x else Vector3(0.0, 0.12, 0.12))
				_w.box(out, Vector3(fw.x, 0.07, fw.z) if along_x else Vector3(0.07, 0.07, fw.z), wp + Vector3(0, 0.73, 0) + nrm, frame_m)
				_w.box(out, Vector3(0.06, 1.4, 0.07) if along_x else Vector3(0.07, 1.4, 0.06), wp + nrm, frame_m)
				_w.box(out, Vector3(fw.x + 0.1, 0.09, 0.22) if along_x else Vector3(0.22, 0.09, fw.z + 0.1), wp + Vector3(0, -0.76, 0) + nrm * 4.0, sill_m)

func _build_signs(out: Node3D) -> void:
	# Neon signs on the side buildings give each block its own colour.
	var hotel := _w.label3d(out, "H\nO\nT\nE\nL", Vector3(-22.9, 9.0, -20), Color(1.0, 0.25, 0.35), 110, PI / 2)
	hotel.line_spacing = -20
	_w.omni(out, Vector3(-21.5, 8.0, -20), Color(1.0, 0.2, 0.3), 2.0, 9.0, World.FlickerLight).flicker_chance = 0.12
	_w.label3d(out, "+ PHARMACY", Vector3(22.9, 4.5, -30), Color(0.3, 1.0, 0.5), 70, -PI / 2)
	_w.omni(out, Vector3(21.5, 4.5, -30), Color(0.3, 1.0, 0.5), 1.8, 8.0)
	_w.label3d(out, "NO SIGNAL", Vector3(22.9, 3.0, -16), Color(0.4, 0.8, 1.0), 48, -PI / 2)

func _build_store(out: Node3D, dark_m: Material, metal_m: Material) -> void:
	var base := Vector3(-8, 0, -43.5)
	_w.box(out, Vector3(12, 6.5, 1.0), base + Vector3(0, 3.25, -0.5), _w.mat("store", Color(0.2, 0.22, 0.26), 0.8), true)
	# Shopfront (broken glass, dark interior)
	_w.box(out, Vector3(9, 2.6, 0.05), base + Vector3(0, 1.5, 0.05), _w.mat("glass", Color(0.12, 0.2, 0.28), 0.05, 0.5))
	# Neon sign
	var neon := _w.label3d(out, "ELECTRONICS", base + Vector3(0, 4.2, 0.12), Color(0.3, 1.0, 1.0), 90)
	neon.name = "NeonSign"
	_w.omni(out, base + Vector3(0, 4.0, 1.5), Color(0.2, 0.9, 1.0), 2.2, 9.0, World.FlickerLight).flicker_chance = 0.06
	_w.label3d(out, "24h REPAIR · PARTS · RADIO", base + Vector3(0, 3.3, 0.12), Color(1.0, 0.3, 0.7), 34)
	_w.omni(out, base + Vector3(-3, 3.2, 1.2), Color(1.0, 0.25, 0.6), 1.0, 5.0)
	# Awning
	var aw := _w.box(out, Vector3(11, 0.1, 2.0), base + Vector3(0, 2.9, 1.0), _w.mat("awning", Color(0.55, 0.12, 0.12), 0.8))
	aw.rotation_degrees.x = 12
	# Display shelves outside and a counter by the door
	var shelf := Vector3(-11.5, 0, -40.8)
	_w.box(out, Vector3(2.2, 1.6, 0.6), shelf + Vector3(0, 0.8, 0), metal_m, true)
	for i in 4:
		_w.box(out, Vector3(0.35, 0.25, 0.35), shelf + Vector3(-0.8 + i * 0.5, 1.7, 0), _w.mat("boxes%d" % (i % 2), [Color(0.6, 0.5, 0.3), Color(0.3, 0.45, 0.6)][i % 2], 0.9))
	_w.add_interactable("store_shelf", "Store display shelves", shelf + Vector3(0, 0, 1.3), 1.8)
	var counter := Vector3(-4.5, 0, -41.0)
	_w.box(out, Vector3(2.5, 1.0, 0.8), counter + Vector3(0, 0.5, 0), _w.mat("counter", Color(0.35, 0.3, 0.25), 0.7), true)
	_w.box(out, Vector3(0.5, 0.35, 0.4), counter + Vector3(0.6, 1.17, 0), dark_m)
	_w.add_interactable("store_counter", "Store counter", counter + Vector3(0, 0, 1.3), 1.8)

func _wheel(parent: Node3D, p: Vector3, r: float, wdt: float, tyre: Material, rim: Material) -> void:
	var t := _w.cyl(parent, r, wdt, p, tyre)
	t.mesh.radial_segments = 18
	t.rotation_degrees.z = 90
	var hub := _w.cyl(parent, r * 0.58, wdt + 0.02, p, rim)
	hub.mesh.radial_segments = 12
	hub.rotation_degrees.z = 90

## Vehicle body built from tapered slabs: chassis, cabin, glass, lights, bumpers.
func _vehicle_lights(parent: Node3D, front_z: float, rear_z: float, half_w: float, y: float, dead := true) -> void:
	var head := _w.mat("plastic_headlight", Color(0.7, 0.72, 0.7), 0.1, 0.3)
	var tail := _w.emissive(Color(0.6, 0.02, 0.02), 0.3) if dead else _w.emissive(Color(1, 0.05, 0.03), 3.0)
	for sx in [-1.0, 1.0]:
		_w.box(parent, Vector3(0.36, 0.16, 0.05), Vector3(sx * (half_w - 0.28), y, front_z), head)
		_w.box(parent, Vector3(0.3, 0.14, 0.05), Vector3(sx * (half_w - 0.25), y + 0.05, rear_z), tail)

func _build_vehicles(out: Node3D, metal_m: Material, dark_m: Material) -> void:
	var tyre := _w.mat("dark_tyre", Color(0.05, 0.05, 0.055), 0.9)
	var rim := _w.mat("metal_rim", Color(0.5, 0.52, 0.55), 0.35, 0.9)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.03, 0.05, 0.07)
	glass.roughness = 0.04
	glass.metallic = 0.9
	var trim := _w.mat("plastic_trim", Color(0.07, 0.07, 0.075), 0.6)
	# Abandoned service van: _w.box body, sloped cab, roof ladder, open side door.
	var van := Node3D.new()
	van.position = Vector3(-10.5, 0, -19)
	van.rotation.y = 0.25
	out.add_child(van)
	var van_m := _w.mat("van", Color(0.5, 0.49, 0.45), 0.5, 0.2)
	_w.box(van, Vector3(2.1, 2.0, 3.6), Vector3(0, 1.5, 0.6), van_m, true)
	_w.box(van, Vector3(2.1, 1.0, 1.5), Vector3(0, 1.0, -1.85), van_m, true)
	var cab := _w.box(van, Vector3(2.04, 0.95, 1.0), Vector3(0, 1.85, -1.55), van_m)
	cab.rotation_degrees.x = -18
	_w.box(van, Vector3(1.9, 0.7, 0.05), Vector3(0, 1.95, -2.08), glass).rotation_degrees.x = -22
	for sx in [-1.06, 1.06]:
		_w.box(van, Vector3(0.04, 0.5, 0.8), Vector3(sx, 1.85, -1.5), glass)
	_w.box(van, Vector3(2.2, 0.25, 0.15), Vector3(0, 0.55, -2.62), trim)   # front bumper
	_w.box(van, Vector3(2.2, 0.25, 0.15), Vector3(0, 0.55, 2.45), trim)    # rear bumper
	_w.box(van, Vector3(1.9, 0.5, 0.04), Vector3(0, 0.92, -2.61), _w.mat("metal_grille", Color(0.2, 0.2, 0.21), 0.5, 0.8))
	_w.box(van, Vector3(0.05, 1.6, 1.3), Vector3(1.4, 1.25, 0.9), van_m).rotation_degrees.y = 25  # open side door
	_w.box(van, Vector3(0.02, 1.5, 1.2), Vector3(1.06, 1.3, 0.5), _w.mat("dark_interior", Color(0.03, 0.03, 0.035), 0.9))
	for sx in [-0.6, 0.6]:
		_w.box(van, Vector3(0.05, 0.05, 3.2), Vector3(sx, 2.55, 0.6), rim)  # roof rack
	_w.box(van, Vector3(1.4, 0.06, 0.4), Vector3(0, 2.62, 0.0), _w.mat("metal_ladder", Color(0.6, 0.6, 0.62), 0.4, 0.8))
	_w.box(van, Vector3(0.05, 0.12, 0.25), Vector3(1.12, 1.95, -1.95), trim)  # mirror
	_w.box(van, Vector3(0.05, 0.12, 0.25), Vector3(-1.12, 1.95, -1.95), trim)
	_vehicle_lights(van, -2.6, 2.42, 1.05, 0.95)
	for p in [Vector3(-0.95, 0.4, -1.6), Vector3(0.95, 0.4, -1.6), Vector3(-0.95, 0.4, 1.6), Vector3(0.95, 0.4, 1.6)]:
		_wheel(van, p, 0.4, 0.28, tyre, rim)
	_w.box(van, Vector3(0.02, 0.18, 3.4), Vector3(1.06, 1.15, 0.6), _w.mat("painted_stripe", Color(0.15, 0.3, 0.65), 0.5, 0.2))
	_w.label3d(van, "CITY RADIO SERVICE", Vector3(1.07, 1.8, 0.6), Color(0.15, 0.25, 0.55), 28, PI / 2, false)
	_w.add_interactable("van", "Abandoned van", van.position + Vector3(2.0, 0, 0.6), 2.0)

	# Wrecked sedan: low body, cabin with a smashed windscreen, flat tyre.
	var car := Node3D.new()
	car.position = Vector3(5.5, 0, -15)
	car.rotation.y = -0.6
	out.add_child(car)
	var car_m := _w.mat("car", Color(0.42, 0.08, 0.08), 0.35, 0.55)
	_w.box(car, Vector3(1.8, 0.62, 4.3), Vector3(0, 0.62, 0), car_m, true)
	var hood := _w.box(car, Vector3(1.74, 0.12, 1.3), Vector3(0, 0.96, -1.45), car_m)
	hood.rotation_degrees.x = 4
	var hood_up := _w.box(car, Vector3(1.6, 0.05, 1.1), Vector3(0, 1.25, -1.95), car_m)  # crumpled, popped hood
	hood_up.rotation_degrees.x = 35
	_w.box(car, Vector3(1.6, 0.5, 1.9), Vector3(0, 1.17, 0.25), car_m)
	_w.box(car, Vector3(1.66, 0.06, 1.7), Vector3(0, 1.44, 0.3), car_m)
	var ws_glass := _w.box(car, Vector3(1.5, 0.55, 0.04), Vector3(0, 1.17, -0.78), glass)
	ws_glass.rotation_degrees.x = -40
	_w.label3d(car, "✶", Vector3(0.3, 1.2, -0.82), Color(0.8, 0.85, 0.9, 0.7), 60, PI, false).rotation_degrees.x = -40
	var rear_glass := _w.box(car, Vector3(1.5, 0.5, 0.04), Vector3(0, 1.17, 1.25), glass)
	rear_glass.rotation_degrees.x = 40
	for sx in [-0.81, 0.81]:
		_w.box(car, Vector3(0.03, 0.36, 1.7), Vector3(sx, 1.2, 0.25), glass)
	_w.box(car, Vector3(1.9, 0.2, 0.12), Vector3(0, 0.45, -2.18), trim)
	_w.box(car, Vector3(1.9, 0.2, 0.12), Vector3(0, 0.45, 2.18), trim)
	_vehicle_lights(car, -2.16, 2.16, 0.9, 0.72)
	for p in [Vector3(-0.9, 0.35, -1.35), Vector3(0.9, 0.35, -1.35), Vector3(-0.9, 0.35, 1.35)]:
		_wheel(car, p, 0.35, 0.24, tyre, rim)
	_wheel(car, Vector3(0.9, 0.2, 1.35), 0.3, 0.26, tyre, rim)  # flat rear tyre
	_w.add_interactable("car", "Wrecked car", car.position + Vector3(1.6, 0, -1.0), 2.0)

	# A parked hatchback further down, covered in grime (decoration only).
	var hb := Node3D.new()
	hb.position = Vector3(-15.5, 0, -34.5)
	hb.rotation.y = 1.45
	out.add_child(hb)
	var hb_m := _w.mat("car_blue", Color(0.12, 0.2, 0.32), 0.4, 0.5)
	_w.box(hb, Vector3(1.7, 0.6, 3.8), Vector3(0, 0.6, 0), hb_m, true)
	_w.box(hb, Vector3(1.55, 0.55, 2.1), Vector3(0, 1.17, 0.4), hb_m)
	_w.box(hb, Vector3(1.45, 0.5, 0.04), Vector3(0, 1.15, -0.7), glass).rotation_degrees.x = -35
	for sx in [-0.79, 0.79]:
		_w.box(hb, Vector3(0.03, 0.4, 1.8), Vector3(sx, 1.2, 0.4), glass)
	_vehicle_lights(hb, -1.92, 1.92, 0.85, 0.7)
	for p in [Vector3(-0.85, 0.33, -1.2), Vector3(0.85, 0.33, -1.2), Vector3(-0.85, 0.33, 1.2), Vector3(0.85, 0.33, 1.2)]:
		_wheel(hb, p, 0.33, 0.22, tyre, rim)

func _build_tower(out: Node3D, metal_m: Material, dark_m: Material) -> void:
	var t := Node3D.new()
	t.name = "Tower"
	t.position = Vector3(NetworkManager.TOWER_LOCAL.x, 0, NetworkManager.TOWER_LOCAL.y)
	out.add_child(t)
	var steel := _w.mat("steel", Color(0.55, 0.58, 0.6), 0.5, 0.7)
	var h := 26.0
	# Lattice: 4 tapered legs + cross bracing
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var leg := _w.cyl(t, 0.09, h, Vector3(c.x * 0.75, h / 2.0, c.y * 0.75), steel, false, 0.06)
		leg.rotation_degrees = Vector3(c.y * -1.3, 0, c.x * 1.3)
	for i in 12:
		var y := 1.0 + i * 2.1
		var w := 1.5 - i * 0.07
		_w.box(t, Vector3(w * 1.05, 0.06, 0.06), Vector3(0, y, -w * 0.5), steel)
		_w.box(t, Vector3(w * 1.05, 0.06, 0.06), Vector3(0, y, w * 0.5), steel)
		_w.box(t, Vector3(0.06, 0.06, w * 1.05), Vector3(-w * 0.5, y, 0), steel)
		_w.box(t, Vector3(0.06, 0.06, w * 1.05), Vector3(w * 0.5, y, 0), steel)
		var diag := _w.box(t, Vector3(0.04, 2.2, 0.04), Vector3(0, y + 1.0, -w * 0.5), steel)
		diag.rotation_degrees.z = 35 if i % 2 == 0 else -35
	# Collision for the tower base
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.8, 4, 1.8)
	cs.shape = sh
	cs.position.y = 2
	body.add_child(cs)
	t.add_child(body)
	# Platforms at the selectable mast heights
	for y in [15.0, 20.0, 25.0]:
		_w.box(t, Vector3(1.8, 0.08, 1.8), Vector3(0, y * 0.92, 0), dark_m)
	# Panel antennas (broken: one hanging)
	for a in 3:
		var pa := _w.box(t, Vector3(0.3, 1.4, 0.12), Vector3(cos(a * 2.1) * 0.9, 23.5, sin(a * 2.1) * 0.9), _w.mat("panel", Color(0.85, 0.85, 0.82), 0.6))
		pa.rotation.y = -a * 2.1
		if a == 2:
			pa.rotation_degrees.z = 50
	# Omni whip on top
	_w.cyl(t, 0.04, 3.0, Vector3(0, h + 1.5, 0), metal_m)
	# Aviation beacon
	var bm := _w.emissive(Color(1, 0.1, 0.05), 4.0, true)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	bulb.mesh = sm
	bulb.material_override = bm
	bulb.position = Vector3(0, h + 0.2, 0)
	t.add_child(bulb)
	_w._tower_beacon = _w.omni(t, Vector3(0, h + 0.2, 0), Color(1, 0.15, 0.1), 2.0, 12.0, World.BlinkLight)
	_w._tower_beacon.mesh_mat = bm
	# Yagi (shown once mounted), aimed by the network config
	_w._yagi_node = Node3D.new()
	_w._yagi_node.position = Vector3(0, 23.0, 0)
	t.add_child(_w._yagi_node)
	_w.box(_w._yagi_node, Vector3(0.06, 0.06, 2.4), Vector3(0, 0, -1.2), metal_m)
	for i in 3:
		_w.box(_w._yagi_node, Vector3(1.6 - i * 0.15, 0.04, 0.04), Vector3(0, 0, -0.2 - i * 0.9), metal_m)
	_w._yagi_node.visible = false
	# Junction _w.box + maintenance cabinet at the base, inside a fence
	_w.box(t, Vector3(0.7, 1.0, 0.35), Vector3(-1.6, 0.9, 1.4), _w.mat("jbox", Color(0.55, 0.58, 0.5), 0.6, 0.3), true)
	_w._tower_status_mat = _w.emissive(Color(1, 0.2, 0.1), 3.0, true)
	_w.box(t, Vector3(0.1, 0.1, 0.05), Vector3(-1.6, 1.25, 1.59), _w._tower_status_mat)
	_w.add_interactable("tower", "Tower junction _w.box", t.position + Vector3(-1.6, 0, 2.6), 2.0)
	_w.box(t, Vector3(1.0, 1.6, 0.6), Vector3(2.2, 0.8, 1.0), _w.mat("cabinet", Color(0.3, 0.38, 0.42), 0.6, 0.4), true)
	_w.add_interactable("tower_cabinet", "Maintenance cabinet", t.position + Vector3(2.2, 0, 2.3), 1.8)
	# Fence posts
	for i in 8:
		var ang := i / 8.0 * TAU
		_w.cyl(t, 0.05, 2.0, Vector3(cos(ang) * 3.2, 1.0, sin(ang) * 3.2), metal_m)
	_w.label3d(t, "DANGER · RF HAZARD", Vector3(0, 1.6, 3.25), Color(1.0, 0.85, 0.2), 24, 0, false)

func _build_street_props(out: Node3D, metal_m: Material, dark_m: Material, concrete: Material) -> void:
	# Street lamps: sodium orange, one flickering badly
	var lamp_spots := [Vector3(-6, 0, -9.5), Vector3(8, 0, -9.5), Vector3(-16, 0, -36), Vector3(3, 0, -36), Vector3(18, 0, -22), Vector3(-13, 0, -24), Vector3(4, 0, -26)]
	for i in lamp_spots.size():
		var p: Vector3 = lamp_spots[i]
		var pole_m := _w.mat("metal_lamp", Color(0.16, 0.17, 0.18), 0.5, 0.7)
		_w.cyl(out, 0.2, 0.5, p + Vector3(0, 0.25, 0), pole_m)
		_w.cyl(out, 0.08, 6.0, p + Vector3(0, 3, 0), pole_m, true, 0.06)
		var arm := _w.cyl(out, 0.045, 1.3, p + Vector3(0.55, 6.05, 0), pole_m)
		arm.rotation_degrees.z = 80
		_w.box(out, Vector3(0.7, 0.14, 0.34), p + Vector3(1.05, 6.08, 0), pole_m)
		_w.box(out, Vector3(0.56, 0.04, 0.26), p + Vector3(1.05, 5.99, 0), _w.emissive(Color(1.0, 0.62, 0.28), 6.0))
		var l := SpotLight3D.new()
		l.set_script(World.FlickerSpot)
		l.position = p + Vector3(1.05, 5.9, 0)
		l.rotation_degrees.x = -90
		l.light_color = Color(1.0, 0.6, 0.28)
		l.light_energy = 4.0
		l.base_energy = 4.0
		l.spot_range = 14.0
		l.spot_angle = 68.0
		l.spot_angle_attenuation = 0.6
		l.spot_attenuation = 0.7
		l.shadow_bias = 0.08
		l.flicker_chance = 0.25 if i == 1 else 0.01
		out.add_child(l)
		_w._shadow_lights.append(l)
		_w._props_lamp_fx.append(p + Vector3(1.05, 5.95, 0))
	# Dumpster with scrap
	var d := Vector3(-18, 0, -28)
	_w.box(out, Vector3(2.0, 1.3, 1.2), d + Vector3(0, 0.65, 0), _w.mat("dumpster", Color(0.15, 0.35, 0.2), 0.7, 0.3), true)
	for i in 4:
		var rod := _w.cyl(out, 0.025, 1.6, d + Vector3(-0.6 + i * 0.35, 1.4, 0), metal_m)
		rod.rotation_degrees.z = 70 + i * 6
	_w.add_interactable("dumpster", "Dumpster", d + Vector3(1.8, 0, 0), 1.9)
	# Rubble piles to search
	var rubble := [["rubble_1", Vector3(-3, 0, -28)], ["rubble_2", Vector3(16, 0, -38)], ["rubble_3", Vector3(-19, 0, -14)]]
	for r in rubble:
		var p: Vector3 = r[1]
		for i in 5:
			var b := _w.box(out, Vector3(randf_range(0.4, 0.9), randf_range(0.2, 0.5), randf_range(0.4, 0.9)), p + Vector3(randf_range(-0.6, 0.6), 0.15, randf_range(-0.6, 0.6)), concrete, i == 0, randf() * PI)
			b.rotation_degrees.x = randf_range(-15, 15)
		_w.add_interactable(r[0], "Rubble pile", p + Vector3(0, 0, 1.2), 1.7)
	# Fallen power line sparking: "occasional electrical failures"
	var pole := Vector3(12, 0, -10.5)
	_w.cyl(out, 0.15, 8.0, pole + Vector3(0, 4, 0), _w.mat("pole", Color(0.3, 0.22, 0.15), 0.9), true)
	_w.box(out, Vector3(1.6, 0.1, 0.1), pole + Vector3(0, 7.5, 0), _w.mat("pole", Color(0.3, 0.22, 0.15), 0.9))
	var wire := _w.cyl(out, 0.02, 8.0, pole + Vector3(-2.5, 4.0, -1.5), dark_m)
	wire.rotation_degrees = Vector3(20, 0, 55)
	_w._spark = CPUParticles3D.new()
	_w._spark.position = pole + Vector3(-5.6, 0.2, -2.6)
	_w._spark.emitting = false
	_w._spark.one_shot = true
	_w._spark.amount = 30
	_w._spark.lifetime = 0.5
	_w._spark.explosiveness = 0.9
	_w._spark.direction = Vector3(0, 1, 0)
	_w._spark.spread = 70
	_w._spark.initial_velocity_min = 2.0
	_w._spark.initial_velocity_max = 4.5
	_w._spark.gravity = Vector3(0, -9.8, 0)
	_w._spark.scale_amount_min = 0.03
	_w._spark.scale_amount_max = 0.06
	var sq := QuadMesh.new()
	sq.size = Vector2(1, 1)
	var spark_m := StandardMaterial3D.new()
	spark_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_m.albedo_color = Color(1.0, 0.85, 0.4)
	spark_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = spark_m
	_w._spark.mesh = sq
	out.add_child(_w._spark)
	_w._spark_light = _w.omni(out, _w._spark.position + Vector3(0, 0.5, 0), Color(0.6, 0.8, 1.0), 0.0, 6.0)
	_w._spark_light.visible = false
	# Burn barrel: someone was here recently. Warm light for the street.
	var barrel := Vector3(-3.5, 0, -12.5)
	_w.cyl(out, 0.32, 0.9, barrel + Vector3(0, 0.45, 0), _w.mat("barrel", Color(0.3, 0.18, 0.12), 0.8, 0.4), true)
	var fire := CPUParticles3D.new()
	fire.position = barrel + Vector3(0, 0.95, 0)
	fire.amount = 24
	fire.lifetime = 0.7
	fire.direction = Vector3.UP
	fire.spread = 15
	fire.initial_velocity_min = 0.8
	fire.initial_velocity_max = 1.6
	fire.gravity = Vector3(0, 0.5, 0)
	fire.scale_amount_min = 0.15
	fire.scale_amount_max = 0.3
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.18
	var fq := QuadMesh.new()
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.vertex_color_use_as_albedo = true
	fq.material = fm
	fire.mesh = fq
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.3, 0.9))
	grad.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	fire.color_ramp = grad
	out.add_child(fire)
	_w.omni(out, barrel + Vector3(0, 1.4, 0), Color(1.0, 0.5, 0.18), 2.6, 7.0, World.FlickerLight).flicker_chance = 0.3
	# Abandoned cart, cones, scattered paper
	_w.box(out, Vector3(0.6, 0.6, 0.9), Vector3(-1.5, 0.5, -17), metal_m, true, 0.5)
	for c in [Vector3(1.0, 0, -26), Vector3(2.0, 0, -26.5), Vector3(-12, 0, -9)]:
		_w.cyl(out, 0.22, 0.6, c + Vector3(0, 0.3, 0), _w.mat("cone", Color(1.0, 0.45, 0.1), 0.6), false, 0.03)
	# Bus stop with dead emergency poster
	_w.box(out, Vector3(3.0, 0.08, 1.2), Vector3(-16, 2.5, -9.5), dark_m)
	_w.box(out, Vector3(0.05, 1.6, 1.0), Vector3(-17.4, 1.3, -9.5), _w.mat("poster", Color(0.85, 0.8, 0.7), 0.9))
	_w.label3d(out, "STAY TUNED\nEMERGENCY\n91.5 FM", Vector3(-17.35, 1.4, -9.5), Color(0.6, 0.1, 0.1), 22, PI / 2, false)
