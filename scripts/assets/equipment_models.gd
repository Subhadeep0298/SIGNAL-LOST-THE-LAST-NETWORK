## Source builders for workshop equipment (the "authoring" side of the asset
## pipeline). tools/assets/export_glb.gd turns each into a GLB under
## assets/models/equipment/. All face +X (the bench front), origin at the
## bottom centre, metres. One mesh + the shared palette material each.
class_name EquipmentModels
extends RefCounted

const DARK := Color(0.08, 0.085, 0.09)
const KNOB := Color(0.12, 0.12, 0.13)
const STEEL := Color(0.62, 0.64, 0.66)
const RED := Color(0.8, 0.15, 0.12)
const BLACK := Color(0.03, 0.03, 0.03)

static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var k := MeshKit.new()
	match id:
		"oscilloscope": _oscilloscope(k)
		"bench_psu": _bench_psu(k)
		"multimeter": _multimeter(k)
		"function_generator": _function_generator(k)
		"soldering_station": _soldering_station(k)
		"breadboard": _breadboard(k)
		_:
			push_error("EquipmentModels: unknown id " + id)
			return null
	root.add_child(k.instance("Mesh"))
	return root

static func ids() -> Array:
	return ["oscilloscope", "bench_psu", "multimeter", "function_generator", "soldering_station", "breadboard"]

static func _feet(k: MeshKit, w: float, d: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(0.04, 0.015, 0.04), Vector3(sx * (d * 0.5 - 0.04), 0.0075, sz * (w * 0.5 - 0.04)), BLACK)

## 0.5 deep x 0.35 high x 0.6 wide; screen area left on the front panel.
static func _oscilloscope(k: MeshKit) -> void:
	var body := Color(0.75, 0.75, 0.7)
	_feet(k, 0.6, 0.5)
	k.box(Vector3(0.46, 0.33, 0.58), Vector3(-0.02, 0.18, 0), body)
	k.box(Vector3(0.02, 0.35, 0.6), Vector3(0.22, 0.18, 0), body.darkened(0.15))          # front bezel
	k.box(Vector3(0.012, 0.24, 0.32), Vector3(0.235, 0.2, -0.1), DARK)                       # screen frame
	for i in 3:
		for j in 2:
			k.cyl(0.018, 0.025, Vector3(0.24, 0.27 - j * 0.09, 0.12 + i * 0.06), KNOB, Vector3(0, 0, 90), 8)
	for i in 4:
		k.box(Vector3(0.012, 0.022, 0.035), Vector3(0.237, 0.07, -0.2 + i * 0.05), Color(0.3, 0.32, 0.36))
	for i in 2:
		k.cyl(0.012, 0.03, Vector3(0.24, 0.07, 0.14 + i * 0.07), Color(0.75, 0.6, 0.2), Vector3(0, 0, 90), 8)   # BNC
	k.box(Vector3(0.1, 0.03, 0.3), Vector3(-0.02, 0.36, 0), body.darkened(0.25))               # handle

## 0.45 x 0.25 x 0.4; two knobs and red/black binding posts.
static func _bench_psu(k: MeshKit) -> void:
	var body := Color(0.2, 0.25, 0.3)
	_feet(k, 0.4, 0.45)
	k.box(Vector3(0.43, 0.23, 0.38), Vector3(-0.01, 0.13, 0), body)
	k.box(Vector3(0.015, 0.25, 0.4), Vector3(0.215, 0.13, 0), body.lightened(0.15))
	k.box(Vector3(0.01, 0.06, 0.18), Vector3(0.225, 0.16, 0.0), BLACK)                         # display window (digits are a Label3D in the world)
	for i in 2:
		k.cyl(0.024, 0.03, Vector3(0.235, 0.07, -0.14 + i * 0.07), KNOB, Vector3(0, 0, 90), 10)
	for i in 3:
		var c: Color = [RED, BLACK, Color(0.1, 0.5, 0.2)][i]
		k.cyl(0.011, 0.03, Vector3(0.235, 0.07, 0.06 + i * 0.045), c, Vector3(0, 0, 90), 8)

## Handheld DMM lying flat: 0.18 x 0.06 x 0.3 with a rotary dial and leads.
static func _multimeter(k: MeshKit) -> void:
	var y := Color(0.95, 0.75, 0.1)
	k.box(Vector3(0.18, 0.045, 0.3), Vector3(0, 0.0225, 0), y)
	k.box(Vector3(0.14, 0.012, 0.26), Vector3(0, 0.05, 0), Color(0.18, 0.18, 0.2))           # face
	k.box(Vector3(0.1, 0.004, 0.07), Vector3(0, 0.058, -0.07), Color(0.55, 0.62, 0.5))       # LCD
	k.cyl(0.038, 0.014, Vector3(0, 0.062, 0.04), KNOB, Vector3.ZERO, 12)                      # dial
	k.box(Vector3(0.008, 0.006, 0.05), Vector3(0, 0.07, 0.04), Color(0.9, 0.9, 0.9))
	for i in 2:
		k.cyl(0.007, 0.012, Vector3(-0.03 + i * 0.06, 0.06, 0.11), [RED, BLACK][i], Vector3.ZERO, 8)
	k.cyl(0.004, 0.35, Vector3(0.12, 0.01, 0.1), RED, Vector3(0, 0, 90), 6)                    # test leads
	k.cyl(0.004, 0.32, Vector3(0.12, 0.01, 0.13), BLACK, Vector3(0, 0, 90), 6)

## 0.4 x 0.2 x 0.45, keypad and output.
static func _function_generator(k: MeshKit) -> void:
	var body := Color(0.3, 0.32, 0.36)
	_feet(k, 0.45, 0.4)
	k.box(Vector3(0.38, 0.18, 0.43), Vector3(-0.01, 0.105, 0), body)
	k.box(Vector3(0.012, 0.2, 0.45), Vector3(0.19, 0.105, 0), body.lightened(0.2))
	k.box(Vector3(0.01, 0.05, 0.18), Vector3(0.2, 0.15, -0.1), Color(0.05, 0.1, 0.12))
	for r in 3:
		for c in 3:
			k.box(Vector3(0.01, 0.022, 0.03), Vector3(0.2, 0.07 + r * 0.03, 0.05 + c * 0.04), Color(0.7, 0.72, 0.75))
	k.cyl(0.026, 0.03, Vector3(0.205, 0.07, -0.14), KNOB, Vector3(0, 0, 90), 10)

## 0.25 x 0.15 x 0.2 base, iron in a coil holder, sponge tray.
static func _soldering_station(k: MeshKit) -> void:
	var body := Color(0.15, 0.4, 0.75)
	k.box(Vector3(0.22, 0.12, 0.18), Vector3(0, 0.06, -0.06), body)
	k.box(Vector3(0.01, 0.03, 0.08), Vector3(0.112, 0.08, -0.06), Color(0.9, 0.3, 0.15))    # temp display
	k.cyl(0.018, 0.02, Vector3(0.115, 0.04, -0.02), KNOB, Vector3(0, 0, 90), 10)
	k.box(Vector3(0.1, 0.02, 0.1), Vector3(0, 0.01, 0.1), Color(0.25, 0.25, 0.27))           # holder base
	k.box(Vector3(0.06, 0.012, 0.06), Vector3(0.0, 0.024, 0.1), Color(0.85, 0.75, 0.3))      # sponge
	k.cyl(0.02, 0.12, Vector3(0, 0.09, 0.13), STEEL, Vector3(30, 0, 0), 10, 0.03)            # coil
	k.cyl(0.012, 0.16, Vector3(0, 0.12, 0.15), Color(0.1, 0.1, 0.1), Vector3(30, 0, 0), 8)    # iron grip
	k.cyl(0.004, 0.08, Vector3(0, 0.04, 0.2), STEEL, Vector3(30, 0, 0), 6)                    # tip

## 0.5 x 0.03 x 0.8 breadboard with a few parts already plugged in.
static func _breadboard(k: MeshKit) -> void:
	k.box(Vector3(0.5, 0.03, 0.8), Vector3(0, 0.015, 0), Color(0.92, 0.92, 0.88))
	k.box(Vector3(0.02, 0.002, 0.78), Vector3(-0.2, 0.031, 0), Color(0.8, 0.2, 0.15))        # rails
	k.box(Vector3(0.02, 0.002, 0.78), Vector3(0.2, 0.031, 0), Color(0.15, 0.3, 0.8))
	k.box(Vector3(0.04, 0.003, 0.78), Vector3(0, 0.031, 0), Color(0.8, 0.8, 0.76))           # centre channel
	ComponentModels.add_to(k, "resistor", Vector3(-0.08, 0.035, -0.2), 90.0)
	ComponentModels.add_to(k, "resistor", Vector3(0.08, 0.035, 0.05), 90.0)
	ComponentModels.add_to(k, "led_red", Vector3(-0.1, 0.03, 0.15), 0.0)
	ComponentModels.add_to(k, "ceramic_cap", Vector3(0.1, 0.03, -0.1), 0.0)
	ComponentModels.add_to(k, "transistor_npn", Vector3(0.0, 0.03, 0.25), 0.0)
	for i in 5:
		var c: Color = [Color(0.8, 0.15, 0.1), Color(0.1, 0.1, 0.1), Color(0.95, 0.75, 0.1), Color(0.15, 0.55, 0.2), Color(0.2, 0.35, 0.85)][i]
		k.cyl(0.003, 0.12, Vector3(-0.15 + i * 0.07, 0.04, -0.32 + i * 0.05), c, Vector3(90, 30 * i, 0), 5)
