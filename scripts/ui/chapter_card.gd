## Full-screen chapter title / completion card.
class_name ChapterCard
extends Control

signal done

var _finishing := false

func show_card(title: String, subtitle: String, body: String, duration := 0.0) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.03, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var v := UITheme.vbox(16)
	v.custom_minimum_size = Vector2(820, 0)
	c.add_child(v)
	var sub := UITheme.label(subtitle, 20, UITheme.CYAN)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var t := UITheme.label(title, 54, UITheme.ORANGE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := UITheme.label(body, 20, UITheme.TEXT, true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	var btn := UITheme.button("Continue", _finish, 260, true)
	var bc := CenterContainer.new()
	bc.add_child(btn)
	v.add_child(bc)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.8)

	if duration > 0.0:
		get_tree().create_timer(duration).timeout.connect(_finish)

func _unhandled_input(event: InputEvent) -> void:
	if modulate.a > 0.5 and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_finish()

func _finish() -> void:
	# Guard against a double tap (or the timer) finishing the card twice, which
	# used to start the intro dialogue and save the game twice.
	if _finishing or is_queued_for_deletion():
		return
	_finishing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		done.emit()
		queue_free())
