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
	model = NpcModel.new(ch.look if ch else {}, npc_id)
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
	tag = _label(ch.display_name if ch else npc_id, 2.05, 24, ch.color if ch else Color.WHITE)
	tag.visible = false
	# Sits above the name on screen, whatever the camera angle.
	bubble = _label("", 2.05, 26, Color(0.95, 0.95, 0.9))
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bubble.offset.y = 24.0
	bubble.visible = false
	_bark_cd = randf_range(2.0, 6.0)

func _label(text: String, y: float, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0014
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	# The same size on screen from any distance, like a caption.
	l.fixed_size = true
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
	if d < 6.5 and d > 0.05:
		yaw = atan2(-to.x, -to.z)
	# Look over first; turn the whole body only for someone close by.
	var bearing := wrapf(yaw - model.rotation.y, -PI, PI)
	model.rig.look_goal = Vector2(clampf(bearing, -1.0, 1.0), 0.0) if d < 6.5 else Vector2.ZERO
	if d < 3.2 or yaw == _base_yaw:
		model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(delta * 3.0, 1.0))
	model.animate(0.0, false, delta)
	tag.visible = d < 5.0
	if _bubble_t > 0.0:
		_bubble_t -= delta
		bubble.modulate.a = clampf(_bubble_t, 0.0, 1.0)
		if _bubble_t <= 0.0:
			bubble.visible = false
	if bubble.visible:
		_keep_on_screen(bubble)
	_bark_cd -= delta
	if d < 4.5 and _bark_cd <= 0.0 and not DialogueManager.is_active():
		var line := NpcManager.bark(npc_id)
		_bark_cd = randf_range(40.0, 70.0)
		if line != "":
			say(line)

## Slides a caption sideways when its owner stands near the screen edge.
func _keep_on_screen(l: Label3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(l.global_position):
		return
	var view := get_viewport().get_visible_rect().size
	# Label pixels per screen pixel for a fixed-size label.
	var px := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / (view.y * l.pixel_size)
	var at := cam.unproject_position(l.global_position).x
	var half := l.get_aabb().size.x / l.pixel_size * 0.5 / px + 12.0
	l.offset.x = (clampf(at, half, maxf(view.x - half, half)) - at) * px

func say(text: String, seconds := 4.5) -> void:
	bubble.text = text
	bubble.visible = true
	bubble.modulate.a = 1.0
	_bubble_t = seconds
