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
## Supply respawn: 0 Off, 1 Slow (24 h), 2 Normal (12 h), 3 Fast (6 h).
var supply_respawn: int = 2
## 0 = street view behind the shoulder, 1 = the original overhead view.
var camera_style: int = 0
var camera_sensitivity: float = 1.0
var camera_invert_x: bool = false
var camera_invert_y: bool = false
## The view drifts round behind you while you walk.
var camera_follow_turn: bool = true
var camera_collision: bool = true
## 30 saves battery and heat; 60 is smoother.
var fps_limit: int = 60

func _ready() -> void:
	load_settings()
	if not _file_existed:
		# First launch: hide touch controls on desktop by default.
		show_touch_controls = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

	apply_fps_limit()
	changed.connect(apply_fps_limit)

func apply_fps_limit() -> void:
	Engine.max_fps = fps_limit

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
	supply_respawn = clampi(cfg.get_value("gameplay", "supply_respawn", supply_respawn), 0, 3)
	camera_style = clampi(cfg.get_value("camera", "style", camera_style), 0, 1)
	camera_sensitivity = clampf(cfg.get_value("camera", "sensitivity", camera_sensitivity), 0.25, 3.0)
	camera_invert_x = cfg.get_value("camera", "invert_x", camera_invert_x)
	camera_invert_y = cfg.get_value("camera", "invert_y", camera_invert_y)
	camera_follow_turn = cfg.get_value("camera", "follow_turn", camera_follow_turn)
	fps_limit = 30 if int(cfg.get_value("video", "fps_limit", fps_limit)) <= 30 else 60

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
	cfg.set_value("gameplay", "supply_respawn", supply_respawn)
	cfg.set_value("camera", "style", camera_style)
	cfg.set_value("camera", "sensitivity", camera_sensitivity)
	cfg.set_value("camera", "invert_x", camera_invert_x)
	cfg.set_value("camera", "invert_y", camera_invert_y)
	cfg.set_value("camera", "follow_turn", camera_follow_turn)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.save(PATH)
	changed.emit()

func apply_and_save() -> void:
	save_settings()
