## Anything the player can use in the world. The game controller decides what
## happens via `id`; this node handles the prompt, highlight and quest marker.
class_name Interactable
extends Node3D

@export var id: String = ""
@export var prompt: String = "Use"
@export var radius: float = 1.9

var marker: Node3D
var _t := 0.0
var _marker_on := false

func _ready() -> void:
	add_to_group("interactable")
	marker = Node3D.new()
	var mesh := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.32, 0.4, 0.08)
	mesh.mesh = prism
	mesh.rotation_degrees.z = 180
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.25)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.2)
	mat.emission_energy_multiplier = 2.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	marker.add_child(mesh)
	marker.position = Vector3(0, 2.4, 0)
	marker.visible = false
	add_child(marker)

func is_marked() -> bool:
	return _marker_on

func set_marker(on: bool) -> void:
	_marker_on = on
	marker.visible = on

func _process(delta: float) -> void:
	if _marker_on:
		_t += delta
		marker.position.y = 2.4 + sin(_t * 3.0) * 0.12
		marker.rotation.y += delta * 1.8

## Optional dynamic prompt (set by the game controller).
var prompt_provider: Callable

func get_prompt() -> String:
	if prompt_provider.is_valid():
		return prompt_provider.call()
	return prompt
