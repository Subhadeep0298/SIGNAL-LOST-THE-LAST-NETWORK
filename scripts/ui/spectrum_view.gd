## Spectrum analyser and waterfall. Shows any frequency range (the Chapter 1
## radio uses 88 to 108 MHz). Signals are {freq, snr} in dB above the
## noise; a signal with bw_mhz is drawn as a block that wide, others as a
## narrow peak.
class_name SpectrumView
extends Control

const F_MIN := 88.0
const F_MAX := 108.0
const BINS := 160
const WF_ROWS := 70
const PEAK_WIDTH := 0.12

var signals: Array = []
var tuned := 98.0
## Shown range and dial step (MHz).
var f_min := F_MIN
var f_max := F_MAX
var step := 0.1
## Receiver filter width (MHz) drawn around the tuned marker; 0 hides it.
var filter_mhz := 0.0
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

## Change the shown range; the waterfall starts again.
func set_range(lo: float, hi: float, dial_step := 0.1) -> void:
	step = dial_step
	if is_equal_approx(lo, f_min) and is_equal_approx(hi, f_max):
		return
	f_min = lo
	f_max = maxf(hi, lo + 0.001)
	if _wf_img:
		_wf_img.fill(Color(0.02, 0.03, 0.06))
		_wf_tex.update(_wf_img)

func freq_to_x(f: float) -> float:
	return (f - f_min) / (f_max - f_min) * size.x

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var f := f_min + clampf(event.position.x / size.x, 0.0, 1.0) * (f_max - f_min)
		tune_requested.emit(snappedf(f, step))
		accept_event()

## Level of one signal at a frequency (dB above noise, before jitter).
static func shape_at(f: float, s: Dictionary) -> float:
	var d: float = absf(f - float(s["freq"]))
	var half := float(s.get("bw_mhz", 0.0)) / 2.0
	if half <= 0.0:
		return (float(s["snr"]) + 6.0) * exp(-pow(d / PEAK_WIDTH, 2.0)) if d < 0.6 else -99.0
	var edge := maxf(half * 0.15, 0.002)
	if d <= half:
		return float(s["snr"]) + 6.0
	return (float(s["snr"]) + 6.0) * exp(-pow((d - half) / edge, 2.0)) if d - half < edge * 4.0 else -99.0

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.08:
		return
	_t = 0.0
	var bin_w := (f_max - f_min) / BINS
	for i in BINS:
		var f := f_min + (i + 0.5) * bin_w
		var v := randf_range(0.0, 3.0)
		for s in signals:
			# A narrow signal must still show in a wide view: sample the
			# point of the bin nearest its centre.
			var fs := clampf(float(s["freq"]), f - bin_w / 2.0, f + bin_w / 2.0)
			var lv := shape_at(fs, s)
			if lv > -50.0:
				v = maxf(v, lv + randf_range(-1.5, 1.5))
		_spectrum[i] = v
	var copy := _wf_img.get_region(Rect2i(0, 0, BINS, WF_ROWS - 1))
	_wf_img.blit_rect(copy, Rect2i(0, 0, BINS, WF_ROWS - 1), Vector2i(0, 1))
	for i in BINS:
		var k := clampf(_spectrum[i] / 30.0, 0.0, 1.0)
		var c := Color(0.02, 0.05, 0.12).lerp(Color(0.1, 0.6, 1.0), minf(k * 2.0, 1.0)).lerp(Color(1.0, 0.85, 0.3), maxf(k * 2.0 - 1.0, 0.0))
		_wf_img.set_pixel(i, 0, c)
	_wf_tex.update(_wf_img)
	queue_redraw()

static func grid_step(span: float) -> float:
	for g in [0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0]:
		if span / g <= 10.0:
			return g
	return 20.0

func _draw() -> void:
	var spec_h := size.y * 0.45
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.07), true)
	if filter_mhz > 0.0:
		var x0 := freq_to_x(tuned - filter_mhz / 2.0)
		var x1 := freq_to_x(tuned + filter_mhz / 2.0)
		draw_rect(Rect2(x0, 0, maxf(x1 - x0, 2.0), spec_h), Color(1.0, 0.6, 0.2, 0.12), true)
	var pts := PackedVector2Array()
	for i in BINS:
		var x := (i + 0.5) / BINS * size.x
		var y := spec_h - clampf(_spectrum[i] / 35.0, 0.0, 1.0) * (spec_h - 6.0)
		pts.append(Vector2(x, y))
	if pts.size() > 1:
		draw_polyline(pts, Color(0.35, 0.95, 1.0), 2.0, true)
	var g := grid_step(f_max - f_min)
	var f := ceilf(f_min / g - 0.0001) * g
	var decimals := 0 if g >= 1.0 else (1 if g >= 0.1 else 2)
	while f <= f_max + 0.0001:
		var x := freq_to_x(f)
		draw_line(Vector2(x, 0), Vector2(x, spec_h), Color(0.3, 0.5, 0.7, 0.15), 1.0)
		var label := str(int(roundf(f))) if decimals == 0 else String.num(f, decimals)
		draw_string(get_theme_default_font(), Vector2(x + 2, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.65, 0.8, 0.7))
		f += g
	draw_texture_rect(_wf_tex, Rect2(0, spec_h + 4, size.x, size.y - spec_h - 4), false)
	var tx := freq_to_x(tuned)
	draw_line(Vector2(tx, 0), Vector2(tx, size.y), Color(1.0, 0.6, 0.2, 0.9), 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.8, 1.0, 0.4), false, 1.0)
