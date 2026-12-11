## Source builders for electronics components, at real size, in the same
## palette style. Used on the bench breadboard and exported as GLBs to
## assets/models/components/ for future close-up bench views and icons.
## Real sizes are tiny; `display_scale` in the manifest enlarges loose parts.
class_name ComponentModels
extends RefCounted

const LEAD := Color(0.72, 0.72, 0.74)

static func ids() -> Array:
	return ["resistor", "ceramic_cap", "electrolytic_cap", "led_red", "diode", "transistor_npn", "battery_9v", "toggle_switch", "tuning_coil", "variable_cap", "speaker", "telescopic_antenna"]

static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var k := MeshKit.new()
	add_to(k, id, Vector3.ZERO, 0.0)
	root.add_child(k.instance("Mesh"))
	return root

## Adds component `id` to an existing kit at `pos`, rotated `yaw` degrees.
static func add_to(k: MeshKit, id: String, pos: Vector3, yaw: float) -> void:
	var r := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0))
	var P := func(v: Vector3) -> Vector3: return pos + r * v
	var R := func(rot: Vector3) -> Vector3: return rot + Vector3(0, yaw, 0)
	match id:
		"resistor":
			k.cyl(0.0025, 0.012, P.call(Vector3(0, 0.004, 0)), Color(0.85, 0.75, 0.55), R.call(Vector3(0, 0, 90)), 8)
			for i in 4:
				var c: Color = [Color(0.55, 0.3, 0.1), Color(0.1, 0.1, 0.1), Color(0.85, 0.2, 0.1), Color(0.85, 0.7, 0.2)][i]
				k.cyl(0.0027, 0.0012, P.call(Vector3(-0.0035 + i * 0.0025, 0.004, 0)), c, R.call(Vector3(0, 0, 90)), 8)
			k.cyl(0.0004, 0.028, P.call(Vector3(0, 0.004, 0)), LEAD, R.call(Vector3(0, 0, 90)), 4)
		"ceramic_cap":
			k.cyl(0.0035, 0.002, P.call(Vector3(0, 0.008, 0)), Color(0.85, 0.55, 0.15), R.call(Vector3(90, 0, 0)), 10)
			for sx in [-1.0, 1.0]:
				k.cyl(0.0003, 0.008, P.call(Vector3(sx * 0.0015, 0.003, 0)), LEAD, Vector3.ZERO, 4)
		"electrolytic_cap":
			k.cyl(0.004, 0.011, P.call(Vector3(0, 0.0075, 0)), Color(0.1, 0.15, 0.4), Vector3.ZERO, 12)
			k.box(Vector3(0.0015, 0.011, 0.001), P.call(Vector3(0, 0.0075, 0.0038)), Color(0.8, 0.8, 0.85))
			for sx in [-1.0, 1.0]:
				k.cyl(0.0003, 0.004, P.call(Vector3(sx * 0.0015, 0.001, 0)), LEAD, Vector3.ZERO, 4)
		"led_red":
			k.cyl(0.0025, 0.004, P.call(Vector3(0, 0.006, 0)), Color(0.9, 0.12, 0.1), Vector3.ZERO, 10)
			k.sphere(0.0025, P.call(Vector3(0, 0.008, 0)), Color(1.0, 0.2, 0.15), Vector3.ONE, 8)
			for sx in [-1.0, 1.0]:
				k.cyl(0.0003, 0.008, P.call(Vector3(sx * 0.0012, 0.002, 0)), LEAD, Vector3.ZERO, 4)
		"diode":
			k.cyl(0.0014, 0.0045, P.call(Vector3(0, 0.003, 0)), Color(0.75, 0.3, 0.2), R.call(Vector3(0, 0, 90)), 8)
			k.cyl(0.0015, 0.0008, P.call(Vector3(0.0015, 0.003, 0)), Color(0.1, 0.1, 0.1), R.call(Vector3(0, 0, 90)), 8)
			k.cyl(0.0003, 0.02, P.call(Vector3(0, 0.003, 0)), LEAD, R.call(Vector3(0, 0, 90)), 4)
		"transistor_npn":
			k.cyl(0.0025, 0.005, P.call(Vector3(0, 0.008, 0)), Color(0.08, 0.08, 0.08), Vector3.ZERO, 10)
			k.box(Vector3(0.005, 0.005, 0.001), P.call(Vector3(0, 0.008, 0.0012)), Color(0.08, 0.08, 0.08))
			for i in 3:
				k.cyl(0.0003, 0.006, P.call(Vector3(-0.0013 + i * 0.0013, 0.003, 0)), LEAD, Vector3.ZERO, 4)
		"battery_9v":
			k.box(Vector3(0.026, 0.048, 0.017), P.call(Vector3(0, 0.024, 0)), Color(0.15, 0.15, 0.17))
			k.box(Vector3(0.0262, 0.02, 0.0172), P.call(Vector3(0, 0.035, 0)), Color(0.85, 0.65, 0.1))
			k.cyl(0.003, 0.003, P.call(Vector3(-0.006, 0.0495, 0)), LEAD, Vector3.ZERO, 6)
			k.cyl(0.0035, 0.003, P.call(Vector3(0.006, 0.0495, 0)), LEAD, Vector3.ZERO, 6)
		"toggle_switch":
			k.box(Vector3(0.012, 0.009, 0.008), P.call(Vector3(0, 0.0045, 0)), Color(0.1, 0.1, 0.1))
			k.cyl(0.003, 0.004, P.call(Vector3(0, 0.011, 0)), LEAD, Vector3.ZERO, 8)
			k.cyl(0.0008, 0.009, P.call(Vector3(0.0015, 0.016, 0)), LEAD, R.call(Vector3(0, 0, -20)), 6)
		"tuning_coil":
			k.cyl(0.0035, 0.014, P.call(Vector3(0, 0.0035, 0)), Color(0.9, 0.88, 0.8), R.call(Vector3(0, 0, 90)), 8)
			for i in 6:
				k.cyl(0.0039, 0.0012, P.call(Vector3(-0.005 + i * 0.002, 0.0035, 0)), Color(0.75, 0.42, 0.2), R.call(Vector3(0, 0, 90)), 8)
		"variable_cap":
			k.box(Vector3(0.012, 0.012, 0.012), P.call(Vector3(0, 0.006, 0)), Color(0.85, 0.85, 0.82))
			k.cyl(0.003, 0.006, P.call(Vector3(0, 0.015, 0)), Color(0.15, 0.15, 0.15), Vector3.ZERO, 8)
		"speaker":
			k.cyl(0.014, 0.006, P.call(Vector3(0, 0.003, 0)), Color(0.12, 0.12, 0.12), Vector3.ZERO, 14)
			k.cyl(0.011, 0.002, P.call(Vector3(0, 0.0065, 0)), Color(0.3, 0.28, 0.25), Vector3.ZERO, 14, 0.006)
			k.cyl(0.006, 0.004, P.call(Vector3(0, -0.001, 0)), Color(0.5, 0.5, 0.52), Vector3.ZERO, 10)
		"telescopic_antenna":
			k.cyl(0.003, 0.05, P.call(Vector3(0, 0.025, 0)), LEAD, Vector3.ZERO, 6)
			k.cyl(0.002, 0.05, P.call(Vector3(0, 0.07, 0)), LEAD, Vector3.ZERO, 6)
			k.cyl(0.0012, 0.05, P.call(Vector3(0, 0.115, 0)), LEAD, Vector3.ZERO, 6)
			k.sphere(0.0022, P.call(Vector3(0, 0.141, 0)), LEAD, Vector3.ONE, 6)
		_:
			push_error("ComponentModels: unknown id " + id)
