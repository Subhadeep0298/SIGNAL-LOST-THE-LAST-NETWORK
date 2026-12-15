## Main menu with an animated "broadcast into the dark" backdrop.
extends Control

signal new_game_requested(slot: String, player_name: String)
signal load_requested(slot: String)

var panel_layer: Control
var _t := 0.0
var _skyline: PackedVector2Array
var _windows: Array = []
var _far: PackedVector2Array          # distant skyline, drawn hazier
var _flash := 0.0                     # lightning, fades out
var _next_flash := 4.0
var _vignette: GradientTexture2D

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
	x = -40.0
	_far = PackedVector2Array()
	while x < 2200.0:
		var w := rng.randf_range(30, 90)
		_far.append(Vector2(x, rng.randf_range(160, 420)))
		_far.append(Vector2(x + w, 0))
		x += w
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.75))
	g.set_offset(0, 0.45)
	_vignette = GradientTexture2D.new()
	_vignette.gradient = g
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.15, 1.0)
	_build()
	AudioManager.play_music("music_story")
	AudioManager.set_ambient_muffled(false)
	AudioManager.set_ambient({"rain_loop": 0.5, "wind_loop": 0.3, "workshop_hum": 0.0, "street_drone": 0.0})

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 80)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var v := UITheme.vbox(10)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	margin.add_child(v)
	var sub := UITheme.label("A STORY OF STATIC AND SURVIVAL", 16, UITheme.CYAN)
	v.add_child(sub)
	var title := UITheme.label("SIGNAL LOST", 84, UITheme.ORANGE)
	# Soft neon glow behind the title.
	title.add_theme_color_override("font_shadow_color", Color(0.9, 0.3, 0.05, 0.3))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 4)
	v.add_child(title)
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
		btn.custom_minimum_size.y = 54
		if b[0] == "Continue" and latest != "":
			var info := SaveManager.slot_info(latest)
			btn.text = "Continue  ·  %s, Ch.%d" % [info.get("player_name", ""), int(info.get("chapter", 1))]
		elif b[0] == "Continue":
			btn.text = "Continue (no saves yet)"
		v.add_child(btn)
	v.add_child(UITheme.label("v0.3 vertical slice  ·  Chapter 1: The Silence", 14, UITheme.DIM))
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

func _process(delta: float) -> void:
	_t += delta
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = randf_range(7.0, 15.0)
		_flash = 1.0
		get_tree().create_timer(randf_range(0.5, 1.4)).timeout.connect(func(): AudioManager.play_sfx("thunder", -10.0, 0.1))
	_flash = maxf(_flash - delta * 2.2, 0.0)
	queue_redraw()

func _draw() -> void:
	var s := size
	# Night sky: deep blue at the top to a sodium-lit haze on the horizon.
	var top := Color(0.01, 0.02, 0.05).lerp(Color(0.35, 0.45, 0.65), _flash * 0.5)
	var mid := Color(0.04, 0.08, 0.14).lerp(Color(0.5, 0.6, 0.8), _flash * 0.6)
	var hz := Color(0.16, 0.12, 0.12).lerp(Color(0.6, 0.65, 0.8), _flash * 0.5)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y * 0.5), Vector2(0, s.y * 0.5)]), PackedColorArray([top, top, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([mid, mid, hz, hz]))
	# Moon behind the clouds
	var moon := Vector2(s.x * 0.86, s.y * 0.16)
	for i in 5:
		draw_circle(moon, 26.0 + i * 22.0, Color(0.6, 0.7, 0.9, 0.035))
	draw_circle(moon, 22.0, Color(0.78, 0.84, 0.95, 0.85))
	# Distant skyline, slowly drifting, lost in haze
	var drift := fmod(_t * 6.0, 400.0)
	for i in range(0, _far.size(), 2):
		var a1 := _far[i]
		var b1 := _far[i + 1]
		draw_rect(Rect2(a1.x - drift, s.y - a1.y - 60.0, b1.x - a1.x, a1.y + 60.0), Color(0.06, 0.08, 0.13, 0.9), true)
	# Haze band where the city lights hit the low cloud
	for i in 10:
		draw_rect(Rect2(0, s.y * 0.55 + i * 22, s.x, 22), Color(0.3, 0.2, 0.15, 0.022 * (i + 1) * 0.5), true)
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
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(0, 0, 0, 0.1), 1.0)
	# Lightning lift and vignette
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.7, 0.8, 1.0, _flash * 0.08), true)
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, s), false)
