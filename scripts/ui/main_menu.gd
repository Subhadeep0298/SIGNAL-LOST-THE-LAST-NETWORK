## Main menu with an animated "broadcast into the dark" backdrop.
extends Control

signal new_game_requested(slot: String, player_name: String)
signal load_requested(slot: String)

var panel_layer: Control
var _t := 0.0
var _skyline: PackedVector2Array
var _windows: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 312
	var x := 0.0
	_skyline = PackedVector2Array()
	while x < 2200.0:
		var w := rng.randf_range(50, 140)
		var h := rng.randf_range(80, 300)
		_skyline.append(Vector2(x, h))
		_skyline.append(Vector2(x + w, h))
		for i in int(h / 30):
			if rng.randf() < 0.12:
				_windows.append(Vector2(x + rng.randf_range(8, w - 12), h - 20 - i * 30))
		x += w
	_build()
	AudioManager.play_music("music_story")
	AudioManager.set_ambient({"rain_loop": 0.5, "wind_loop": 0.3, "workshop_hum": 0.0, "street_drone": 0.0})

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	# Safe-area aware margins; short screens (large UI scale) scroll the column
	# and use a smaller title instead of pushing buttons off the bottom.
	SafeArea.fit_margins(margin, Vector4(80, 40, 24, 24))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	margin.add_child(sc)
	var v := UITheme.vbox(10)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sc.add_child(v)
	var sub := UITheme.label("A STORY OF STATIC AND SURVIVAL", 16, UITheme.CYAN)
	v.add_child(sub)
	var title := UITheme.label("SIGNAL LOST", 84, UITheme.ORANGE)
	v.add_child(title)
	SafeArea.track(title, func():
		if is_instance_valid(title) and title.is_inside_tree():
			title.add_theme_font_size_override("font_size", 84 if get_viewport_rect().size.y >= 680.0 else 60))
	v.add_child(UITheme.label("THE LAST NETWORK", 30, UITheme.TEXT))
	v.add_child(UITheme.spacer(false))
	var latest := SaveManager.latest_slot()
	var buttons := [
		["Continue", func(): load_requested.emit(latest), latest != ""],
		["New Game", func(): _open("save_slots", {"mode": "new"}), true],
		["Load Game", func(): _open("save_slots", {"mode": "load"}), true],
		["Settings", func(): _open("settings"), true],
		["Credits", func(): _open("credits"), true],
	]
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		buttons.append(["Quit", func(): get_tree().quit(), true])
	for b in buttons:
		var btn := UITheme.button(b[0], b[1], 360, b[0] == "Continue" or (b[0] == "New Game" and latest == ""))
		btn.disabled = not b[2]
		btn.custom_minimum_size.y = UITheme.MIN_TOUCH
		if b[0] == "Continue" and latest != "":
			var info := SaveManager.slot_info(latest)
			btn.text = "Continue  ·  %s, Ch.%d" % [info.get("player_name", ""), int(info.get("chapter", 1))]
		elif b[0] == "Continue":
			btn.text = "Continue (no saves yet)"
		v.add_child(btn)
	v.add_child(UITheme.label("v0.1 vertical slice  ·  Chapter 1: The Silence", 14, UITheme.DIM))
	panel_layer = Control.new()
	panel_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel_layer)

func _open(name: String, args := {}) -> void:
	for c in panel_layer.get_children():
		c.queue_free()
	var paths := {"save_slots": "res://scripts/ui/save_slots_panel.gd", "settings": "res://scripts/ui/settings_panel.gd", "credits": "res://scripts/ui/credits_panel.gd"}
	var p: GamePanel = load(paths[name]).new()
	p.args = args
	panel_layer.add_child(p)
	if p.has_signal("slot_chosen"):
		p.slot_chosen.connect(func(slot, nm):
			if args.get("mode") == "new":
				new_game_requested.emit(slot, nm)
			else:
				load_requested.emit(slot))

## Android back: closes the open panel. Returns false if there was none.
func handle_back() -> bool:
	if panel_layer.get_child_count() == 0:
		return false
	for c in panel_layer.get_children():
		panel_layer.remove_child(c)
		c.queue_free()
	return true

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.035, 0.07), true)
	# Gradient glow on the horizon
	for i in 12:
		var a := 0.05 - i * 0.004
		draw_rect(Rect2(0, s.y * 0.45 + i * 18, s.x, 18), Color(0.1, 0.25, 0.4, maxf(a, 0.0)), true)
	var tower := Vector2(s.x * 0.72, s.y * 0.38)
	# Expanding rings from the tower, fading as they hit the dark
	for i in 6:
		var r := fmod(_t * 90.0 + i * 120.0, 720.0)
		var alpha := (1.0 - r / 720.0) * 0.35
		draw_arc(tower, r, PI * 1.05, PI * 1.95, 64, Color(0.35, 0.9, 1.0, alpha), 2.0, true)
	# Mysterious counter-signal ring from off-screen
	var rr := fmod(_t * 60.0, 1400.0)
	draw_arc(Vector2(s.x * 1.3, -200), rr, 0, TAU, 96, Color(1.0, 0.3, 0.25, 0.12 * (1.0 - rr / 1400.0)), 3.0, true)
	# Skyline
	var base := s.y
	for i in range(0, _skyline.size(), 2):
		var a2 := _skyline[i]
		var b2 := _skyline[i + 1]
		draw_rect(Rect2(a2.x, base - a2.y, b2.x - a2.x, a2.y), Color(0.03, 0.05, 0.09), true)
	for w in _windows:
		var flick := 0.6 + 0.4 * sin(_t * 2.0 + w.x)
		draw_rect(Rect2(w.x, base - w.y, 6, 9), Color(1.0, 0.7, 0.35, 0.5 * flick), true)
	# Tower silhouette
	draw_line(tower, tower + Vector2(-60, s.y), Color(0.08, 0.1, 0.14), 6.0)
	draw_line(tower, tower + Vector2(60, s.y), Color(0.08, 0.1, 0.14), 6.0)
	for k in 8:
		var y := tower.y + 40 + k * 50
		var half := 60.0 * (y - tower.y) / s.y
		draw_line(Vector2(tower.x - half, y), Vector2(tower.x + half, y), Color(0.08, 0.1, 0.14), 3.0)
	var blink := 1.0 if fmod(_t, 1.6) < 0.5 else 0.2
	draw_circle(tower, 6.0, Color(1.0, 0.2, 0.1, blink))
	draw_circle(tower, 16.0, Color(1.0, 0.2, 0.1, 0.15 * blink))
	# Rain streaks
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_t * 20.0)
	for i in 70:
		var p := Vector2(rng.randf() * s.x, rng.randf() * s.y)
		draw_line(p, p + Vector2(-4, 22), Color(0.6, 0.75, 1.0, 0.12), 1.0)
	# Scanlines
	for y in range(0, int(s.y), 4):
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(0, 0, 0, 0.12), 1.0)
