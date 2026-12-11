## Spectrum analyser + waterfall for the 88-108 MHz band.
class_name SpectrumView
extends Control

const F_MIN := 88.0
const F_MAX := 108.0
const BINS := 160
const WF_ROWS := 70

var signals: Array = []
var tuned := 98.0
## Receiver bandwidth: the trace is what the receiver sees through its
## filter as it sweeps (wider filter, wider peaks, higher noise).
var bw_hz := RFMath.REF_BW_HZ
var _wf_img: Image
var _wf_tex: ImageTexture
var _t := 0.0
var _spectrum := PackedFloat32Array()

signal tune_requested(freq: float)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_wf_img = Image.create(BINS, WF_ROWS, false, Image.FORMAT_RGBA8)
	_wf_img.fill(Color(0.02, 0.03, 0.06))
	_wf_tex = ImageTexture.create_from_image(_wf_img)
	_spectrum.resize(BINS)

func freq_to_x(f: float) -> float:
	return (f - F_MIN) / (F_MAX - F_MIN) * size.x

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var f := F_MIN + clampf(event.position.x / size.x, 0.0, 1.0) * (F_MAX - F_MIN)
		tune_requested.emit(snappedf(f, 0.1))
		accept_event()

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.08:
		return
	_t = 0.0
	# Compute spectrum (SNR-ish dB above noise per bin)
	for i in BINS:
		var f := F_MIN + (i + 0.5) / BINS * (F_MAX - F_MIN)
		var v := randf_range(0.0, 3.0)
		for s in signals:
			if absf(f - float(s["freq"])) < 3.0 * RFMath.half_width_mhz(bw_hz):
				v = maxf(v, RFMath.signal_snr_at(s, f, bw_hz) + 6.0 + randf_range(-1.5, 1.5))
		_spectrum[i] = v
	# Scroll waterfall
	var copy := _wf_img.get_region(Rect2i(0, 0, BINS, WF_ROWS - 1))
	_wf_img.blit_rect(copy, Rect2i(0, 0, BINS, WF_ROWS - 1), Vector2i(0, 1))
	for i in BINS:
		var k := clampf(_spectrum[i] / 30.0, 0.0, 1.0)
		var c := Color(0.02, 0.05, 0.12).lerp(Color(0.1, 0.6, 1.0), minf(k * 2.0, 1.0)).lerp(Color(1.0, 0.85, 0.3), maxf(k * 2.0 - 1.0, 0.0))
		_wf_img.set_pixel(i, 0, c)
	_wf_tex.update(_wf_img)
	queue_redraw()

func _draw() -> void:
	var spec_h := size.y * 0.45
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.07), true)
	# Spectrum trace
	var pts := PackedVector2Array()
	for i in BINS:
		var x := (i + 0.5) / BINS * size.x
		var y := spec_h - clampf(_spectrum[i] / 35.0, 0.0, 1.0) * (spec_h - 6.0)
		pts.append(Vector2(x, y))
	if pts.size() > 1:
		draw_polyline(pts, Color(0.35, 0.95, 1.0), 2.0, true)
	# Grid
	for f in range(88, 109, 2):
		var x := freq_to_x(f)
		draw_line(Vector2(x, 0), Vector2(x, spec_h), Color(0.3, 0.5, 0.7, 0.15), 1.0)
		draw_string(get_theme_default_font(), Vector2(x + 2, spec_h - 4), str(f), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.65, 0.8, 0.7))
	# Waterfall
	draw_texture_rect(_wf_tex, Rect2(0, spec_h + 4, size.x, size.y - spec_h - 4), false)
	# Receiver passband (-6 dB width) around the tuned frequency
	var hw := RFMath.half_width_mhz(bw_hz)
	var x0 := freq_to_x(tuned - hw)
	draw_rect(Rect2(x0, 0, maxf(freq_to_x(tuned + hw) - x0, 2.0), spec_h), Color(1.0, 0.6, 0.2, 0.12), true)
	# Tuned marker
	var tx := freq_to_x(tuned)
	draw_line(Vector2(tx, 0), Vector2(tx, size.y), Color(1.0, 0.6, 0.2, 0.9), 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.8, 1.0, 0.4), false, 1.0)
