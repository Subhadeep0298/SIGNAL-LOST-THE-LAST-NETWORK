## Settings: independent audio volumes, graphics quality, controls, gameplay.
extends GamePanel

func _ready() -> void:
	setup("Settings", "Changes apply immediately and are saved")
	_build()

func _build() -> void:
	UITheme.clear(content)
	var v := UITheme.vbox(14)
	content.add_child(UITheme.scroll(v))
	v.add_child(UITheme.label("AUDIO", 15, UITheme.DIM))
	_slider(v, "Music", Settings.music_volume, func(x): Settings.music_volume = x)
	_slider(v, "Sound effects", Settings.sfx_volume, func(x): Settings.sfx_volume = x)
	_slider(v, "Ambience (rain, wind, hum)", Settings.ambient_volume, func(x): Settings.ambient_volume = x)
	v.add_child(UITheme.label("GRAPHICS", 15, UITheme.DIM))
	var q := UITheme.hbox(8)
	v.add_child(q)
	for i in 3:
		var b := UITheme.button(["Low (battery saver)", "Medium", "High"][i], func():
			Settings.graphics_quality = i
			Settings.save_settings()
			_reload(), 220)
		b.toggle_mode = true
		b.button_pressed = Settings.graphics_quality == i
		q.add_child(b)
	_choice(v, "Frame rate", ["30 (saves battery)", "60"], 0 if Settings.fps_limit == 30 else 1, func(i): Settings.fps_limit = [30, 60][i])
	v.add_child(UITheme.label("CAMERA", 15, UITheme.DIM))
	_choice(v, "View", ["Street view", "Overhead"], Settings.camera_style, func(i): Settings.camera_style = i)
	_slider(v, "Look speed", (Settings.camera_sensitivity - 0.25) / 1.75, func(x): Settings.camera_sensitivity = 0.25 + x * 1.75)
	_toggle(v, "Turn the view behind me as I walk", Settings.camera_follow_turn, func(x): Settings.camera_follow_turn = x)
	_toggle(v, "Invert left and right", Settings.camera_invert_x, func(x): Settings.camera_invert_x = x)
	_toggle(v, "Invert up and down", Settings.camera_invert_y, func(x): Settings.camera_invert_y = x)
	v.add_child(UITheme.label("CONTROLS & GAMEPLAY", 15, UITheme.DIM))
	_toggle(v, "On-screen touch controls", Settings.show_touch_controls, func(x): Settings.show_touch_controls = x)
	_toggle(v, "Advanced assembly mode by default (no step hints, multimeter)", Settings.assembly_mode_advanced, func(x): Settings.assembly_mode_advanced = x)
	_toggle(v, "Camera shake", Settings.camera_shake, func(x): Settings.camera_shake = x)
	_slider(v, "Text speed", (Settings.text_speed - 0.5) / 2.5, func(x): Settings.text_speed = 0.5 + x * 2.5)
	_slider(v, "Autosave interval (1-15 min)", (Settings.autosave_minutes - 1.0) / 14.0, func(x): Settings.autosave_minutes = 1.0 + round(x * 14.0))
	v.add_child(UITheme.label("Supply respawn: how often searched containers fill up again (in-game hours)", 18))
	var rs := UITheme.hbox(8)
	v.add_child(rs)
	for i in Resupply.INTERVALS.size():
		var hours := int(Resupply.INTERVALS[i])
		var txt: String = Resupply.SETTING_NAMES[i] + ("" if hours == 0 else " (%d h)" % hours)
		var rb := UITheme.button(txt, func():
			Settings.supply_respawn = i
			Settings.save_settings()
			_reload(), 170)
		rb.toggle_mode = true
		rb.button_pressed = Settings.supply_respawn == i
		rs.add_child(rb)
	v.add_child(UITheme.label("Keyboard: WASD/arrows move, Shift run, E/Space interact, I/Tab bag, M map, Esc menu. Look around: right mouse drag or Q/R, wheel to zoom, Home to recentre.", 15, UITheme.DIM, true))

func _choice(parent: Control, title: String, names: Array, current: int, cb: Callable) -> void:
	var row := UITheme.hbox(8)
	var l := UITheme.label(title, 18)
	l.custom_minimum_size = Vector2(330, 0)
	row.add_child(l)
	for i in names.size():
		var b := UITheme.button(names[i], func():
			cb.call(i)
			Settings.save_settings()
			_reload(), 200)
		b.toggle_mode = true
		b.button_pressed = current == i
		row.add_child(b)
	parent.add_child(row)

func _reload() -> void:
	_build()

func _slider(parent: Control, title: String, value: float, cb: Callable) -> void:
	var row := UITheme.hbox(14)
	var l := UITheme.label(title, 18)
	l.custom_minimum_size = Vector2(330, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 44)
	var pct := UITheme.label("%d%%" % int(value * 100), 16, UITheme.CYAN)
	pct.custom_minimum_size = Vector2(60, 0)
	s.value_changed.connect(func(x):
		cb.call(x)
		pct.text = "%d%%" % int(x * 100))
	s.drag_ended.connect(func(_c): Settings.save_settings(); AudioManager.play_sfx("ui_click", -6.0))
	row.add_child(s)
	row.add_child(pct)
	parent.add_child(row)

func _toggle(parent: Control, title: String, value: bool, cb: Callable) -> void:
	var c := CheckButton.new()
	c.text = title
	c.button_pressed = value
	c.focus_mode = Control.FOCUS_NONE
	c.custom_minimum_size = Vector2(0, 48)
	c.toggled.connect(func(x):
		cb.call(x)
		Settings.save_settings())
	parent.add_child(c)

func close_panel() -> void:
	Settings.save_settings()
	super.close_panel()
