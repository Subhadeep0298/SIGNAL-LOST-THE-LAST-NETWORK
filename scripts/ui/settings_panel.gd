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
	v.add_child(UITheme.label("PERFORMANCE", 15, UITheme.DIM))
	var fr := UITheme.hbox(8)
	v.add_child(fr)
	for opt in [["30 FPS (battery saver)", 30], ["60 FPS (smooth)", 60]]:
		var fb := UITheme.button(opt[0], func():
			Settings.fps_limit = opt[1]
			Settings.save_settings()
			_reload(), 250)
		fb.toggle_mode = true
		fb.button_pressed = Settings.fps_limit == opt[1]
		fr.add_child(fb)
	_toggle(v, "Lower graphics automatically if the game runs slowly", Settings.auto_quality, func(x): Settings.auto_quality = x)
	_toggle(v, "Show performance overlay (FPS, frame time, draw calls, memory)", Settings.show_perf_overlay, func(x): Settings.show_perf_overlay = x)
	v.add_child(UITheme.label("INTERFACE SIZE (buttons and text)", 15, UITheme.DIM))
	var us := UITheme.hbox(8)
	v.add_child(us)
	for opt in [["Standard", 1.0], ["Large", 1.15], ["Extra large", 1.3]]:
		var ub := UITheme.button(opt[0], func():
			Settings.ui_scale = opt[1]
			Settings.apply_ui_scale()
			Settings.save_settings()
			_reload(), 200)
		ub.toggle_mode = true
		ub.button_pressed = absf(Settings.ui_scale - opt[1]) < 0.01
		us.add_child(ub)
	v.add_child(UITheme.label("CONTROLS & GAMEPLAY", 15, UITheme.DIM))
	_toggle(v, "On-screen touch controls", Settings.show_touch_controls, func(x): Settings.show_touch_controls = x)
	_toggle(v, "Advanced assembly mode by default (no step hints, multimeter)", Settings.assembly_mode_advanced, func(x): Settings.assembly_mode_advanced = x)
	_toggle(v, "Camera shake", Settings.camera_shake, func(x): Settings.camera_shake = x)
	_slider(v, "Text speed", (Settings.text_speed - 0.5) / 2.5, func(x): Settings.text_speed = 0.5 + x * 2.5)
	_slider(v, "Autosave interval (1-15 min)", (Settings.autosave_minutes - 1.0) / 14.0, func(x): Settings.autosave_minutes = 1.0 + round(x * 14.0))
	v.add_child(UITheme.label("CAMERA", 15, UITheme.DIM))
	_slider(v, "Camera sensitivity", (Settings.camera_sensitivity - 0.25) / 2.75, func(x): Settings.camera_sensitivity = 0.25 + x * 2.75)
	_slider(v, "Camera smoothing", Settings.camera_smoothing, func(x): Settings.camera_smoothing = x)
	_toggle(v, "Invert horizontal swipe", Settings.camera_invert_x, func(x): Settings.camera_invert_x = x)
	_toggle(v, "Invert vertical swipe", Settings.camera_invert_y, func(x): Settings.camera_invert_y = x)
	_toggle(v, "Pinch to zoom", Settings.camera_pinch_zoom, func(x): Settings.camera_pinch_zoom = x)
	_toggle(v, "Camera avoids walls (collision)", Settings.camera_collision, func(x): Settings.camera_collision = x)
	var reset := UITheme.button("Reset camera view", func():
		get_tree().call_group("game_camera", "reset_view")
		AudioManager.play_sfx("ui_click", -6.0), 260)
	reset.custom_minimum_size.y = UITheme.MIN_TOUCH
	v.add_child(reset)
	v.add_child(UITheme.label("Touch: swipe empty screen to look around, pinch to zoom.", 15, UITheme.DIM, true))
	v.add_child(UITheme.label("Keyboard: WASD/arrows move (relative to the camera), Shift run, E/Space interact, I/Tab bag, M map, Esc menu. Camera: right-drag or Q/R rotate, wheel or +/- zoom, Home recentre.", 15, UITheme.DIM, true))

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
	s.custom_minimum_size = Vector2(0, UITheme.MIN_TOUCH)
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
	c.custom_minimum_size = Vector2(0, UITheme.MIN_TOUCH)
	c.toggled.connect(func(x):
		cb.call(x)
		Settings.save_settings())
	parent.add_child(c)

func close_panel() -> void:
	Settings.save_settings()
	super.close_panel()
