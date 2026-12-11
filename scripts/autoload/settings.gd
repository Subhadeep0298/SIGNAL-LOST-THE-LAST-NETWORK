## Player settings, persisted separately from save slots.
extends Node

signal changed

const PATH := "user://settings.cfg"

var music_volume: float = 0.7
var sfx_volume: float = 0.85
var ambient_volume: float = 0.75
## 0 = Low, 1 = Medium, 2 = High
var graphics_quality: int = 1
var show_touch_controls: bool = true
var assembly_mode_advanced: bool = false
var camera_shake: bool = true
var text_speed: float = 1.0
var autosave_minutes: float = 3.0
## Camera (0.3.0). Defaults reproduce the 0.1 feel; all live-applied.
var camera_sensitivity: float = 1.0     # 0.25 .. 3.0, multiplies swipe/mouse/key turn speed
var camera_invert_x: bool = false
var camera_invert_y: bool = false
var camera_pinch_zoom: bool = true
var camera_smoothing: float = 0.5       # 0 = snappy .. 1 = very smooth
var camera_collision: bool = true
## Interface size (0.3.0): scales all UI and text. 0.85 .. 1.3.
var ui_scale: float = 1.0
## Performance (0.3.0)
var fps_limit: int = 60                 # 30 (battery) or 60
var auto_quality: bool = true           # step quality down if frames are too slow
var show_perf_overlay: bool = false

func _ready() -> void:
	load_settings()
	if not _file_existed:
		# First launch: hide touch controls on desktop by default.
		show_touch_controls = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	apply_ui_scale.call_deferred()
	apply_fps_limit()
	changed.connect(apply_fps_limit)

var _file_existed := false

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	_file_existed = true
	music_volume = clampf(cfg.get_value("audio", "music", music_volume), 0.0, 1.0)
	sfx_volume = clampf(cfg.get_value("audio", "sfx", sfx_volume), 0.0, 1.0)
	ambient_volume = clampf(cfg.get_value("audio", "ambient", ambient_volume), 0.0, 1.0)
	graphics_quality = clampi(cfg.get_value("video", "quality", graphics_quality), 0, 2)
	show_touch_controls = cfg.get_value("controls", "touch", show_touch_controls)
	assembly_mode_advanced = cfg.get_value("gameplay", "advanced_assembly", assembly_mode_advanced)
	camera_shake = cfg.get_value("gameplay", "camera_shake", camera_shake)
	text_speed = clampf(cfg.get_value("gameplay", "text_speed", text_speed), 0.5, 3.0)
	autosave_minutes = clampf(cfg.get_value("gameplay", "autosave_minutes", autosave_minutes), 1.0, 15.0)
	camera_sensitivity = clampf(cfg.get_value("camera", "sensitivity", camera_sensitivity), 0.25, 3.0)
	camera_invert_x = cfg.get_value("camera", "invert_x", camera_invert_x)
	camera_invert_y = cfg.get_value("camera", "invert_y", camera_invert_y)
	camera_pinch_zoom = cfg.get_value("camera", "pinch_zoom", camera_pinch_zoom)
	camera_smoothing = clampf(cfg.get_value("camera", "smoothing", camera_smoothing), 0.0, 1.0)
	camera_collision = cfg.get_value("camera", "collision", camera_collision)
	ui_scale = clampf(cfg.get_value("display", "ui_scale", ui_scale), 0.85, 1.3)
	fps_limit = 30 if int(cfg.get_value("performance", "fps_limit", fps_limit)) <= 30 else 60
	auto_quality = cfg.get_value("performance", "auto_quality", auto_quality)
	show_perf_overlay = cfg.get_value("performance", "overlay", show_perf_overlay)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "ambient", ambient_volume)
	cfg.set_value("video", "quality", graphics_quality)
	cfg.set_value("controls", "touch", show_touch_controls)
	cfg.set_value("gameplay", "advanced_assembly", assembly_mode_advanced)
	cfg.set_value("gameplay", "camera_shake", camera_shake)
	cfg.set_value("gameplay", "text_speed", text_speed)
	cfg.set_value("gameplay", "autosave_minutes", autosave_minutes)
	cfg.set_value("camera", "sensitivity", camera_sensitivity)
	cfg.set_value("camera", "invert_x", camera_invert_x)
	cfg.set_value("camera", "invert_y", camera_invert_y)
	cfg.set_value("camera", "pinch_zoom", camera_pinch_zoom)
	cfg.set_value("camera", "smoothing", camera_smoothing)
	cfg.set_value("camera", "collision", camera_collision)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("performance", "fps_limit", fps_limit)
	cfg.set_value("performance", "auto_quality", auto_quality)
	cfg.set_value("performance", "overlay", show_perf_overlay)
	cfg.save(PATH)
	changed.emit()

func apply_and_save() -> void:
	save_settings()

## Applies the interface size to a window (the root window by default).
## canvas_items stretch keeps working: this multiplies its scale.
func apply_ui_scale(win: Window = null) -> void:
	if win == null:
		win = get_tree().root if is_inside_tree() else null
	if win:
		win.content_scale_factor = ui_scale

## Caps the frame rate (30 saves battery and heat; 60 is smoother).
func apply_fps_limit() -> void:
	Engine.max_fps = fps_limit
