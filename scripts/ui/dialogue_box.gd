## Conversation overlay: speaker, typewriter text, choices; radio styling.
class_name DialogueBox
extends Control

var card: PanelContainer
var speaker_label: Label
var text_label: Label
var hint_label: Label
var choices_box: VBoxContainer
var radio_tag: Label
var _full := ""
var _shown := 0.0
var _line: Dictionary = {}

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _ready() -> void:
	card = UITheme.card(Color(0.02, 0.04, 0.08, 0.95), UITheme.BORDER, 20)
	card.anchor_left = 0.08
	card.anchor_right = 0.92
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_top = -250
	card.offset_bottom = -24
	# Many choices make the box taller: grow upwards so the last ones stay
	# on screen (and within thumb reach on phones).
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	var v := UITheme.vbox(6)
	card.add_child(v)
	var top := UITheme.hbox(12)
	v.add_child(top)
	speaker_label = UITheme.label("", 22, UITheme.ORANGE)
	top.add_child(speaker_label)
	radio_tag = UITheme.label("", 15, UITheme.CYAN)
	top.add_child(radio_tag)
	top.add_child(UITheme.spacer())
	hint_label = UITheme.label("tap to continue", 14, UITheme.DIM)
	top.add_child(hint_label)
	text_label = UITheme.label("", 22, UITheme.TEXT, true)
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(text_label)
	choices_box = UITheme.vbox(8)
	v.add_child(choices_box)
	card.gui_input.connect(_on_input)
	DialogueManager.line_shown.connect(_on_line)
	DialogueManager.finished.connect(func(_id): visible = false)
	DialogueManager.cleared.connect(func(): visible = false)

func _on_line(line: Dictionary, d: DialogueData) -> void:
	visible = true
	_line = line
	var sp: String = line.get("speaker", "")
	var ch: CharacterData = Data.character(sp)
	var name := ""
	var col := UITheme.TEXT
	if sp == "player":
		name = GameState.player_name
		col = UITheme.ORANGE
	elif ch:
		name = ch.display_name
		col = ch.color
	speaker_label.text = name.to_upper()
	speaker_label.add_theme_color_override("font_color", col)
	speaker_label.visible = name != ""
	radio_tag.text = "[RADIO 98.6 MHz]" if d.over_radio and sp != "player" else ""
	_full = String(line.get("text", "")).replace("{player}", GameState.player_name)
	_shown = 0.0
	text_label.text = ""
	text_label.add_theme_color_override("font_color", UITheme.DIM if sp == "narrator" else UITheme.TEXT)
	UITheme.clear(choices_box)
	var choices: Array = line.get("choices", [])
	text_label.visible = _full != "" or choices.is_empty()
	if not choices.is_empty() and _full == "":
		_show_choices()
	hint_label.visible = choices.is_empty()
	hint_label.text = "tap to continue" if Settings.show_touch_controls else "E / Space to continue"
	if d.over_radio and sp != "player":
		AudioManager.play_sfx("radio_static", -14.0, 0.2)
	elif sp == "carrier":
		AudioManager.play_sfx("signal_lock", -8.0)

func _show_choices() -> void:
	UITheme.clear(choices_box)
	var vis := DialogueManager.visible_choices()
	for i in vis.size():
		var key := "%d  " % (i + 1) if not Settings.show_touch_controls else "> "
		var text := String(vis[i]["choice"]["text"])
		if vis[i]["locked"]:
			text += "   (needs %s)" % vis[i]["why"]
		choices_box.add_child(_choice_button(key + text, i, vis[i]["locked"]))

## A reply button whose words wrap onto more lines on narrow screens.
## A Button that wraps its own text measures itself before it knows its
## width and grows into a tall empty box, so the words go in a Label inside
## the button, and the button takes the label's height.
func _choice_button(text: String, i: int, locked: bool) -> Button:
	var b := UITheme.button("", func(): DialogueManager.choose(i), 0)
	b.disabled = locked
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UITheme.label(text, 20, UITheme.DIM if locked else UITheme.TEXT, true)
	l.name = "Words"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 16
	l.offset_right = -16
	l.offset_top = 8
	l.offset_bottom = -8
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	var fit := func():
		var h := l.get_combined_minimum_size().y + 16.0
		b.custom_minimum_size.y = maxf(UITheme.BUTTON_MIN_H, h)
	l.minimum_size_changed.connect(fit)
	b.resized.connect(fit)
	fit.call()
	return b

func _process(delta: float) -> void:
	if not visible:
		return
	if _shown < _full.length():
		_shown = minf(_shown + delta * 55.0 * Settings.text_speed, _full.length())
		text_label.text = _full.substr(0, int(_shown))

func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Number keys pick a reply (1-4).
	if event is InputEventKey and event.pressed and not event.echo and choices_box.get_child_count() > 0:
		var n: int = event.physical_keycode - KEY_1
		if n >= 0 and n < choices_box.get_child_count():
			get_viewport().set_input_as_handled()
			DialogueManager.choose(n)
			return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()

func _advance() -> void:
	if not _line.get("choices", []).is_empty() and _full == "":
		return
	if _shown < _full.length():
		_shown = _full.length()
		text_label.text = _full
		return
	AudioManager.play_sfx("ui_click", -12.0)
	DialogueManager.advance()
