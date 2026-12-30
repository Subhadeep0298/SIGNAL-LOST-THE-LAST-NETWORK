## Tracking a satellite with a dish (Chapter 3), and holding the uplink on
## Lantern for the last transmission (Chapter 6). The player keeps the dish
## on the satellite and the receiver on its shifting frequency; what gets
## through is kept between passes.
extends GamePanel

signal station_requested(panel: String, args: Dictionary)
signal return_requested

var plot: SkyPlot
var tune_slider: HSlider
var tune_l: Label
var snr_bar: ProgressBar
var snr_l: Label
var prog_bar: ProgressBar
var prog_l: Label
var state_l: Label
var start_btn: Button
var auto_btn: Button

var running := false
var t := 0.0
var tune := 0.0
var auto_tune := true
var used := false    # a pass has been spent on this visit
var _best := -99.0
var _sending := false

func _ready() -> void:
	panel_margin = 16
	_sending = Saga.pass_mode() == "send"
	auto_tune = not Settings.assembly_mode_advanced
	setup("Lantern uplink" if _sending else "Dish control desk", "Keep the dish on the satellite and the radio on its frequency")
	var h := UITheme.hbox(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	plot = SkyPlot.new()
	plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plot.pass_n = Saga.pass_number()
	plot.dish = SatPass.chord(plot.pass_n)[0] * 0.9
	plot.target = plot.dish
	h.add_child(plot)
	var right := UITheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	state_l = UITheme.label("", 18, UITheme.TEXT, true)
	right.add_child(state_l)
	snr_l = UITheme.label("Signal", 17, UITheme.DIM)
	right.add_child(snr_l)
	snr_bar = UITheme.bar(UITheme.CYAN, 0, 22)
	right.add_child(snr_bar)
	tune_l = UITheme.label("", 17, UITheme.DIM)
	right.add_child(tune_l)
	tune_slider = HSlider.new()
	tune_slider.min_value = -12.0
	tune_slider.max_value = 12.0
	tune_slider.step = 0.1
	tune_slider.custom_minimum_size = Vector2(300, 56)
	tune_slider.value_changed.connect(func(v: float): tune = v)
	right.add_child(tune_slider)
	auto_btn = _big("", func():
		auto_tune = not auto_tune
		_refresh())
	right.add_child(auto_btn)
	prog_l = UITheme.label("", 17, UITheme.DIM)
	right.add_child(prog_l)
	prog_bar = UITheme.bar(UITheme.GOOD, 0, 22)
	right.add_child(prog_bar)
	start_btn = _big("", start_pass, true)
	right.add_child(start_btn)
	_say(_intro())
	_refresh()

func _big(text: String, cb: Callable, accent := false) -> Button:
	var b := UITheme.button(text, cb, 0, accent)
	b.custom_minimum_size.y = 64
	return b

func _intro() -> String:
	if Saga.pass_mode() == "":
		return "The dish follows whatever goes over. There's nothing new to copy."
	var what := "Your message to Lantern: %s." % String(Saga.ENDINGS[Saga.choice()]["short"]) if _sending and Saga.ENDINGS.has(Saga.choice()) else "A satellite is about to rise on the dashed line."
	return what + " Drag on the sky chart to turn the dish. The motors are slow, so lead it a little."

func _say(text: String, color := UITheme.TEXT) -> void:
	state_l.text = text
	state_l.add_theme_color_override("font_color", color)

func start_pass() -> void:
	if running or Saga.pass_mode() == "":
		return
	if used:
		ResourceManager.pass_time(SatPass.ORBIT_MIN)
	used = true
	running = true
	t = 0.0
	_best = -99.0
	plot.pass_n = Saga.pass_number()
	plot.dish = SatPass.chord(plot.pass_n)[0] * 0.9
	plot.target = plot.dish
	plot.show_sat = true
	AudioManager.play_sfx("scan_tick", -4.0)
	_say("It's up. Stay on it.")
	_refresh()

func _process(delta: float) -> void:
	if running:
		step(minf(delta, 0.1))

## One slice of the pass (called every frame, and by the tests).
func step(delta: float) -> void:
	if not running or _closing:
		return
	t += delta
	plot.sat = SatPass.sky(plot.pass_n, t)
	plot.dish = SatPass.slew(plot.dish, plot.target, delta)
	if auto_tune:
		tune = SatPass.doppler_khz(t)
		tune_slider.set_value_no_signal(tune)
	var s := SatPass.snr(plot.pass_n, t, plot.dish, tune)
	var was := plot.locked
	plot.locked = s >= SatPass.LOCK_SNR
	if plot.locked and not was:
		AudioManager.play_sfx("signal_lock", -8.0)
	_best = maxf(_best, s)
	snr_bar.value = clampf((s + 10.0) / 35.0 * 100.0, 0.0, 100.0)
	snr_l.text = "Signal %.0f dB  ·  %s" % [maxf(s, -20.0), "locked" if plot.locked else "needs %d dB" % int(SatPass.LOCK_SNR)]
	snr_l.add_theme_color_override("font_color", UITheme.GOOD if plot.locked else UITheme.WARN)
	if plot.locked:
		# Tuning by hand squeezes out the last of the bandwidth.
		if Saga.pass_lock(delta * (1.0 if auto_tune else 1.25)):
			running = false
			close_panel()
			return
	elif t > 6.0:
		if SatPass.angle_between(plot.sat, plot.dish) > SatPass.BEAMWIDTH * 0.6:
			_say("The dish is off the satellite. Drag ahead of it along the dashed line.", UITheme.WARN)
		elif absf(tune - SatPass.doppler_khz(t)) > SatPass.TUNE_WIDTH_KHZ * 0.7:
			_say("The pitch has slid away. %s." % ("Tune down" if tune > SatPass.doppler_khz(t) else "Tune up"), UITheme.WARN)
	if plot.locked:
		_say("Good copy. Stay with it.", UITheme.GOOD)
	if t >= SatPass.DURATION:
		_end_pass()
	_refresh_live()
	plot.queue_redraw()

func _end_pass() -> void:
	running = false
	plot.show_sat = false
	plot.locked = false
	Saga.pass_over()
	plot.pass_n = Saga.pass_number()
	plot.dish = SatPass.chord(plot.pass_n)[0] * 0.9
	plot.target = plot.dish
	_say("It's gone below the horizon. %s Another comes over in about an hour and a half." % ("What you have so far is kept." if Saga.pass_progress() > 0.0 else "Nothing got through this time."), UITheme.YELLOW)
	_refresh()

func _refresh_live() -> void:
	tune_l.text = "Tuning %+.1f kHz%s" % [tune, "  ·  automatic" if auto_tune else ""]
	prog_bar.value = Saga.pass_progress() * 100.0
	prog_l.text = "%s %d%%%s" % ["Sent" if _sending else "Copied", int(Saga.pass_progress() * 100.0), "  ·  %d s left" % int(SatPass.DURATION - t) if running else ""]

func _refresh() -> void:
	_refresh_live()
	auto_btn.text = "Tuning: automatic" if auto_tune else "Tuning: by hand (25% faster)"
	tune_slider.editable = not auto_tune
	start_btn.disabled = running or Saga.pass_mode() == ""
	start_btn.text = "Tracking..." if running else ("Wait for the next pass (%d min)" % int(SatPass.ORBIT_MIN) if used else ("Begin the transmission" if _sending else "Track the next pass"))
	plot.queue_redraw()
