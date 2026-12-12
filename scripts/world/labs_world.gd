## The lab annex under the workshop: a corridor with four rooms off it. The
## shell is built once; the instruments on each bench are rebuilt whenever a
## room is built or something is installed, so the annex shows your progress.
class_name LabsWorld
extends Node3D

## Far from the street and districts. Kept at positive z so the player never
## counts as "outside" while down here.
const ORIGIN := Vector3(1000, 0, 10)
const SPAWN := Vector3(0, 0.05, 4.6)
const HALF_W := 8.0
const NORTH := -6.5
const SOUTH := 6.5
const WALL_H := 3.2
## Room centres in annex space, and which side their door faces.
const ROOM_POS := {
	"electronics": Vector3(-5.0, 0, -3.4), "rf": Vector3(5.0, 0, -3.4),
	"battery": Vector3(-5.0, 0, 2.6), "manufacturing": Vector3(5.0, 0, 2.6),
}

var kit: World
var interactables: Dictionary = {}
var gear: Node3D
var _lights: Dictionary = {}

func setup(w: World) -> void:
	kit = w
	name = "LabsWorld"
	position = ORIGIN

func _ready() -> void:
	var root := Node3D.new()
	root.name = "Static"
	add_child(root)
	_build_shell(root)
	kit._merge_static(root)
	gear = Node3D.new()
	gear.name = "Gear"
	add_child(gear)
	rebuild_gear()
	EventBus.labs_changed.connect(rebuild_gear)
	EventBus.power_changed.connect(_update_lights)

func _exit_tree() -> void:
	for id in interactables.keys():
		if kit and kit.interactables.get(id) == interactables[id]:
			kit.interactables.erase(id)

func add_interactable(id: String, prompt: String, pos: Vector3, radius := 1.8, parent: Node = null) -> Interactable:
	var it := Interactable.new()
	it.id = id
	it.prompt = prompt
	it.radius = radius
	it.position = pos
	(parent if parent else self).add_child(it)
	interactables[id] = it
	kit.interactables[id] = it
	return it

func _m(key: String, color: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	return kit.mat("lab_" + key, color, rough, metal)

func _build_shell(root: Node3D) -> void:
	var floor_m := _m("floor", Color(0.26, 0.28, 0.3), 0.7)
	var wall_m := _m("wall", Color(0.42, 0.44, 0.45), 0.9)
	var trim_m := _m("trim", Color(0.18, 0.2, 0.22), 0.6, 0.4)
	kit.box(root, Vector3(HALF_W * 2 + 0.6, 0.2, SOUTH - NORTH + 0.6), Vector3(0, -0.1, (SOUTH + NORTH) / 2.0), floor_m, true)
	# Corridor floor stripe.
	kit.box(root, Vector3(3.6, 0.01, SOUTH - NORTH), Vector3(0, 0.005, (SOUTH + NORTH) / 2.0), _m("stripe", Color(0.2, 0.22, 0.25), 0.5))
	# Outer walls.
	kit.wall_block(root, Vector3(-HALF_W - 0.3, 0, NORTH - 0.3), Vector3(HALF_W + 0.3, WALL_H, NORTH), wall_m)
	kit.wall_block(root, Vector3(-HALF_W - 0.3, 0, SOUTH), Vector3(HALF_W + 0.3, WALL_H, SOUTH + 0.3), wall_m)
	kit.wall_block(root, Vector3(-HALF_W - 0.3, 0, NORTH), Vector3(-HALF_W, WALL_H, SOUTH), wall_m)
	kit.wall_block(root, Vector3(HALF_W, 0, NORTH), Vector3(HALF_W + 0.3, WALL_H, SOUTH), wall_m)
	# Partitions: rooms are x 2..8 either side of the corridor, split at z = -0.4.
	for side in [-1.0, 1.0]:
		var x: float = side * 2.0
		# Room walls along the corridor with a 1.6 m door in each room.
		for seg in [[NORTH, -4.2], [-2.6, 1.2], [2.8, SOUTH]]:
			var a := Vector3(x - 0.1, 0, seg[0])
			var b := Vector3(x + 0.1, WALL_H, seg[1])
			kit.wall_block(root, a, b, wall_m)
		kit.wall_block(root, Vector3(minf(x, side * HALF_W), 0, -0.5), Vector3(maxf(x, side * HALF_W), WALL_H, -0.3), wall_m)
		# Door frames.
		for dz in [-3.4, 2.0]:
			kit.box(root, Vector3(0.24, 0.12, 1.7), Vector3(x, WALL_H - 0.5, dz), trim_m)
	# Skirting trim.
	kit.box(root, Vector3(HALF_W * 2, 0.12, 0.05), Vector3(0, 0.06, NORTH + 0.03), trim_m)
	# Ladder up to the workshop, by the south wall.
	var rail := _m("ladder", Color(0.55, 0.55, 0.5), 0.4, 0.8)
	for dx in [-0.35, 0.35]:
		kit.box(root, Vector3(0.06, WALL_H, 0.06), Vector3(dx, WALL_H / 2.0, SOUTH - 0.2), rail)
	for i in 8:
		kit.box(root, Vector3(0.7, 0.04, 0.04), Vector3(0, 0.35 + i * 0.38, SOUTH - 0.2), rail)
	kit.label3d(root, "UP TO WORKSHOP", Vector3(0, 2.7, SOUTH - 0.05), Color(0.45, 0.9, 1.0), 22, PI)
	add_interactable("labs_exit", "Climb up to the workshop", Vector3(0, 0, SOUTH - 0.9), 1.5)
	# Corridor ceiling lamps.
	for z in [-4.0, 0.0, 4.0]:
		kit.box(root, Vector3(0.9, 0.06, 0.2), Vector3(0, WALL_H - 0.05, z), kit.emissive(Color(0.85, 0.92, 1.0), 2.5))
		kit.omni(root, Vector3(0, WALL_H - 0.4, z), Color(0.85, 0.9, 1.0), 0.9, 5.5)
	# Contract board on the corridor wall.
	var b := Vector3(-1.86, 0, 4.2)
	kit.box(root, Vector3(0.05, 1.0, 1.5), b + Vector3(0, 1.8, 0), _m("cboard", Color(0.18, 0.2, 0.22), 0.7))
	for k in 4:
		kit.box(root, Vector3(0.01, 0.38, 0.3), b + Vector3(0.04, 1.65 + (k % 2) * 0.4, -0.45 + (k / 2) * 0.6 + (k % 2) * 0.15), _m("paper", Color(0.88, 0.86, 0.78), 0.9))
	kit.label3d(root, "CONTRACTS", b + Vector3(0.06, 2.45, 0), Color(1.0, 0.75, 0.35), 20, PI / 2)
	add_interactable("contract_board_labs", "Contract board", b + Vector3(1.0, 0, 0), 1.6)
	# Room name plates over the doors.
	for rid in ROOM_POS.keys():
		var rp: Vector3 = ROOM_POS[rid]
		var side := signf(rp.x)
		var r := Labs.room(rid)
		kit.label3d(root, String(r["short"]).to_upper(), Vector3(side * 1.88, WALL_H - 0.3, rp.z + (0.0 if rid in ["electronics", "rf"] else -0.6)), r["color"], 20, -side * PI / 2)

## Benches, instruments and lights for whatever has been built so far.
func rebuild_gear() -> void:
	if gear == null:
		return
	for id in interactables.keys():
		if String(id).begins_with("lab_room_"):
			if kit.interactables.get(id) == interactables[id]:
				kit.interactables.erase(id)
			interactables.erase(id)
	for c in gear.get_children():
		c.queue_free()
	_lights = {}
	for rid in ROOM_POS.keys():
		var rp: Vector3 = ROOM_POS[rid]
		var side := signf(rp.x)
		var r := Labs.room(rid)
		var col: Color = r["color"]
		var door := Vector3(side * 2.9, 0, rp.z + (0.0 if rid in ["electronics", "rf"] else -0.6))
		var built := WorkshopManager.has_lab(rid)
		if not built:
			# An empty room with stacked crates and a build notice.
			for k in 3:
				kit.box(gear, Vector3(0.8, 0.6, 0.7), rp + Vector3(side * 1.2 + k * 0.1, 0.3 + k * 0.6 if k < 2 else 0.3, -1.0 + (1.4 if k == 2 else 0.0)), _m("crate", Color(0.4, 0.3, 0.2)), true)
			kit.label3d(gear, "EMPTY ROOM\n" + String(r["name"]), rp + Vector3(0, 1.6, 0), col.darkened(0.3), 18, -side * PI / 2)
			kit.omni(gear, rp + Vector3(0, 2.6, 0), Color(0.6, 0.65, 0.7), 0.25, 4.0)
			add_interactable("lab_room_" + rid, "Set up the " + String(r["name"]).to_lower(), door, 1.6, gear)
			continue
		# Long bench along the outer wall.
		var bx := side * (HALF_W - 0.55)
		var bench_m := _m("bench_" + rid, Color(0.28, 0.3, 0.32), 0.55, 0.3)
		kit.box(gear, Vector3(0.9, 0.08, 5.0), Vector3(bx, 0.92, rp.z), bench_m, true)
		for dz in [-2.3, 0.0, 2.3]:
			kit.box(gear, Vector3(0.8, 0.9, 0.06), Vector3(bx, 0.45, rp.z + dz), _m("bench_leg", Color(0.2, 0.2, 0.22), 0.5, 0.6), true)
		kit.box(gear, Vector3(0.05, 1.2, 5.0), Vector3(side * (HALF_W - 0.05), 1.6, rp.z), _m("pegboard", Color(0.55, 0.5, 0.4), 0.95))
		kit.box(gear, Vector3(0.04, 0.05, 4.8), Vector3(side * (HALF_W - 0.1), 2.25, rp.z), kit.emissive(col, 1.8))
		var eq := Labs.equipment_in(rid)
		for i in eq.size():
			var eid: String = eq[i]
			var z := rp.z - 2.0 + i * 1.0
			if WorkshopManager.has_equipment(eid):
				_instrument(eid, Vector3(bx, 0.96, z), side, col)
			else:
				kit.box(gear, Vector3(0.5, 0.01, 0.5), Vector3(bx, 0.965, z), _m("slot", Color(0.15, 0.16, 0.18), 0.6))
		var l := kit.omni(gear, rp + Vector3(0, 2.6, 0), col.lerp(Color.WHITE, 0.5), 1.2, 6.0)
		_lights[rid] = l
		add_interactable("lab_room_" + rid, String(r["name"]), Vector3(bx - side * 1.2, 0, rp.z), 2.2, gear)
	_update_lights()

## A small instrument model per equipment id: a case with a lit screen.
func _instrument(eid: String, at: Vector3, side: float, col: Color) -> void:
	var case_m := _m("case_" + eid, Color(0.6, 0.62, 0.6) if hash(eid) % 2 == 0 else Color(0.22, 0.24, 0.27), 0.5, 0.3)
	var screen := kit.emissive(col.lerp(Color(0.4, 1.0, 0.6), 0.4), 1.6)
	var face := -side
	match eid:
		"oscilloscope", "network_analyzer", "rx_test", "energy_monitor", "battery_tester":
			kit.box(gear, Vector3(0.5, 0.32, 0.55), at + Vector3(0, 0.16, 0), case_m)
			kit.box(gear, Vector3(0.02, 0.2, 0.3), at + Vector3(face * 0.26, 0.19, -0.06), screen)
		"solar_array":
			kit.box(gear, Vector3(0.7, 0.04, 0.6), at + Vector3(0, 0.35, 0), _m("solar", Color(0.08, 0.12, 0.3), 0.2, 0.5), false, 0.0).rotation_degrees.z = side * 25
			kit.box(gear, Vector3(0.05, 0.3, 0.05), at + Vector3(0, 0.15, 0), case_m)
		"antenna_range":
			kit.cyl(gear, 0.015, 1.2, at + Vector3(0, 0.6, 0), case_m)
			for k in 4:
				kit.box(gear, Vector3(0.02, 0.02, 0.5 - k * 0.08), at + Vector3(0, 0.6 + k * 0.18, 0), case_m)
		"sorting_bins", "auto_storage":
			for k in 3:
				kit.box(gear, Vector3(0.45, 0.14, 0.25), at + Vector3(0, 0.07 + k * 0.16, 0), _m("bin%d" % k, [Color(0.8, 0.3, 0.2), Color(0.2, 0.5, 0.8), Color(0.9, 0.75, 0.2)][k], 0.6))
		"assembly_line", "pcb_production", "pcb_assembly":
			kit.box(gear, Vector3(0.55, 0.12, 0.7), at + Vector3(0, 0.06, 0), case_m)
			kit.box(gear, Vector3(0.4, 0.02, 0.5), at + Vector3(0, 0.13, 0), _m("pcb", Color(0.1, 0.45, 0.2), 0.5))
			kit.cyl(gear, 0.02, 0.4, at + Vector3(0.15, 0.32, 0.2), case_m)
		_:
			kit.box(gear, Vector3(0.45, 0.24, 0.5), at + Vector3(0, 0.12, 0), case_m)
			kit.box(gear, Vector3(0.02, 0.08, 0.2), at + Vector3(face * 0.23, 0.16, -0.08), screen)
			kit.cyl(gear, 0.035, 0.03, at + Vector3(face * 0.24, 0.1, 0.12), _m("knob", Color(0.85, 0.82, 0.75), 0.5)).rotation_degrees.z = 90

func _update_lights() -> void:
	var on := WorkshopManager.labs_powered()
	for rid in _lights.keys():
		var l: OmniLight3D = _lights[rid]
		if is_instance_valid(l):
			l.light_energy = 1.2 if on else 0.15
