## The engineer: jacket, cargo trousers, boots, backpack with a field radio.
## Cosmetics come from GameState.cosmetics. The skeleton and walk are HumanRig.
class_name PlayerModel
extends Node3D

const JACKET_COLORS := [Color(0.85, 0.45, 0.15), Color(0.2, 0.45, 0.75), Color(0.25, 0.5, 0.3), Color(0.55, 0.15, 0.2), Color(0.3, 0.3, 0.33)]
const JACKET_NAMES := ["Hi-vis orange", "Field blue", "Olive", "Maroon", "Graphite"]
const SCARF_COLORS := [Color(0.85, 0.8, 0.7), Color(0.2, 0.8, 0.9), Color(0.9, 0.75, 0.2)]

var rig: HumanRig
var jacket_mat: ShaderMaterial
var scarf_mat: ShaderMaterial
var skin_color := Color(0.80, 0.60, 0.47)
var pants_color := Color(0.2, 0.22, 0.25)

func _ready() -> void:
	rig = HumanRig.new()
	add_child(rig)
	_dress()

## Head, hands, trousers and boots, which everyone has.
func _basics(hair_color: Color) -> ShaderMaterial:
	var skin := rig.material(skin_color, 0.62, 0.0, 1.0, 0.18)
	rig.wear("head", skin)
	rig.wear("hands", skin)
	rig.wear("eyes", rig.material(Color.WHITE, 0.12, 0.0, 0.0, 0.0), false)
	rig.wear("pants", rig.material(pants_color, 0.9, 0.12))
	rig.wear("boots", rig.material(Color.WHITE, 0.62))
	var hair := rig.material(hair_color, 0.55, 0.0, 0.0, 0.5)
	rig.wear("brows", hair, false)
	return hair

func _dress() -> void:
	var hair := _basics(Color(0.045, 0.035, 0.03))
	rig.wear("hair_tousled", hair)
	jacket_mat = rig.material(JACKET_COLORS[0], 0.78, 0.10)
	rig.wear("jacket_hivis", jacket_mat)
	scarf_mat = rig.material(SCARF_COLORS[0], 0.95, 0.18)
	rig.wear("scarf", scarf_mat)
	rig.wear("beanie", rig.material(Color(0.13, 0.15, 0.18), 0.95, 0.2))
	var gear := rig.material(Color.WHITE, 0.85, 0.12)
	rig.wear("bag", gear)
	rig.wear("bedroll", gear)
	rig.wear("straps", gear, false)
	rig.wear("radio", rig.material(Color.WHITE, 0.4), false)
	apply_cosmetics()
	EventBus.cosmetics_changed.connect(apply_cosmetics)

func apply_cosmetics() -> void:
	var c := GameState.cosmetics
	jacket_mat.set_shader_parameter("base", _dye(JACKET_COLORS[clampi(int(c.get("jacket", 0)), 0, JACKET_COLORS.size() - 1)]))
	scarf_mat.set_shader_parameter("base", _dye(SCARF_COLORS[clampi(int(c.get("scarf", 0)), 0, SCARF_COLORS.size() - 1)]))
	var hat := bool(c.get("beanie", true))
	rig.parts["beanie"].visible = hat
	rig.parts["hair_tousled"].visible = not hat
	if not rig.parts.has("hair_short"):
		rig.wear("hair_short", rig.parts["hair_tousled"].material_override)
	rig.parts["hair_short"].visible = hat

## Wardrobe swatches are bright for the menu; worn cloth is a little deeper.
static func _dye(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s * 1.02, 1.0), c.v * 0.80)

func animate(speed: float, running: bool, delta: float) -> void:
	rig.animate(speed, running, delta)
