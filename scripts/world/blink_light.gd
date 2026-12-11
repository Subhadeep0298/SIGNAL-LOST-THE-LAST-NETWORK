## Aviation-style blinking beacon.
extends OmniLight3D

@export var period: float = 1.6
@export var on_energy: float = 2.0
var _t := 0.0
var mesh_mat: StandardMaterial3D

func _process(delta: float) -> void:
	_t = fmod(_t + delta, period)
	var on := _t < period * 0.35
	visible = on
	light_energy = on_energy
	if mesh_mat:
		mesh_mat.emission_energy_multiplier = 4.0 if on else 0.3
