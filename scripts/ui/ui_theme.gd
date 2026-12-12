## Design system: colours, sizes and the shared Theme for every screen.
class_name UITheme
extends RefCounted

const BG := Color(0.03, 0.05, 0.09)
const PANEL := Color(0.055, 0.08, 0.13, 0.96)
const PANEL_LIGHT := Color(0.09, 0.13, 0.2, 1.0)
const BORDER := Color(0.3, 0.8, 1.0, 0.45)
const CYAN := Color(0.35, 0.9, 1.0)
const ORANGE := Color(1.0, 0.62, 0.22)
const YELLOW := Color(1.0, 0.85, 0.35)
const TEXT := Color(0.88, 0.93, 1.0)
const DIM := Color(0.55, 0.64, 0.76)
const GOOD := Color(0.4, 0.95, 0.55)
const WARN := Color(1.0, 0.78, 0.25)
const BAD := Color(1.0, 0.38, 0.32)
const FONT_SIZE := 20
const TITLE_SIZE := 30
const BUTTON_MIN_H := 56

static var _theme: Theme
static var _display: Font
static var _display_semi: Font

## Rajdhani (SIL Open Font License, assets/fonts): titles and buttons.
static func display_font(semi := false) -> Font:
	if _display == null:
		_display = load("res://assets/fonts/Rajdhani-Bold.ttf")
		_display_semi = load("res://assets/fonts/Rajdhani-SemiBold.ttf")
	return _display_semi if semi else _display

static func sb(bg: Color, border := Color(0, 0, 0, 0), radius := 10, border_w := 0, margin := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.6
	s.content_margin_bottom = margin * 0.6
	s.anti_aliasing = true
	return s

static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	t.set_color("font_color", "Label", TEXT)
	# Buttons
	t.set_stylebox("normal", "Button", sb(Color(0.1, 0.16, 0.25), BORDER, 10, 1, 16))
	t.set_stylebox("hover", "Button", _glow(sb(Color(0.13, 0.22, 0.34), CYAN, 10, 2, 16), CYAN))
	t.set_stylebox("pressed", "Button", sb(Color(0.2, 0.32, 0.45), CYAN, 10, 2, 16))
	t.set_stylebox("disabled", "Button", sb(Color(0.07, 0.09, 0.13), Color(0.3, 0.35, 0.45, 0.4), 10, 1, 16))
	t.set_stylebox("focus", "Button", sb(Color(0, 0, 0, 0), Color(1.0, 0.62, 0.22, 0.8), 10, 2, 16))
	t.set_font("font", "Button", display_font(true))
	t.set_font_size("font_size", "Button", 24)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.58))
	t.set_constant("h_separation", "Button", 8)
	# Panels
	t.set_stylebox("panel", "PanelContainer", _lifted(sb(PANEL, BORDER, 14, 1, 18)))
	t.set_stylebox("panel", "Panel", _lifted(sb(PANEL, BORDER, 14, 1, 18)))
	# Progress bars
	t.set_stylebox("background", "ProgressBar", sb(Color(0.1, 0.12, 0.18), Color(0, 0, 0, 0), 6, 0, 0))
	t.set_stylebox("fill", "ProgressBar", sb(CYAN, Color(0, 0, 0, 0), 6, 0, 0))
	t.set_constant("outline_size", "ProgressBar", 0)
	t.set_font_size("font_size", "ProgressBar", 14)
	# Sliders
	var grabber_area := sb(CYAN, Color(0, 0, 0, 0), 4, 0, 0)
	t.set_stylebox("slider", "HSlider", sb(Color(0.15, 0.2, 0.3), Color(0, 0, 0, 0), 4, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", grabber_area)
	t.set_stylebox("grabber_area_highlight", "HSlider", grabber_area)
	t.set_icon("grabber", "HSlider", _circle_tex(28, ORANGE))
	t.set_icon("grabber_highlight", "HSlider", _circle_tex(32, YELLOW))
	# Line edit
	t.set_stylebox("normal", "LineEdit", sb(Color(0.08, 0.11, 0.18), BORDER, 8, 1, 12))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.08, 0.11, 0.18), CYAN, 8, 2, 12))
	t.set_color("font_color", "LineEdit", TEXT)
	# Scroll
	t.set_stylebox("scroll", "VScrollBar", sb(Color(0.08, 0.1, 0.16), Color(0, 0, 0, 0), 6, 0, 2))
	t.set_stylebox("grabber", "VScrollBar", sb(Color(0.3, 0.5, 0.7), Color(0, 0, 0, 0), 6, 0, 6))
	t.set_stylebox("grabber_highlight", "VScrollBar", sb(CYAN, Color(0, 0, 0, 0), 6, 0, 6))
	t.set_stylebox("grabber_pressed", "VScrollBar", sb(CYAN, Color(0, 0, 0, 0), 6, 0, 6))
	# Tabs
	t.set_stylebox("tab_selected", "TabContainer", sb(Color(0.12, 0.2, 0.3), CYAN, 8, 1, 16))
	t.set_stylebox("tab_unselected", "TabContainer", sb(Color(0.06, 0.09, 0.14), Color(0, 0, 0, 0), 8, 0, 16))
	t.set_stylebox("tab_hovered", "TabContainer", sb(Color(0.1, 0.16, 0.24), Color(0, 0, 0, 0), 8, 0, 16))
	t.set_stylebox("panel", "TabContainer", sb(Color(0.04, 0.06, 0.1, 0.6), Color(0, 0, 0, 0), 8, 0, 12))
	t.set_color("font_selected_color", "TabContainer", Color.WHITE)
	t.set_color("font_unselected_color", "TabContainer", DIM)
	t.set_font_size("font_size", "TabContainer", 20)
	# Check buttons
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	# Option button popup
	t.set_stylebox("normal", "OptionButton", sb(Color(0.1, 0.16, 0.25), BORDER, 10, 1, 16))
	t.set_stylebox("panel", "PopupMenu", sb(PANEL_LIGHT, BORDER, 8, 1, 8))
	t.set_font_size("font_size", "PopupMenu", 22)
	t.set_constant("v_separation", "PopupMenu", 14)
	# Tooltips
	t.set_stylebox("panel", "TooltipPanel", sb(PANEL_LIGHT, BORDER, 6, 1, 8))
	_theme = t
	return t

## Drop shadow and a faint top highlight: panels float above the scene.
static func _lifted(s: StyleBoxFlat) -> StyleBoxFlat:
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 6)
	s.border_width_top = 2
	s.border_color = BORDER
	return s

static func _glow(s: StyleBoxFlat, c: Color) -> StyleBoxFlat:
	s.shadow_color = Color(c.r, c.g, c.b, 0.25)
	s.shadow_size = 8
	return s

static func _circle_tex(size: int, c: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf(r - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return ImageTexture.create_from_image(img)

# ---------------- helpers used by every screen

static func label(text: String, size := FONT_SIZE, color := TEXT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if size >= 26:
		# Display face for headings; it runs small, so scale it up a little.
		l.add_theme_font_override("font", display_font())
		size = int(size * 1.12)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, cb: Callable, min_w := 0, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, BUTTON_MIN_H)
	b.focus_mode = Control.FOCUS_NONE
	if accent:
		b.add_theme_stylebox_override("normal", sb(Color(0.45, 0.25, 0.08), ORANGE, 10, 2, 16))
		b.add_theme_stylebox_override("normal", _glow(sb(Color(0.45, 0.25, 0.08), ORANGE, 10, 2, 16), ORANGE))
		b.add_theme_stylebox_override("hover", _glow(sb(Color(0.55, 0.3, 0.1), YELLOW, 10, 2, 16), YELLOW))
		b.add_theme_stylebox_override("pressed", sb(Color(0.65, 0.38, 0.12), YELLOW, 10, 2, 16))
	b.pressed.connect(func():
		AudioManager.play_sfx("ui_click", -6.0, 0.05)
		cb.call())
	return b

static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func card(bg := PANEL_LIGHT, border := Color(0, 0, 0, 0), margin := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(bg, border, 10, 1 if border.a > 0 else 0, margin))
	return p

static func bar(color: Color, value: float, h := 14) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = 100
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, h)
	p.add_theme_stylebox_override("fill", sb(color, Color(0, 0, 0, 0), 6, 0, 0))
	return p

static func spacer(expand_h := true) -> Control:
	var c := Control.new()
	if expand_h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
