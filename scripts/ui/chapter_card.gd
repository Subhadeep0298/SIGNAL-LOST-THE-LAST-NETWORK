## Full-screen chapter title / completion card.
class_name ChapterCard
extends Control

signal done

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
	v.custom_minimum_size = Vector2(minf(820.0, get_viewport_rect().size.x - 80.0) if is_inside_tree() else 820.0, 0)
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

func _finish() -> void:
	if is_queued_for_deletion():
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		done.emit()
		queue_free())
