## In-game heads-up display: vitals, objective, shortcuts, status chips,
## virtual joystick, interact/run buttons and toasts.
class_name HUD
extends Control

signal interact_pressed
signal menu_requested(panel: String)

var player: Player
var bars: Dictionary = {}
var objective_title: Label
var objective_text: Label
var interact_btn: Button
var run_btn: Button
var joystick: VirtualJoystick
var power_chip: Label
var comm_chip: Label
var weather_chip: Label
var toast_box: VBoxContainer
var touch_layer: Control
var vitals_panel: Control
var objective_panel: Control
var shortcut_box: Control
var _refresh_t := 0.0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Everything in the HUD stays inside the screen's safe area.
	SafeArea.fit(self)

func _ready() -> void:
	_build_vitals()
	_build_objective()
	_build_shortcuts()
	_build_touch()
	_build_toasts()
	EventBus.objective_changed.connect(_refresh_objective)
	EventBus.toast.connect(show_toast)
	EventBus.interact_target_changed.connect(_on_target)
	Settings.changed.connect(_apply_settings)
	_refresh_objective()
	_on_target(null)
	_apply_settings()
	SafeArea.track(self, func(): _layout.call_deferred())
	resized.connect(func(): _layout.call_deferred())
	_layout.call_deferred()

## Anchors a control to a point of the screen (0..1) with a pixel offset.
static func place(c: Control, anchor: Vector2, offset: Vector2, sz := Vector2.ZERO) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + sz.x
	c.offset_bottom = offset.y + sz.y

func _build_vitals() -> void:
	var p := UITheme.card(Color(0.03, 0.05, 0.1, 0.78), Color(0.3, 0.8, 1.0, 0.25), 10)
	p.position = Vector2(2, 0)
	p.custom_minimum_size = Vector2(250, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	vitals_panel = p
	var v := UITheme.vbox(4)
	p.add_child(v)
	var name_row := UITheme.hbox(6)
	v.add_child(name_row)
	var nm := UITheme.label(GameState.player_name.to_upper(), 16, UITheme.ORANGE)
	nm.name = "PlayerName"
	name_row.add_child(nm)
	name_row.add_child(UITheme.spacer())
	weather_chip = UITheme.label("", 14, UITheme.DIM)
	name_row.add_child(weather_chip)
	for stat in [["health", "HP", UITheme.BAD], ["energy", "EN", UITheme.YELLOW], ["food", "FD", UITheme.ORANGE], ["water", "WT", UITheme.CYAN]]:
		var row := UITheme.hbox(6)
		var l := UITheme.label(stat[1], 15, UITheme.DIM)
		l.custom_minimum_size = Vector2(30, 0)
		row.add_child(l)
		var b := UITheme.bar(stat[2], 100, 10)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		v.add_child(row)
		bars[stat[0]] = b
	var chips := UITheme.hbox(10)
	v.add_child(chips)
	power_chip = UITheme.label("", 14, UITheme.DIM)
	chips.add_child(power_chip)
	comm_chip = UITheme.label("", 14, UITheme.DIM)
	chips.add_child(comm_chip)

func _build_objective() -> void:
	var p := UITheme.card(Color(0.03, 0.05, 0.1, 0.8), Color(1.0, 0.62, 0.22, 0.45), 12)
	p.custom_minimum_size = Vector2(500, 0)
	add_child(p)
	objective_panel = p
	place(p, Vector2(0.5, 0), Vector2(-250, 0), Vector2(500, 0))
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var v := UITheme.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	objective_title = UITheme.label("", 14, UITheme.ORANGE)
	objective_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(objective_title)
	objective_text = UITheme.label("", 18, UITheme.TEXT, true)
	objective_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(objective_text)
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			menu_requested.emit("missions"))

func _build_shortcuts() -> void:
	var box := UITheme.hbox(8)
	add_child(box)
	place(box, Vector2(1, 0), Vector2(-2, 0))
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	shortcut_box = box
	for s in [["Bag", "inventory"], ["Map", "network"], ["Workshop", "workshop_menu"], ["| |", "pause"]]:
		var b := UITheme.button(s[0], func(): menu_requested.emit(s[1]), 80 if s[0] != "| |" else UITheme.MIN_TOUCH)
		b.custom_minimum_size.y = UITheme.MIN_TOUCH
		MultiTouch.enable(b)
		box.add_child(b)

func _build_touch() -> void:
	touch_layer = Control.new()
	touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(touch_layer)
	joystick = VirtualJoystick.new()
	touch_layer.add_child(joystick)
	place(joystick, Vector2(0, 1), Vector2(10, -232), Vector2(220, 220))
	joystick.moved.connect(func(v): if player: player.joystick_vector = v)
	run_btn = Button.new()
	run_btn.text = "RUN"
	run_btn.toggle_mode = true
	run_btn.focus_mode = Control.FOCUS_NONE
	run_btn.custom_minimum_size = Vector2(110, 80)
	run_btn.toggled.connect(func(on): if player: player.run_toggle = on)
	MultiTouch.enable(run_btn)
	touch_layer.add_child(run_btn)
	place(run_btn, Vector2(1, 1), Vector2(-366, -98), Vector2(110, 80))
	# Interact button is always shown (also useful with mouse).
	interact_btn = Button.new()
	interact_btn.focus_mode = Control.FOCUS_NONE
	interact_btn.custom_minimum_size = Vector2(230, 96)
	interact_btn.add_theme_font_size_override("font_size", 20)
	interact_btn.add_theme_stylebox_override("normal", UITheme.sb(Color(0.45, 0.25, 0.08, 0.92), UITheme.ORANGE, 16, 2, 14))
	interact_btn.add_theme_stylebox_override("hover", UITheme.sb(Color(0.55, 0.3, 0.1, 0.95), UITheme.YELLOW, 16, 2, 14))
	interact_btn.add_theme_stylebox_override("pressed", UITheme.sb(Color(0.65, 0.38, 0.12, 1.0), UITheme.YELLOW, 16, 2, 14))
	interact_btn.add_theme_stylebox_override("disabled", UITheme.sb(Color(0.05, 0.08, 0.12, 0.5), Color(0.3, 0.4, 0.5, 0.3), 16, 1, 14))
	interact_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	interact_btn.pressed.connect(func(): interact_pressed.emit())
	MultiTouch.enable(interact_btn)
	add_child(interact_btn)
	place(interact_btn, Vector2(1, 1), Vector2(-240, -112), Vector2(230, 96))

func _build_toasts() -> void:
	toast_box = UITheme.vbox(6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)
	place(toast_box, Vector2(0.5, 0), Vector2(-230, 130), Vector2(460, 0))

## Responsive top row: the objective card takes the gap between the vitals
## and the shortcut buttons; on narrow layouts (large UI scale, 4:3) it moves
## under the shortcuts instead of overlapping them.
func _layout() -> void:
	if not is_inside_tree() or objective_panel == null:
		return
	var w := size.x
	var left := vitals_panel.position.x + vitals_panel.size.x + 14.0
	var right := w - shortcut_box.get_combined_minimum_size().x - 2.0 - 14.0
	var gap := right - left
	var ow := 0.0
	var y := 0.0
	var x := 0.0
	if gap >= 360.0:
		ow = minf(500.0, gap)
		x = clampf(w * 0.5 - ow * 0.5, left, right - ow)
	else:
		ow = minf(500.0, w - left - 2.0)
		x = w - ow - 2.0
		y = shortcut_box.get_combined_minimum_size().y + 10.0
	objective_panel.anchor_left = 0.0
	objective_panel.anchor_right = 0.0
	objective_panel.custom_minimum_size.x = ow
	objective_panel.offset_left = x
	objective_panel.offset_right = x + ow
	objective_panel.offset_top = y
	objective_panel.offset_bottom = y
	toast_box.offset_top = y + objective_panel.get_combined_minimum_size().y + 12.0
	toast_box.offset_bottom = toast_box.offset_top

func _apply_settings() -> void:
	touch_layer.visible = Settings.show_touch_controls

func _on_target(t: Node) -> void:
	if t == null:
		interact_btn.text = "Nothing nearby"
		interact_btn.disabled = true
		interact_btn.modulate.a = 0.6
	else:
		var key := "  [E]" if not Settings.show_touch_controls else ""
		interact_btn.text = (t as Interactable).get_prompt() + key
		interact_btn.disabled = false
		interact_btn.modulate.a = 1.0

func _refresh_objective() -> void:
	var o := QuestManager.current_objective()
	if o.is_empty():
		objective_title.text = "FREE ROAM" if GameState.has_flag("chapter1_complete") else "NO ACTIVE MISSION"
		objective_text.text = "Chapter 1 complete. Explore, research and tune your network." if GameState.has_flag("chapter1_complete") else "Explore the workshop."
		return
	var m: MissionData = o["mission"]
	objective_title.text = "CH.%d  %s  (%d/%d)" % [m.chapter, m.title.to_upper(), o["index"] + 1, m.objectives.size()]
	objective_text.text = o["objective"]["text"]
	var tw := create_tween()
	objective_text.modulate = Color(1.0, 0.8, 0.4)
	tw.tween_property(objective_text, "modulate", Color.WHITE, 0.8)

func show_toast(text: String, kind := "info") -> void:
	var colors := {"warning": UITheme.WARN, "mission": UITheme.ORANGE, "item": UITheme.GOOD, "research": UITheme.CYAN, "save": UITheme.DIM, "levelup": UITheme.YELLOW, "journal": UITheme.CYAN}
	var c: Color = colors.get(kind, UITheme.TEXT)
	var p := UITheme.card(Color(0.03, 0.05, 0.1, 0.88), Color(c.r, c.g, c.b, 0.6), 10)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UITheme.label(text, 17, c, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	toast_box.add_child(p)
	if toast_box.get_child_count() > 4:
		toast_box.get_child(0).queue_free()
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.8 if kind != "mission" else 4.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t > 0.0:
		return
	_refresh_t = 0.25
	interact_btn.visible = not DialogueManager.is_active()
	bars["health"].value = GameState.health
	bars["energy"].value = GameState.energy
	bars["food"].value = GameState.food
	bars["water"].value = GameState.water
	var pw := ResourceManager.battery_percent()
	if ResourceManager.is_powered():
		power_chip.text = "PWR %d%%" % int(pw)
		power_chip.add_theme_color_override("font_color", UITheme.GOOD if pw > 25 else UITheme.WARN)
	else:
		power_chip.text = "PWR OFF"
		power_chip.add_theme_color_override("font_color", UITheme.BAD)
	if NetworkManager.link_established("harbor"):
		var a := NetworkManager.analyze_link("harbor")
		comm_chip.text = "LINK %s" % SignalSimulator.quality_name(a.get("snr", -99)).to_upper()
		comm_chip.add_theme_color_override("font_color", SignalSimulator.quality_color(a.get("snr", -99)))
	elif NetworkManager.tower_online():
		comm_chip.text = "TOWER ON"
		comm_chip.add_theme_color_override("font_color", UITheme.CYAN)
	else:
		comm_chip.text = "NO LINK"
		comm_chip.add_theme_color_override("font_color", UITheme.DIM)
	weather_chip.text = "%s  %s" % [ResourceManager.weather_params()["label"], GameState.clock_string().substr(GameState.clock_string().length() - 5)]
