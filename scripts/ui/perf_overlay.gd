## Optional on-screen performance readout (Settings > Performance overlay):
## FPS, average and worst frame time over the last second, draw calls,
## triangles, video and static memory, and the quality tier. Use it to measure
## on a real phone. Costs one small label update twice per second.
class_name PerfOverlay
extends PanelContainer

var label: Label
var _acc := 0.0
var _frames := 0
var _worst := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UITheme.sb(Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 6, 0, 8))
	label = UITheme.label("", 14, UITheme.GOOD)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	visible = Settings.show_perf_overlay
	Settings.changed.connect(func(): visible = Settings.show_perf_overlay)

func text_now() -> String:
	var ms := (_acc / _frames * 1000.0) if _frames > 0 else 0.0
	return "%d FPS  %.1f ms avg  %.1f worst\\n%d draws  %dk tris  VRAM %d MB  RAM %d MB  %s" % [
		Engine.get_frames_per_second(), ms, _worst * 1000.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		["Low", "Medium", "High"][Settings.graphics_quality]]

func _process(delta: float) -> void:
	if not visible:
		return
	_acc += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _acc >= 0.5:
		label.text = text_now()
		_acc = 0.0
		_frames = 0
		_worst = 0.0
