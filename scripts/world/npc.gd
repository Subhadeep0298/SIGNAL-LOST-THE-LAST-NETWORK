## A survivor standing in the world: model, talk prompt, name tag and the odd
## spoken line ("bark") when the player walks past. Turns to face the player.
class_name Npc
extends Node3D

var npc_id := ""
var model: NpcModel
var interactable: Interactable
var tag: Label3D
var bubble: Label3D
var _base_yaw := 0.0
var _bubble_t := 0.0
var _bark_cd := 0.0
var _player: Node3D

func setup(id: String, yaw: float) -> void:
	npc_id = id
	_base_yaw = yaw

func _ready() -> void:
	var ch: CharacterData = Data.character(npc_id)
	model = NpcModel.new(ch.look if ch else {})
	model.rotation.y = _base_yaw
	add_child(model)
	# A solid core so the player can't walk through people.
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.3
	cyl.height = 1.8
	shape.shape = cyl
	shape.position.y = 0.9
	body.add_child(shape)
	add_child(body)
	interactable = Interactable.new()
	interactable.id = "npc_" + npc_id
	interactable.prompt = "Talk to %s" % (ch.display_name if ch else npc_id)
	interactable.radius = 1.8
	add_child(interactable)
	tag = _label(ch.display_name if ch else npc_id, 2.35, 26, ch.color if ch else Color.WHITE)
	tag.visible = false
	bubble = _label("", 2.8, 30, Color(0.95, 0.95, 0.9))
	bubble.visible = false
	_bark_cd = randf_range(2.0, 6.0)

func _label(text: String, y: float, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.width = 420
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector3(0, y, 0)
	add_child(l)
	return l

func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			model.animate(0.0, false, delta)
			return
	var to := _player.global_position - global_position
	to.y = 0
	var d := to.length()
	var yaw := _base_yaw
	if d < 5.0 and d > 0.05:
		yaw = atan2(-to.x, -to.z)
	model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(delta * 4.0, 1.0))
	model.animate(0.0, false, delta)
	tag.visible = d < 7.0
	if _bubble_t > 0.0:
		_bubble_t -= delta
		bubble.modulate.a = clampf(_bubble_t, 0.0, 1.0)
		if _bubble_t <= 0.0:
			bubble.visible = false
	_bark_cd -= delta
	if d < 4.5 and _bark_cd <= 0.0 and not DialogueManager.is_active():
		var line := NpcManager.bark(npc_id)
		_bark_cd = randf_range(40.0, 70.0)
		if line != "":
			say(line)

func say(text: String, seconds := 4.5) -> void:
	bubble.text = text
	bubble.visible = true
	bubble.modulate.a = 1.0
	_bubble_t = seconds
