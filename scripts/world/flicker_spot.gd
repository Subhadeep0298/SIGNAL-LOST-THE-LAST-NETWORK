## Spot version of FlickerLight, for street lamps that pool light on the road.
extends SpotLight3D

@export var base_energy: float = 1.0
@export var flicker_chance: float = 0.04
var enabled_state := true
var _t := 0.0

func _process(delta: float) -> void:
	visible = enabled_state  # hidden lights cost nothing on mobile
	if not enabled_state:
		return
	_t -= delta
	if _t <= 0.0:
		if randf() < flicker_chance:
			light_energy = base_energy * randf_range(0.0, 0.4)
			_t = randf_range(0.03, 0.15)
		else:
			light_energy = base_energy * randf_range(0.92, 1.0)
			_t = randf_range(0.05, 0.3)
