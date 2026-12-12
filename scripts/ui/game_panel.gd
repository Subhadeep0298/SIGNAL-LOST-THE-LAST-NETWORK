## Base for full-screen modal panels: dimmed backdrop, framed window with a
## title bar and a large close button. Subclasses fill `content`.
class_name GamePanel
extends Control

signal closed

var content: VBoxContainer
var title_label: Label
var subtitle_label: Label
var frame: PanelContainer
var args: Dictionary = {}
var panel_margin := 28
## Optional input action that closes this panel again (set by GameUI).
var toggle_action := ""
var _closing := false

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func setup(title: String, subtitle := "") -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, panel_margin)
	add_child(margin)
	frame = PanelContainer.new()
	margin.add_child(frame)
	var outer := UITheme.vbox(10)
	frame.add_child(outer)
	var header := UITheme.hbox(14)
	outer.add_child(header)
	var accent := ColorRect.new()
	accent.color = UITheme.ORANGE
	accent.custom_minimum_size = Vector2(6, 40)
	header.add_child(accent)
	var titles := UITheme.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	title_label = UITheme.label(title.to_upper(), UITheme.TITLE_SIZE, UITheme.TEXT)
	titles.add_child(title_label)
	subtitle_label = UITheme.label(subtitle, 16, UITheme.DIM)
	subtitle_label.visible = subtitle != ""
	titles.add_child(subtitle_label)
	_add_header_extras(header)
	var close := UITheme.button("Close  X", close_panel, 140)
	header.add_child(close)
	var sep := ColorRect.new()
	sep.color = Color(0.3, 0.8, 1.0, 0.25)
	sep.custom_minimum_size = Vector2(0, 2)
	outer.add_child(sep)
	content = UITheme.vbox(12)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(content)
	# Open animation: fade in while the window slides up a little.
	modulate.a = 0.0
	margin.position.y = 18.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.tween_property(margin, "position:y", 0.0, 0.22)
	AudioManager.play_sfx("ui_open", -8.0)

## Override to add buttons next to the title.
func _add_header_extras(_header: HBoxContainer) -> void:
	pass

func close_panel() -> void:
	if _closing:
		return
	_closing = true
	AudioManager.play_sfx("ui_close", -8.0)
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if _closing or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") \
			or (toggle_action != "" and event.is_action_pressed(toggle_action)):
		get_viewport().set_input_as_handled()
		close_panel()
