## The field scanner: a wideband receiver covering FM, VHF and UHF with
## selectable filters, a spectrum and waterfall, signal recording and
## identification, and a direction finder for the handheld Yagi.
## args.lab = true plugs it into the workshop antenna instead (no bearings).
extends GamePanel

signal station_requested(panel: String, args: Dictionary)
signal return_requested

const MIX_RATE := 16000.0

var lab_mode := false
var tab := "listen"
var spectrum: SpectrumView
var dial: DfDial
var band_row: HBoxContainer
var filter_row: HBoxContainer
var span_row: HBoxContainer
var tune_row: HBoxContainer
var freq_label: Label
var station_label: Label
var smeter: ProgressBar
var sinr_label: Label
var quality_label: Label
var noise_label: Label
var rx_label: Label
var tab_row: HBoxContainer
var tab_box: VBoxContainer
var transcript: Label
var record_btn: Button
var record_bar: ProgressBar
var rec_list: VBoxContainer
var result_label: Label
var bearing_list: VBoxContainer
var estimate_label: Label
var _current: Dictionary = {}
var _t := 0.0
var _spec_t := 0.0
var _text_t := 0.0
var _text_pos := 0
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _phase := 0.0
var _phase2 := 0.0
var _env := 0.0
var _env_target := 0.0
var _audio_t := 0.0

func _ready() -> void:
	lab_mode = bool(args.get("lab", false))
	tab = String(args.get("tab", "listen"))
	if lab_mode:
		tab = "listen"
	setup("Field Scanner", "Workshop antenna feed" if lab_mode else "Handheld Yagi · %s" % RfManager.area_name(Travel.area()).capitalize())
	var v := UITheme.vbox(8)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(v)
	# Row 1: band, filter, span
	var r1 := UITheme.hbox(14)
	v.add_child(r1)
	band_row = UITheme.hbox(6)
	filter_row = UITheme.hbox(6)
	span_row = UITheme.hbox(6)
	for pair in [["BAND", band_row], ["FILTER", filter_row], ["VIEW", span_row]]:
		var box := UITheme.hbox(6)
		box.add_child(UITheme.label(pair[0], 13, UITheme.DIM))
		box.add_child(pair[1])
		r1.add_child(box)
	# Row 2: frequency and meters
	var r2 := UITheme.hbox(14)
	v.add_child(r2)
	var fcard := UITheme.card(Color(0.02, 0.04, 0.06), Color(1.0, 0.62, 0.22, 0.6), 12)
	fcard.custom_minimum_size = Vector2(330, 0)
	var fv := UITheme.vbox(0)
	fcard.add_child(fv)
	freq_label = UITheme.label("", 36, UITheme.ORANGE)
	fv.add_child(freq_label)
	station_label = UITheme.label("", 16, UITheme.CYAN, true)
	fv.add_child(station_label)
	r2.add_child(fcard)
	var meters := UITheme.vbox(4)
	meters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(meters)
	smeter = UITheme.bar(UITheme.GOOD, 0, 20)
	meters.add_child(smeter)
	var mrow := UITheme.hbox(18)
	sinr_label = UITheme.label("", 18, UITheme.TEXT)
	quality_label = UITheme.label("", 20, UITheme.TEXT)
	mrow.add_child(sinr_label)
	mrow.add_child(quality_label)
	meters.add_child(mrow)
	noise_label = UITheme.label("", 14, UITheme.DIM, true)
	meters.add_child(noise_label)
	rx_label = UITheme.label("", 14, UITheme.DIM, true)
	meters.add_child(rx_label)
	# Row 3: tuning
	tune_row = UITheme.hbox(6)
	v.add_child(tune_row)
	# Row 4: spectrum and tabs
	var mid := UITheme.hbox(10)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mid)
	spectrum = SpectrumView.new()
	spectrum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spectrum.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spectrum.tune_requested.connect(_tune)
	mid.add_child(spectrum)
	var right := UITheme.card(Color(0.02, 0.04, 0.06), UITheme.BORDER, 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rv := UITheme.vbox(6)
	right.add_child(rv)
	tab_row = UITheme.hbox(6)
	rv.add_child(tab_row)
	tab_box = UITheme.vbox(6)
	tab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(tab_box)
	mid.add_child(right)
	_rebuild_controls()
	_build_tab()
	_start_audio()
	EventBus.rf_changed.connect(_on_rf_changed)
	_update(true)

func _rx() -> Dictionary:
	return RfManager.lab_rx() if lab_mode else RfManager.scanner_rx()

func _on_rf_changed() -> void:
	if not is_inside_tree():
		return
	_refresh_lists()

# ------------------------------------------------------------ controls

func _choice(row: HBoxContainer, items: Array, current: String, cb: Callable, enabled: Callable = Callable()) -> void:
	UITheme.clear(row)
	for it in items:
		var b := UITheme.button(it[1], func(): cb.call(it[0]), 96, String(it[0]) == current)
		b.custom_minimum_size.y = 52
		if enabled.is_valid():
			b.disabled = not enabled.call(it[0])
		row.add_child(b)

func _rebuild_controls() -> void:
	var bands: Array = []
	for b in RfSources.BAND_ORDER:
		bands.append([b, RfSources.BANDS[b]["short"]])
	_choice(band_row, bands, RfManager.band(), func(b):
		RfManager.set_band(b)
		_after_band())
	var legacy: bool = RfSources.band(RfManager.band()).get("legacy", false)
	var filters: Array = []
	for f in RfSources.FILTER_ORDER:
		filters.append([f, RfSources.FILTERS[f]["short"]])
	_choice(filter_row, filters, RfManager.filter_id(), func(f):
		RfManager.set_filter(f)
		_rebuild_controls()
		_update(true), func(_f): return not legacy)
	var spans := [["0", "Band"], ["1", "2 MHz"], ["2", "200 kHz"]]
	_choice(span_row, spans, str(int(RfManager.settings.get("span", 0))), func(s):
		RfManager.set_span(int(s))
		_rebuild_controls()
		_update(true), func(s): return RfManager.span_allowed(int(s)))
	UITheme.clear(tune_row)
	var step := float(RfSources.band(RfManager.band())["step"])
	var steps: Array = [[-1.0, "<< 1 MHz"], [-0.1, "< 100k"]]
	if step < 0.1:
		steps.append([-step, "< %dk" % int(roundf(step * 1000.0))])
		steps.append([step, "%dk >" % int(roundf(step * 1000.0))])
	steps.append_array([[0.1, "100k >"], [1.0, "1 MHz >>"]])
	for s in steps:
		var b := UITheme.button(s[1], func(): _tune(RfManager.freq() + s[0]), 104)
		b.custom_minimum_size.y = 56
		tune_row.add_child(b)
	var scan := UITheme.button("SCAN >", _scan, 130, true)
	scan.custom_minimum_size.y = 56
	tune_row.add_child(scan)

func _after_band() -> void:
	_rebuild_controls()
	_text_pos = 0
	_update(true)

func _tune(f: float) -> void:
	RfManager.set_freq(f)
	AudioManager.play_sfx("scan_tick", -14.0, 0.2)
	_text_pos = 0
	if RfManager.recording_id() != "":
		RfManager.cancel_recording()
		_result("Recording stopped: you retuned.")
	_update(true)

func _scan() -> void:
	var f := RfManager.freq()
	var best := INF
	var first := INF
	var rx := _rx()
	for s in RfManager.spectrum_signals(rx):
		if float(s["snr"]) < 0.0:
			continue
		var fs := float(s["freq"])
		first = minf(first, fs)
		if fs > f + 0.0001 + float(RfSources.band(RfManager.band())["step"]) / 2.0 and fs < best:
			best = fs
	if best == INF:
		best = first
	if best == INF:
		EventBus.toast.emit("Scan found nothing above the noise on this band.", "info")
		return
	_tune(best)
	AudioManager.play_sfx("signal_lock", -6.0)

# ------------------------------------------------------------ tabs

func _build_tab() -> void:
	UITheme.clear(tab_row)
	for t in [["listen", "Listen & record"], ["df", "Direction finder"]]:
		var b := UITheme.button(t[1], func():
			tab = t[0]
			_build_tab(), 0, tab == t[0])
		b.custom_minimum_size.y = 50
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if t[0] == "df" and lab_mode:
			b.disabled = true
		tab_row.add_child(b)
	UITheme.clear(tab_box)
	transcript = null
	dial = null
	rec_list = null
	bearing_list = null
	if tab == "df":
		_build_df()
	else:
		_build_listen()
	_refresh_lists()

func _build_listen() -> void:
	transcript = UITheme.label("", 15, Color(0.7, 1.0, 0.8), true)
	transcript.custom_minimum_size.y = 40
	tab_box.add_child(transcript)
	var row := UITheme.hbox(8)
	tab_box.add_child(row)
	record_btn = UITheme.button("Record 4 s", _record, 150, true)
	record_btn.custom_minimum_size.y = 48
	row.add_child(record_btn)
	record_bar = UITheme.bar(UITheme.BAD, 0, 16)
	record_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	record_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(record_bar)
	result_label = UITheme.label("", 14, UITheme.TEXT, true)
	tab_box.add_child(result_label)
	rec_list = UITheme.vbox(4)
	var sc := UITheme.scroll(rec_list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_box.add_child(sc)

func _build_df() -> void:
	var h := UITheme.hbox(8)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_box.add_child(h)
	dial = DfDial.new()
	dial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dial.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dial.size_flags_stretch_ratio = 1.1
	dial.set_bearing(RfManager.bearing())
	dial.bearing_changed.connect(func(d):
		RfManager.set_bearing(d)
		_update(false))
	h.add_child(dial)
	var side := UITheme.vbox(6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(side)
	var turn := UITheme.hbox(6)
	side.add_child(turn)
	for d in [[-5.0, "< 5°"], [5.0, "5° >"]]:
		var b := UITheme.button(d[1], func():
			RfManager.set_bearing(RfManager.bearing() + d[0])
			dial.set_bearing(RfManager.bearing())
			_update(false), 80)
		b.custom_minimum_size.y = 52
		turn.add_child(b)
	var sw := UITheme.button("Sweep", _sweep, 90)
	sw.custom_minimum_size.y = 52
	turn.add_child(sw)
	var take := UITheme.button("Take bearing", _take_bearing, 0, true)
	take.custom_minimum_size.y = 52
	side.add_child(take)
	result_label = UITheme.label("", 14, UITheme.TEXT, true)
	side.add_child(result_label)
	bearing_list = UITheme.vbox(4)
	var sc := UITheme.scroll(bearing_list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(sc)
	estimate_label = UITheme.label("", 14, UITheme.CYAN, true)
	side.add_child(estimate_label)
	var mp := UITheme.button("Show on city map", func():
		close_panel()
		station_requested.emit("travel", {}), 0)
	mp.custom_minimum_size.y = 48
	side.add_child(mp)

func _result(t: String, good := true) -> void:
	if result_label and is_instance_valid(result_label):
		result_label.text = t
		result_label.add_theme_color_override("font_color", UITheme.TEXT if good else UITheme.WARN)

func _refresh_lists() -> void:
	if rec_list and is_instance_valid(rec_list):
		UITheme.clear(rec_list)
		if RfManager.recordings.is_empty():
			rec_list.add_child(UITheme.label("No recordings yet. Tune to a signal and record it.", 14, UITheme.DIM, true))
		for id in RfManager.recordings.keys():
			var r: Dictionary = RfManager.recordings[id]
			var row := UITheme.hbox(6)
			var done := RfManager.identified.has(id)
			var lbl := UITheme.label("%s · %s MHz · %.0f dB" % [RfManager.source_name(id), RfSources._fmt(float(r["freq"])), float(r["quality"])], 14, UITheme.GOOD if done else UITheme.TEXT, true)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var b := UITheme.button("Identified" if done else "Identify", func():
				var res := RfManager.identify(id)
				_result(String(res["text"]), bool(res["ok"]))
				_refresh_lists(), 120)
			b.custom_minimum_size.y = 44
			b.disabled = done
			row.add_child(b)
			rec_list.add_child(row)
	if bearing_list and is_instance_valid(bearing_list):
		UITheme.clear(bearing_list)
		var id := String(_current.get("id", ""))
		if id == "" or id == "carrier":
			bearing_list.add_child(UITheme.label("Tune to a signal. Turn the antenna (drag the dial) to the loudest direction, then take a bearing.", 14, UITheme.DIM, true))
			if estimate_label:
				estimate_label.text = ""
			if dial:
				dial.marks = []
			return
		var list: Array = RfManager.bearings.get(id, [])
		var marks: Array = []
		bearing_list.add_child(UITheme.label(RfManager.source_name(id), 15, UITheme.CYAN))
		if list.is_empty():
			bearing_list.add_child(UITheme.label("No bearings on this signal yet.", 14, UITheme.DIM, true))
		for b in list:
			var row := UITheme.hbox(6)
			var lbl := UITheme.label("%03d° from %s" % [int(b["bearing"]), RfManager.area_name(String(b["area"]))], 14, UITheme.TEXT, true)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var del := UITheme.button("Remove", func(): RfManager.delete_bearing(id, String(b["area"])), 90)
			del.custom_minimum_size.y = 44
			row.add_child(del)
			bearing_list.add_child(row)
			if String(b["area"]) == Travel.area():
				marks.append(float(b["bearing"]))
		if dial:
			dial.marks = marks
			dial.queue_redraw()
		if estimate_label:
			var est := RfManager.estimate(id)
			if RfManager.located(id):
				estimate_label.text = "Located: %s." % RfManager.area_name(String(RfSources.source(id).get("district", "")))
			elif est.get("ok", false):
				estimate_label.text = "Lines cross near %s (about %d m across)." % [RfManager.area_name(RfManager.nearest_district(est["pos"])), int(est["radius"]) * 2]
			else:
				estimate_label.text = "Needs bearings from two places." if list.size() < 2 else "The bearings don't cross well yet."

func _record() -> void:
	if RfManager.recording_id() != "":
		RfManager.cancel_recording()
		_result("Recording stopped.")
		return
	if not RfManager.start_recording(_current):
		_result("Nothing clear enough to record here.", false)
		return
	_result("Recording %s..." % RfManager.source_name(String(_current["id"])))

func _sweep() -> void:
	if dial == null:
		return
	dial.sweep = RfManager.sweep(_rx(), RfManager.freq(), 10.0)
	dial.queue_redraw()
	var best := 0
	for i in dial.sweep.size():
		if float(dial.sweep[i]) > float(dial.sweep[best]):
			best = i
	if float(dial.sweep[best]) <= -10.0:
		_result("Nothing above the noise in any direction.", false)
	elif Skills.has("rf_peak"):
		var pk := RfManager.peak_bearing(_rx(), RfManager.freq())
		RfManager.set_bearing(pk)
		dial.set_bearing(RfManager.bearing())
		_update(false)
		_result("Peak at %03d°. The antenna is pointed there; take the bearing." % int(pk))
	else:
		_result("Strongest near %03d°. Fine-tune with the dial, then take the bearing." % (best * 10))

func _take_bearing() -> void:
	var res := RfManager.take_bearing()
	_result(String(res["text"]), bool(res["ok"]))
	if res["ok"]:
		AudioManager.play_sfx("signal_lock", -8.0)
	_refresh_lists()

# ------------------------------------------------------------ live update

func _update(full: bool) -> void:
	var rx := _rx()
	var bd := RfSources.band(RfManager.band())
	var f := RfManager.freq()
	var span := RfManager.span_range()
	spectrum.set_range(span.x, span.y, float(bd["step"]))
	spectrum.tuned = f
	spectrum.filter_mhz = 0.0 if bd.get("legacy", false) else RfManager.filter_hz() / 1e6
	if full or _spec_t <= 0.0:
		spectrum.signals = RfManager.spectrum_signals(rx)
	var prev := String(_current.get("id", ""))
	_current = RfManager.reception(rx, f)
	RfManager.note_reception(_current)
	freq_label.text = "%s MHz" % RfSources._fmt(f)
	var nf := float(rx.get("noise_figure_db", 7.0))
	var bw := 25000.0 if bd.get("legacy", false) else RfManager.filter_hz()
	var n := RfManager.noise_dbm(rx, bw)
	if _current.is_empty():
		station_label.text = "No signal"
		sinr_label.text = "SINR  --"
		quality_label.text = "Static"
		quality_label.add_theme_color_override("font_color", UITheme.DIM)
		smeter.value = randf_range(2, 8)
		noise_label.text = "Noise floor %.0f dBm in %s." % [n, RfSources.FILTERS[RfManager.filter_id()]["name"] if not bd.get("legacy", false) else "a 25 kHz channel"]
	else:
		var eff := float(_current["eff"])
		var name := RfManager.source_name(String(_current["id"]))
		if _current.get("no_bearing", false):
			name = "UNKNOWN CARRIER · same strength everywhere"
		station_label.text = "%s · %s" % [name, RfSources.MODES[RfManager.mode_of(String(_current["id"]))]["name"]]
		if eff > 60.0:
			sinr_label.text = "SINR > 60 dB   %.0f dBm" % float(_current["pr"])
		else:
			sinr_label.text = "SINR %.1f dB   %.0f dBm" % [eff, float(_current["pr"])]
		quality_label.text = SignalSimulator.quality_name(eff)
		quality_label.add_theme_color_override("font_color", SignalSimulator.quality_color(eff))
		smeter.value = clampf((float(_current["pr"]) + 130.0) / 70.0 * 100.0, 0.0, 100.0)
		var it := float(_current.get("interference", -999.0))
		var note := "Noise %.0f dBm" % n
		if it > -300.0:
			note += ", interference %.0f dBm in the filter" % it
		if _current.get("nearby_interferer", false) and eff < 8.0:
			note += ". Another transmitter is close by: try the narrow filter or tune a few kHz off."
		elif float(_current.get("frac", 1.0)) < 0.6:
			note += ". The filter only passes part of this wide signal."
		if float(_current["pr"]) > -40.0:
			note += ". Very close: the front end is near overload"
		noise_label.text = note + "."
	rx_label.text = ("Antenna: %s. Sensitivity %.0f dBm (noise figure %.1f dB)." % [NetworkManager.active_rx_name(), n + 3.0, nf]) if lab_mode \
		else ("Yagi %.1f dBi pointing %03d°. Sensitivity %.0f dBm (noise figure %.1f dB)." % [RfManager.df_gain(), int(RfManager.bearing()), n + 3.0, nf])
	if String(_current.get("id", "")) != prev:
		_text_pos = 0
		_refresh_lists()

func _process(delta: float) -> void:
	if not is_instance_valid(freq_label):
		return
	_t += delta
	_spec_t -= delta
	if _t >= 0.25:
		var step := _t
		_t = 0.0
		var refresh := _spec_t <= 0.0
		_update(false)
		if refresh:
			_spec_t = 0.5
		var st := RfManager.record_step(_current, step, Travel.HOME if lab_mode else Travel.area())
		match st:
			"saved":
				_result("Recording saved. Identify it below.")
				AudioManager.play_sfx("signal_lock", -8.0)
				_refresh_lists()
			"lost":
				_result("Signal lost: the recording was dropped.", false)
	if record_bar and is_instance_valid(record_bar):
		record_bar.value = RfManager.recording_progress() * 100.0
		record_btn.text = "Stop" if RfManager.recording_id() != "" else "Record 4 s"
	_text_t += delta
	if _text_t > 0.09 and transcript and is_instance_valid(transcript):
		_text_t = 0.0
		_text_pos += 1
		_update_transcript()
	_feed_audio()

func _update_transcript() -> void:
	if _current.is_empty():
		transcript.text = "(hiss)"
		return
	var id := String(_current["id"])
	var full := RfManager.transcript(id)
	if full == "":
		full = String(load("res://scripts/ui/radio_panel.gd").TRANSCRIPTS.get(id, ""))
	if full == "":
		transcript.text = "(rushing noise, no modulation)" if RfManager.mode_of(id) == "noise" else "(unmodulated carrier)"
		return
	var eff := float(_current.get("eff", -30.0))
	var garble := clampf(1.0 - (eff + 6.0) / 22.0, 0.0, 0.97)
	var start := _text_pos % full.length()
	var text := ""
	for i in 100:
		var ch := full[(start + i) % full.length()]
		if ch != " " and randf() < garble:
			ch = "#%&*~/\\.-"[randi() % 9]
		text += ch
	transcript.text = text

# ------------------------------------------------------------ audio

func _start_audio() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "SFX"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.2
	_player.stream = gen
	_player.volume_db = -8.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback()

func _stop_audio() -> void:
	if _player:
		_player.stop()
		_player.queue_free()
		_player = null
		_playback = null

func _feed_audio() -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	var id := String(_current.get("id", ""))
	var mode := RfManager.mode_of(id) if id != "" else ""
	var eff := float(_current.get("eff", -30.0))
	var q := clampf((eff + 6.0) / 26.0, 0.0, 1.0)
	var noise_amp := lerpf(0.22, 0.03, q)
	var sig_amp := q * 0.35
	var dt := 1.0 / MIX_RATE
	for i in frames:
		_audio_t += dt
		var s := randf_range(-1.0, 1.0) * noise_amp
		match mode:
			"morse":
				var on := fmod(_audio_t * 6.0, 1.0) < (0.75 if fmod(_audio_t, 1.6) < 0.9 else 0.25) and fmod(_audio_t, 3.2) < 2.4
				_phase = fmod(_phase + 780.0 * dt, 1.0)
				s += sin(_phase * TAU) * sig_amp if on else 0.0
			"data":
				var burst := fmod(_audio_t, 1.5) < 0.35
				var bit := int(_audio_t * 600.0) % 3 == 0
				_phase = fmod(_phase + (1200.0 if bit else 2200.0) * dt, 1.0)
				s += (sin(_phase * TAU) * sig_amp) if burst else 0.0
			"noise":
				s += randf_range(-1.0, 1.0) * sig_amp * (0.6 + 0.4 * sin(_audio_t * TAU * 100.0))
			"voice":
				if randf() < 0.0006:
					_env_target = randf_range(0.2, 1.0) if _env_target < 0.1 else 0.0
				_env = lerpf(_env, _env_target, 0.002)
				_phase = fmod(_phase + 180.0 * dt, 1.0)
				_phase2 = fmod(_phase2 + (700.0 + 220.0 * sin(_audio_t * 3.0)) * dt, 1.0)
				s += ((_phase * 2.0 - 1.0) * 0.5 + sin(_phase2 * TAU) * 0.5) * sig_amp * _env
		_playback.push_frame(Vector2(s, s))

func close_panel() -> void:
	RfManager.cancel_recording()
	_stop_audio()
	super.close_panel()
