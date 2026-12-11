## The workshop interior as a scene component (scenes/world/workshop.tscn).
## Builds the stations procedurally on top of anything authored in the
## scene file, using the shared World helpers (materials, batching-friendly
## primitives, interactables). Power/flag state stays in World.
class_name WorkshopArea
extends Node3D

var _w: World

## Builds the interior. Called by World after this node is added.
func build(world: World) -> void:
	_w = world
	var ws: Node3D = self
	var floor_m := _w.mat("ws_floor", Color(0.22, 0.21, 0.2), 0.85)
	var wall_m := _w.mat("ws_wall", Color(0.3, 0.33, 0.38), 0.9)
	var brick_m := _w.mat("ws_brick", Color(0.36, 0.24, 0.2), 0.95)
	var wood_m := _w.mat("wood", Color(0.42, 0.29, 0.18), 0.7)
	var metal_m := _w.mat("metal", Color(0.45, 0.48, 0.52), 0.45, 0.6)
	var dark_m := _w.mat("dark", Color(0.08, 0.09, 0.1), 0.6, 0.2)

	# Floor (concrete) with painted safety lines
	_w.box(ws, Vector3(16.4, 0.2, 12.4), Vector3(0, -0.1, 0), floor_m, true)
	_w.box(ws, Vector3(0.08, 0.01, 11.5), Vector3(-4.6, 0.005, 0.3), _w.mat("paint_y", Color(0.8, 0.65, 0.1), 0.7))
	_w.box(ws, Vector3(0.08, 0.01, 11.5), Vector3(3.2, 0.005, 0.3), _w.mat("paint_y", Color(0.8, 0.65, 0.1), 0.7))
	# Walls: west, east, north (with doorway), low south wall so the camera sees in.
	_w.wall_block(ws, Vector3(-8.2, 0, -6.2), Vector3(-7.8, 4.0, 6.2), brick_m)
	_w.wall_block(ws, Vector3(7.8, 0, -6.2), Vector3(8.2, 4.0, 6.2), brick_m)
	_w.wall_block(ws, Vector3(-8.2, 0, -6.2), Vector3(-1.2, 4.0, -5.8), wall_m)
	_w.wall_block(ws, Vector3(1.2, 0, -6.2), Vector3(8.2, 4.0, -5.8), wall_m)
	_w.wall_block(ws, Vector3(-1.2, 3.0, -6.2), Vector3(1.2, 4.0, -5.8), wall_m)
	# Roller shutter, half open
	_w.box(ws, Vector3(2.4, 0.9, 0.12), Vector3(0, 2.55, -6.0), _w.mat("shutter", Color(0.5, 0.52, 0.5), 0.5, 0.5))
	_w.wall_block(ws, Vector3(-8.2, 0, 5.8), Vector3(8.2, 0.9, 6.2), wall_m)
	# Windows in the north wall glowing with the blue street light
	for wx in [-5.5, 4.0]:
		_w.box(ws, Vector3(1.6, 1.0, 0.05), Vector3(wx, 2.4, -5.76), _w.emissive(Color(0.25, 0.45, 0.75), 0.7))
		_w.box(ws, Vector3(1.7, 0.08, 0.15), Vector3(wx, 1.88, -5.72), dark_m)
	# Pipes & cable trays along the walls
	_w.cyl(ws, 0.06, 15.6, Vector3(0, 3.6, -5.6), metal_m).rotation_degrees.z = 90
	_w.cyl(ws, 0.05, 11.6, Vector3(7.55, 3.5, 0), metal_m).rotation_degrees.x = 90
	_w.box(ws, Vector3(0.4, 0.05, 11.0), Vector3(-7.4, 3.3, 0), dark_m)

	# Ceiling lamps (need power)
	for lp in [Vector3(-4.0, 3.4, 0.0), Vector3(3.5, 3.4, 0.5), Vector3(0, 3.4, -3.8)]:
		_w.cyl(ws, 0.25, 0.15, lp + Vector3(0, 0.15, 0), dark_m, false, 0.1)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		bulb.mesh = sm
		var bm := _w.emissive(Color(1.0, 0.8, 0.45), 4.0)
		bulb.material_override = bm
		bulb.position = lp
		ws.add_child(bulb)
		_w._screens.append(bm)
		var l := _w.omni(ws, lp + Vector3(0, -0.3, 0), Color(1.0, 0.78, 0.5), 3.2, 9.0, World.FlickerLight)
		l.flicker_chance = 0.01
		l.shadow_enabled = false
		_w._workshop_lights.append(l)
	# Emergency lamp (battery backed, always on, dim orange)
	_w._emergency_light = _w.omni(ws, Vector3(6.8, 3.0, -4.8), Color(1.0, 0.45, 0.15), 0.9, 6.0, World.FlickerLight)
	_w.box(ws, Vector3(0.3, 0.15, 0.15), Vector3(6.8, 3.2, -5.7), _w.emissive(Color(1.0, 0.4, 0.1), 3.0))

	_build_bench(ws, wood_m, metal_m, dark_m)
	_build_storage(ws, metal_m)
	_build_comm_lab(ws, wood_m, metal_m, dark_m)
	_build_power_station(ws, metal_m, dark_m)
	_build_research(ws, wood_m, dark_m)
	_build_living(ws, wood_m, metal_m, dark_m)

func _build_bench(ws: Node3D, wood_m: Material, metal_m: Material, dark_m: Material) -> void:
	# Electronics bench along the west wall
	var base := Vector3(-7.1, 0, -1.2)
	_w.box(ws, Vector3(1.2, 0.08, 3.6), base + Vector3(0, 0.95, 0), wood_m, true)
	for dz in [-1.65, 1.65]:
		_w.box(ws, Vector3(1.1, 0.92, 0.08), base + Vector3(0, 0.46, dz), metal_m, true)
	# Pegboard with tools
	_w.box(ws, Vector3(0.05, 1.3, 3.4), Vector3(-7.75, 1.9, -1.2), _w.mat("peg", Color(0.55, 0.45, 0.3), 0.9))
	for i in 7:
		_w.box(ws, Vector3(0.04, 0.35 + (i % 3) * 0.1, 0.05), Vector3(-7.7, 2.1, -2.5 + i * 0.42), _w.mat("tool%d" % (i % 3), [Color(0.8, 0.2, 0.15), Color(0.2, 0.4, 0.8), Color(0.9, 0.7, 0.1)][i % 3], 0.5, 0.3))
	# Bench equipment: reusable GLB assets (data/assets/manifest.json) with
	# the original procedural boxes as fallback if an asset file is missing.
	var top := base + Vector3(0, 0.99, 0)
	# Oscilloscope with glowing screen
	if _place_asset(ws, "oscilloscope", top + Vector3(-0.2, 0, -1.1)) == null:
		_w.box(ws, Vector3(0.5, 0.35, 0.6), base + Vector3(-0.2, 1.17, -1.1), _w.mat("scope", Color(0.75, 0.75, 0.7), 0.6))
	var scope_screen := _w.emissive(Color(0.2, 1.0, 0.5), 1.8)
	_w.box(ws, Vector3(0.008, 0.22, 0.3), top + Vector3(0.048, 0.2, -1.2), scope_screen)
	_w._screens.append(scope_screen)
	# Bench power supply with red digits
	if _place_asset(ws, "bench_psu", top + Vector3(-0.2, 0, -0.35)) == null:
		_w.box(ws, Vector3(0.45, 0.25, 0.4), base + Vector3(-0.2, 1.12, -0.35), _w.mat("psu", Color(0.2, 0.25, 0.3), 0.5))
	var psu_digits := _w.label3d(ws, "12.0V", base + Vector3(0.04, 1.15, -0.35), Color(1.0, 0.25, 0.2), 18, PI / 2)
	psu_digits.name = "PsuDigits"
	# Multimeter (yellow), function generator, breadboard, soldering station
	if _place_asset(ws, "multimeter", top + Vector3(0.25, 0, 0.2)) == null:
		_w.box(ws, Vector3(0.18, 0.06, 0.3), base + Vector3(0.25, 1.02, 0.2), _w.mat("dmm", Color(0.95, 0.75, 0.1), 0.6))
	if _place_asset(ws, "function_generator", top + Vector3(-0.25, 0, 0.45)) == null:
		_w.box(ws, Vector3(0.4, 0.2, 0.45), base + Vector3(-0.25, 1.09, 0.45), _w.mat("fgen", Color(0.3, 0.32, 0.36), 0.5))
	if _place_asset(ws, "breadboard", top + Vector3(0.15, 0, 1.1)) == null:
		_w.box(ws, Vector3(0.5, 0.03, 0.8), base + Vector3(0.15, 1.005, 1.1), _w.mat("bboard", Color(0.92, 0.92, 0.88), 0.7))
	if _place_asset(ws, "soldering_station", top + Vector3(-0.2, 0, 1.45)) == null:
		_w.box(ws, Vector3(0.25, 0.15, 0.2), base + Vector3(-0.2, 1.06, 1.45), _w.mat("solder", Color(0.15, 0.4, 0.75), 0.5))
		_w.cyl(ws, 0.015, 0.25, base + Vector3(0.0, 1.12, 1.55), metal_m)
	# Desk lamp
	_w.cyl(ws, 0.02, 0.6, base + Vector3(-0.4, 1.3, 0.8), dark_m)
	var lamp := _w.omni(ws, base + Vector3(0.0, 1.65, 0.0), Color(1.0, 0.85, 0.6), 1.0, 3.5)
	_w._workshop_lights.append(lamp)
	# Stool
	_w.cyl(ws, 0.22, 0.05, base + Vector3(1.2, 0.7, 0), wood_m)
	_w.cyl(ws, 0.04, 0.7, base + Vector3(1.2, 0.35, 0), metal_m)
	_w.add_interactable("electronics_bench", "Electronics bench", base + Vector3(1.0, 0, 0), 2.2)

## Instances a manifest asset under `parent` at `pos`; null if unavailable
## (the caller then builds its procedural fallback).
func _place_asset(parent: Node3D, id: String, pos: Vector3) -> Node3D:
	var n := AssetLibrary.instantiate(id)
	if n == null:
		return null
	n.position = pos
	parent.add_child(n)
	return n

func _build_storage(ws: Node3D, metal_m: Material) -> void:
	var base := Vector3(-7.35, 0, 3.4)
	_w.box(ws, Vector3(0.7, 2.4, 2.2), base + Vector3(0, 1.2, 0), metal_m, true)
	var colors := [Color(0.85, 0.25, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.75, 0.15), Color(0.3, 0.75, 0.4), Color(0.85, 0.85, 0.85)]
	for row in 6:
		for col in 5:
			_w.box(ws, Vector3(0.05, 0.28, 0.36), base + Vector3(0.36, 0.35 + row * 0.35, -0.85 + col * 0.42), _w.mat("drawer%d" % ((row + col) % 5), colors[(row + col) % 5], 0.6))
	_w.label3d(ws, "COMPONENTS", base + Vector3(0.38, 2.5, 0), Color(0.6, 0.9, 1.0), 22, PI / 2)
	_w.add_interactable("component_storage", "Component storage", base + Vector3(1.0, 0, 0), 2.0)

func _build_comm_lab(ws: Node3D, wood_m: Material, metal_m: Material, dark_m: Material) -> void:
	var base := Vector3(4.3, 0, -5.1)
	_w.box(ws, Vector3(3.0, 0.08, 1.0), base + Vector3(0, 0.95, 0), _w.mat("desk", Color(0.25, 0.27, 0.3), 0.6), true)
	for dx in [-1.4, 1.4]:
		_w.box(ws, Vector3(0.08, 0.92, 0.9), base + Vector3(dx, 0.46, 0), metal_m, true)
	# Radio rack: RF transmitter, receiver, spectrum analyzer
	_w.box(ws, Vector3(0.9, 0.9, 0.55), base + Vector3(-0.9, 1.44, -0.1), dark_m)
	for i in 3:
		_w.box(ws, Vector3(0.85, 0.22, 0.03), base + Vector3(-0.9, 1.15 + i * 0.28, 0.19), _w.mat("rack%d" % i, [Color(0.25, 0.25, 0.28), Color(0.3, 0.3, 0.34), Color(0.22, 0.22, 0.25)][i], 0.5, 0.4))
	var spec := _w.emissive(Color(0.2, 0.85, 1.0), 1.6)
	_w.box(ws, Vector3(0.35, 0.15, 0.02), base + Vector3(-1.05, 1.72, 0.2), spec)
	_w._screens.append(spec)
	# The old (burned) radio: wooden case
	_w.box(ws, Vector3(0.6, 0.35, 0.35), base + Vector3(0.05, 1.17, 0.0), wood_m)
	_w.cyl(ws, 0.07, 0.04, base + Vector3(0.18, 1.2, 0.19), _w.mat("knob", Color(0.85, 0.8, 0.7), 0.5)).rotation_degrees.x = 90
	_w.box(ws, Vector3(0.25, 0.12, 0.02), base + Vector3(-0.08, 1.22, 0.18), _w.mat("dial", Color(0.95, 0.8, 0.45), 0.5, 0, Color(1.0, 0.7, 0.3), 0.6))
	# Microphone & headphones
	_w.cyl(ws, 0.03, 0.25, base + Vector3(0.6, 1.12, 0.2), dark_m)
	_w.box(ws, Vector3(0.25, 0.08, 0.2), base + Vector3(0.9, 1.03, 0.25), dark_m)
	# Coax feed line entering through the wall (visible once tower works)
	_w.cyl(ws, 0.025, 3.0, base + Vector3(-1.45, 2.4, -0.3), _w.mat("coax", Color(0.05, 0.05, 0.05), 0.6))
	_w.add_interactable("comm_lab", "Communication lab", base + Vector3(-0.3, 0, 1.1), 1.8)

	# Network monitoring console (separate station)
	var nbase := Vector3(6.9, 0, -3.3)
	_w.box(ws, Vector3(1.0, 0.08, 1.6), nbase + Vector3(0, 0.95, 0), _w.mat("desk", Color(0.25, 0.27, 0.3), 0.6), true)
	_w.box(ws, Vector3(0.9, 0.92, 0.08), nbase + Vector3(0, 0.46, 0.72), metal_m, true)
	_w.box(ws, Vector3(0.9, 0.92, 0.08), nbase + Vector3(0, 0.46, -0.72), metal_m, true)
	_w.box(ws, Vector3(0.08, 0.6, 0.9), nbase + Vector3(0.35, 1.35, 0), dark_m)
	var mon := _w.emissive(Color(0.2, 0.7, 1.0), 1.5)
	_w.box(ws, Vector3(0.02, 0.5, 0.8), nbase + Vector3(0.3, 1.35, 0), mon)
	_w._screens.append(mon)
	_w.label3d(ws, "NET", nbase + Vector3(0.28, 1.35, 0), Color(0.6, 1.0, 1.0), 40, -PI / 2)
	var screen_light := _w.omni(ws, nbase + Vector3(-0.4, 1.4, 0), Color(0.3, 0.7, 1.0), 0.8, 3.0)
	_w._workshop_lights.append(screen_light)
	_w.add_interactable("network_console", "Network console", nbase + Vector3(-0.9, 0, 0), 1.7)

func _build_power_station(ws: Node3D, metal_m: Material, dark_m: Material) -> void:
	var base := Vector3(7.3, 0, 1.6)
	# Battery rack
	_w.box(ws, Vector3(0.8, 1.6, 2.0), base + Vector3(0, 0.8, 0), metal_m, true)
	for row in 3:
		for col in 3:
			_w.box(ws, Vector3(0.6, 0.35, 0.5), base + Vector3(-0.05, 0.3 + row * 0.5, -0.6 + col * 0.6), _w.mat("battery", Color(0.15, 0.17, 0.2), 0.5))
	# Inverter + breaker panel with status LEDs
	_w.box(ws, Vector3(0.25, 0.9, 0.7), base + Vector3(0.25, 2.3, -0.4), _w.mat("inverter", Color(0.75, 0.75, 0.72), 0.5))
	_w.box(ws, Vector3(0.15, 0.7, 0.5), base + Vector3(0.3, 2.2, 0.5), dark_m)
	for i in 4:
		var led := _w.emissive(Color(1, 0.2, 0.15), 3.0, true)
		_w.box(ws, Vector3(0.03, 0.06, 0.06), base + Vector3(0.12, 2.5 - i * 0.12, -0.4), led)
		_w._power_leds.append(led)
	# Cables up to the roof (solar array)
	for dz in [-0.3, -0.15]:
		_w.cyl(ws, 0.03, 1.6, base + Vector3(0.2, 3.2, dz), _w.mat("cable_red", Color(0.6, 0.1, 0.1), 0.6))
	_w.label3d(ws, "POWER", base + Vector3(-0.42, 2.9, 0), Color(1.0, 0.75, 0.3), 26, -PI / 2)
	_w.add_interactable("power_station", "Power station", base + Vector3(-1.1, 0, 0), 2.0)

func _build_research(ws: Node3D, wood_m: Material, dark_m: Material) -> void:
	var base := Vector3(-4.3, 0, -5.0)
	_w.box(ws, Vector3(2.4, 0.08, 1.0), base + Vector3(0, 0.95, 0), wood_m, true)
	for dx in [-1.1, 1.1]:
		_w.box(ws, Vector3(0.08, 0.92, 0.9), base + Vector3(dx, 0.46, 0), wood_m, true)
	# Papers, blueprints, laptop
	for i in 5:
		_w.box(ws, Vector3(0.3, 0.005, 0.4), base + Vector3(-0.8 + i * 0.2, 1.0 + i * 0.002, 0.1 + (i % 2) * 0.1), _w.mat("paper", Color(0.9, 0.9, 0.85), 0.9), false, randf_range(-0.4, 0.4))
	_w.box(ws, Vector3(0.5, 0.02, 0.35), base + Vector3(0.6, 1.0, 0.1), dark_m)
	var lap := _w.emissive(Color(0.55, 0.8, 1.0), 1.4)
	_w.box(ws, Vector3(0.5, 0.33, 0.02), base + Vector3(0.6, 1.17, -0.08), lap)
	_w._screens.append(lap)
	# Corkboard with the blueprint and red string
	_w.box(ws, Vector3(2.0, 1.1, 0.05), base + Vector3(0, 2.2, -0.75), _w.mat("cork", Color(0.6, 0.45, 0.28), 0.95))
	_w.label3d(ws, "03:12 ?", base + Vector3(-0.5, 2.4, -0.71), Color(0.9, 0.15, 0.1), 40, 0, false)
	_w.label3d(ws, "ALL BANDS\nSAME TIME", base + Vector3(0.45, 2.1, -0.71), Color(0.12, 0.12, 0.15), 22, 0, false)
	_w.box(ws, Vector3(0.5, 0.35, 0.01), base + Vector3(0.5, 2.5, -0.72), _w.mat("blueprint", Color(0.15, 0.3, 0.6), 0.9))
	_w.add_interactable("research_station", "Research station", base + Vector3(0, 0, 1.2), 1.9)

func _build_living(ws: Node3D, wood_m: Material, metal_m: Material, dark_m: Material) -> void:
	# Cot
	var cot := Vector3(5.0, 0, 4.7)
	_w.box(ws, Vector3(2.0, 0.4, 0.9), cot + Vector3(0, 0.25, 0), metal_m, true)
	_w.box(ws, Vector3(1.9, 0.12, 0.85), cot + Vector3(0, 0.5, 0), _w.mat("blanket", Color(0.2, 0.35, 0.3), 0.95))
	_w.box(ws, Vector3(0.4, 0.12, 0.6), cot + Vector3(-0.7, 0.62, 0), _w.mat("pillow", Color(0.75, 0.75, 0.7), 0.95))
	_w.add_interactable("cot", "Cot (rest & save)", cot + Vector3(0, 0, -1.0), 1.6)
	# Locker / wardrobe
	_w.box(ws, Vector3(0.6, 2.0, 0.9), Vector3(7.4, 1.0, 4.9), _w.mat("locker", Color(0.3, 0.45, 0.4), 0.5, 0.4), true)
	_w.box(ws, Vector3(0.02, 1.6, 0.02), Vector3(7.09, 1.1, 4.9), dark_m)
	_w.add_interactable("locker", "Locker (outfit)", Vector3(6.4, 0, 4.4), 1.4)
	# Supply shelf
	var sup := Vector3(-2.6, 0, 5.4)
	_w.box(ws, Vector3(2.0, 1.4, 0.5), sup + Vector3(0, 0.7, 0), wood_m, true)
	for i in 6:
		_w.cyl(ws, 0.07, 0.16, sup + Vector3(-0.8 + i * 0.3, 1.48, 0), _w.mat("can", Color(0.75, 0.5, 0.2), 0.4, 0.5))
	for i in 4:
		_w.cyl(ws, 0.06, 0.3, sup + Vector3(-0.6 + i * 0.4, 0.85, 0), _w.mat("bottle", Color(0.4, 0.65, 0.95), 0.2))
	_w.add_interactable("supply_shelf", "Supply shelf", sup + Vector3(0, 0, -1.0), 1.6)
	# Crates and clutter
	_w.box(ws, Vector3(0.8, 0.6, 0.8), Vector3(1.8, 0.3, 4.9), _w.mat("crate", Color(0.45, 0.35, 0.22), 0.9), true)
	_w.box(ws, Vector3(0.6, 0.45, 0.6), Vector3(1.9, 0.82, 4.85), _w.mat("crate", Color(0.45, 0.35, 0.22), 0.9), true, 0.3)
	_w.box(ws, Vector3(0.9, 0.5, 0.6), Vector3(-6.8, 0.25, -4.9), _w.mat("crate2", Color(0.3, 0.35, 0.25), 0.9), true)
	# Generator (dead), a fan, cable on floor
	_w.box(ws, Vector3(1.0, 0.7, 0.6), Vector3(-0.5, 0.35, 4.9), _w.mat("gen", Color(0.7, 0.2, 0.12), 0.6, 0.3), true)
	for i in 6:
		_w.cyl(ws, 0.025, 0.9, Vector3(-1.5 + i * 0.75, 0.03, 1.8 + sin(i) * 0.4), _w.mat("coax", Color(0.05, 0.05, 0.05), 0.6)).rotation_degrees = Vector3(0, i * 25, 90)
	# Workshop toolkit drawer (bench drawer contains the toolkit)
	_w.add_interactable("bench_drawer", "Bench drawer", Vector3(-6.0, 0, 1.4), 1.2)
	_w.box(ws, Vector3(0.6, 0.6, 0.8), Vector3(-7.1, 0.35, 1.3), _w.mat("drawer_unit", Color(0.55, 0.2, 0.15), 0.6, 0.3), true)

# ---------------------------------------------------------------- outside
