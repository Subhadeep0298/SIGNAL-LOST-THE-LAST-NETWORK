## Communication lab radio: tune the homebuilt receiver, read the spectrum,
## decode transmissions, and (once linked) call settlements.
extends GamePanel

const TRANSCRIPTS := {
	"carrier": "...  . . .   - - -   . . .     7 . 3 . 1 . 2     . . .   - - -   . . .     7 . 3 . 1 . 2  ...",
	"harbor": "...this is Harbor Settlement calling on ninety-eight point six... anyone receiving... we are forty-one people at the ferry terminal... we need water filters and medicine... we will call again on the hour...  ",
	"harbor_linked": "Harbor-1 here. Channel open, standing by. Tell us when you need us.  ",
	"eas": "THIS IS THE EMERGENCY ALERT SYSTEM. A COMMUNICATIONS EMERGENCY IS IN EFFECT FOR THE CITY. REMAIN INDOORS. CONSERVE WATER AND FUEL. EMERGENCY SERVICES CANNOT BE REACHED BY PHONE. THIS IS NOT A TEST.  ",
}

var freq := 98.0
## Receiver IF bandwidth (Hz), saved with the world.
var bw_hz := RFMath.REF_BW_HZ
var bw_btn: Button
var _rng := RandomNumberGenerator.new()
var _fade_db := 0.0
var freq_label: Label
var smeter: ProgressBar
var snr_label: Label
var quality_label: Label
var via_label: Label
var transcript: Label
var station_label: Label
var spectrum: SpectrumView
var call_btn: Button
var main_box: VBoxContainer
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _phase := 0.0
var _phase2 := 0.0
var _env := 0.0
var _env_target := 0.0
var _audio_t := 0.0
var _text_t := 0.0
var _text_pos := 0
var _listen_t := 0.0
var _listen_id := ""
var _current: Dictionary = {}
var _signals: Array = []
var _refresh_t := 0.0
const MIX_RATE := 16000.0
const CARRIER_PATTERN := [0.1, 0.1, 0.1, 0.1, 0.1, 0.25, 0.3, 0.1, 0.3, 0.1, 0.3, 0.25, 0.1, 0.1, 0.1, 0.1, 0.1]

func _ready() -> void:
	setup("Communication Lab", "Receiver · spectrum analyser · RF front end")
	main_box = UITheme.vbox(10)
	main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(main_box)
	freq = float(GameState.world.get("radio_freq", 98.0))
	bw_hz = float(GameState.world.get("radio_bw", RFMath.REF_BW_HZ))
	_build()
	EventBus.network_changed.connect(_maybe_rebuild)
	EventBus.power_changed.connect(_maybe_rebuild)

var _sig := ""
func _signature() -> String:
	return "%s|%s|%s" % [ResourceManager.circuit_on("comms"), WorkshopManager.has_installed("receiver"), InventoryManager.total_count("fm_receiver")]

func _maybe_rebuild() -> void:
	if _signature() != _sig:
		_build()
	else:
		_refresh_signals()
		_update_reception()

func _build() -> void:
	if not is_inside_tree():
		return
	_sig = _signature()
	freq_label = null
	UITheme.clear(main_box)
	_stop_audio()
	spectrum = null
	if not ResourceManager.circuit_on("comms"):
		_message("NO POWER", "The communication lab is dark. Restore power and make sure the COMMS circuit is enabled at the power station.")
		return
	if not WorkshopManager.has_installed("receiver"):
		var v := _message("NO WORKING RECEIVER", "The old receiver is burned out. Build the FM Receiver at the electronics bench, then install it here.")
		if InventoryManager.total_count("fm_receiver") > 0:
			v.add_child(UITheme.button("Install Homebuilt FM Receiver", func():
				if InventoryManager.count("fm_receiver") == 0:
					InventoryManager.retrieve("fm_receiver", 1)
				if WorkshopManager.install("receiver", "fm_receiver"):
					AudioManager.play_sfx("power_on")
					EventBus.toast.emit("Receiver installed. Tune it up.", "item")
					_build(), 0, true))
		return
	_build_radio()

func _message(title: String, text: String) -> VBoxContainer:
	var c := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 24)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := UITheme.vbox(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	v.add_child(UITheme.label(title, 28, UITheme.WARN))
	v.add_child(UITheme.label(text, 19, UITheme.TEXT, true))
	main_box.add_child(c)
	return v

func _build_radio() -> void:
	var top := UITheme.hbox(16)
	main_box.add_child(top)
	# Frequency readout
	var fcard := UITheme.card(Color(0.02, 0.04, 0.06), Color(1.0, 0.62, 0.22, 0.6), 16)
	fcard.custom_minimum_size = Vector2(330, 0)
	var fv := UITheme.vbox(0)
	fcard.add_child(fv)
	fv.add_child(UITheme.label("TUNED FREQUENCY", 14, UITheme.DIM))
	freq_label = UITheme.label("", 52, UITheme.ORANGE)
	fv.add_child(freq_label)
	station_label = UITheme.label("", 16, UITheme.CYAN)
	fv.add_child(station_label)
	top.add_child(fcard)
	# Meters
	var meters := UITheme.vbox(6)
	meters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(meters)
	meters.add_child(UITheme.label("SIGNAL STRENGTH (S-meter)", 14, UITheme.DIM))
	smeter = UITheme.bar(UITheme.GOOD, 0, 22)
	meters.add_child(smeter)
	var row := UITheme.hbox(20)
	snr_label = UITheme.label("", 18, UITheme.TEXT)
	quality_label = UITheme.label("", 22, UITheme.TEXT)
	row.add_child(snr_label)
	row.add_child(quality_label)
	meters.add_child(row)
	via_label = UITheme.label("", 15, UITheme.DIM, true)
	meters.add_child(via_label)
	# Tuning controls (wrap onto two rows on narrow screens)
	var tune := HFlowContainer.new()
	tune.add_theme_constant_override("h_separation", 8)
	tune.add_theme_constant_override("v_separation", 8)
	main_box.add_child(tune)
	for d in [[-1.0, "<< 1.0"], [-0.1, "< 0.1"], [0.1, "0.1 >"], [1.0, "1.0 >>"]]:
		tune.add_child(UITheme.button(d[1], func(): _tune(freq + d[0]), 110))
	tune.add_child(UITheme.button("< SCAN", func(): _scan(-1), 130, true))
	tune.add_child(UITheme.button("SCAN >", func(): _scan(1), 130, true))
	bw_btn = UITheme.button("", _cycle_bandwidth, 230)
	tune.add_child(bw_btn)
	_update_bw_btn()
	call_btn = UITheme.button("CALL HARBOR", _call, 200, true)
	call_btn.visible = NetworkManager.link_established("harbor")
	tune.add_child(call_btn)
	# Spectrum + transcript
	var mid := UITheme.hbox(12)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_box.add_child(mid)
	spectrum = SpectrumView.new()
	spectrum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spectrum.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spectrum.size_flags_stretch_ratio = 1.4
	spectrum.tune_requested.connect(_tune)
	spectrum.bw_hz = bw_hz
	mid.add_child(spectrum)
	var tcard := UITheme.card(Color(0.02, 0.04, 0.06), UITheme.BORDER, 14)
	tcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tv := UITheme.vbox(6)
	tcard.add_child(tv)
	tv.add_child(UITheme.label("DECODED AUDIO", 14, UITheme.DIM))
	transcript = UITheme.label("", 19, Color(0.7, 1.0, 0.8), true)
	transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tv.add_child(transcript)
	tv.add_child(UITheme.label("Tap or drag on the spectrum to tune. Peaks are transmissions.", 14, UITheme.DIM, true))
	mid.add_child(tcard)
	_start_audio()
	_refresh_signals()
	_tune(freq)

func _refresh_signals() -> void:
	_signals = NetworkManager.radio_signals()
	if spectrum:
		spectrum.signals = _signals

func _tune(f: float) -> void:
	freq = clampf(snappedf(f, 0.1), 88.0, 108.0)
	GameState.world["radio_freq"] = freq
	AudioManager.play_sfx("scan_tick", -14.0, 0.2)
	_text_pos = 0
	_listen_t = 0.0
	_update_reception()

## Sweeps the band in 0.1 MHz steps through the receiver's filter and stops
## on the first peak above the squelch (RFMath.scan).
func _scan(direction := 1) -> void:
	var f := RFMath.scan(_signals, freq, direction, bw_hz)
	if f >= 0.0:
		_tune(f)
		AudioManager.play_sfx("signal_lock", -6.0)
	else:
		EventBus.toast.emit("Scan found nothing above the noise.", "info")

func _cycle_bandwidth() -> void:
	var i := 0
	for k in RFMath.BANDWIDTHS.size():
		if is_equal_approx(RFMath.BANDWIDTHS[k][0], bw_hz):
			i = k
	bw_hz = RFMath.BANDWIDTHS[(i + 1) % RFMath.BANDWIDTHS.size()][0]
	GameState.world["radio_bw"] = bw_hz
	if spectrum:
		spectrum.bw_hz = bw_hz
	_update_bw_btn()
	_update_reception()

func _update_bw_btn() -> void:
	if bw_btn == null:
		return
	for b in RFMath.BANDWIDTHS:
		if is_equal_approx(b[0], bw_hz):
			bw_btn.text = "BW: " + b[1]

## Strongest signal near the tuned frequency through the receiver filter,
## with detuning, bandwidth and interference (RFMath.reception).
func _reception() -> Dictionary:
	return RFMath.reception(_signals, freq, bw_hz)

func _update_reception() -> void:
	if freq_label == null:
		return
	_current = _reception()
	spectrum.tuned = freq
	freq_label.text = "%.1f MHz" % freq
	var eff: float = _current.get("eff", -30.0)
	var pr: float = _current.get("pr", -125.0)
	# Multipath fading makes the needle flutter around the mean (display only).
	if not _current.is_empty():
		_fade_db = RFMath.fade_sample_db(float(_current.get("k_db", -INF)), _rng)
	smeter.value = clampf((pr + _fade_db + 130.0) / 70.0 * 100.0, 0.0, 100.0) if not _current.is_empty() else randf_range(2, 8)
	if _current.is_empty():
		snr_label.text = "SNR  --"
		quality_label.text = "Static"
		quality_label.add_theme_color_override("font_color", UITheme.DIM)
		station_label.text = "No station"
	else:
		snr_label.text = "SINR %.1f dB   %.0f dBm" % [eff, pr]
		quality_label.text = SignalSimulator.quality_name(eff)
		quality_label.add_theme_color_override("font_color", SignalSimulator.quality_color(eff))
		var nm: String = _current["name"]
		if _current["id"] == "carrier":
			nm = "UNKNOWN CARRIER · bearing: none"
		elif _current["id"] == "harbor" and not GameState.has_flag("heard_harbor"):
			nm = "Unidentified voice"
		station_label.text = nm
	var weather_note := ""
	if ResourceManager.weather == "storm":
		weather_note = "  Storm static is raising the noise floor."
	var rf_note := ""
	if not _current.is_empty():
		rf_note = "  Fading: %s." % RFMath.fading_name(float(_current.get("k_db", -INF))).split(" (")[0]
		if not (_current.get("interferers", []) as Array).is_empty():
			rf_note += "  Interference from %s." % ", ".join(_current["interferers"])
	via_label.text = "Antenna: %s.%s%s" % [NetworkManager.active_rx_name(), weather_note, rf_note]
	if call_btn:
		call_btn.visible = NetworkManager.link_established("harbor")

func _process(delta: float) -> void:
	if freq_label == null or not is_instance_valid(freq_label):
		return
	_refresh_t += delta
	if _refresh_t > 1.0:
		_refresh_t = 0.0
		_refresh_signals()
		_update_reception()
	# Transcript reveal with garbling depending on SNR
	_text_t += delta
	if _text_t > 0.09:
		_text_t = 0.0
		_text_pos += 1
		_update_transcript()
	# Discovery: listen long enough to a signal
	var id: String = _current.get("id", "")
	var eff: float = _current.get("eff", -99.0)
	var heard := false
	match id:
		"carrier": heard = eff > 6.0
		"harbor": heard = eff > -5.0
		"eas": heard = eff > 3.0
	if heard and id == _listen_id:
		_listen_t += delta
		if _listen_t > 3.0:
			_discover(id)
	else:
		_listen_id = id if heard else ""
		_listen_t = 0.0
	_feed_audio(delta)

func _update_transcript() -> void:
	if _current.is_empty():
		transcript.text = "(hiss)"
		return
	var key: String = _current["id"]
	if key == "harbor" and NetworkManager.link_established("harbor"):
		key = "harbor_linked"
	var full: String = TRANSCRIPTS.get(key, "")
	if full == "":
		transcript.text = "(unmodulated carrier)"
		return
	var eff: float = _current.get("eff", -30.0)
	var garble := clampf(1.0 - (eff + 6.0) / 22.0, 0.0, 0.97)
	var window := 120
	var start := _text_pos % full.length()
	var text := ""
	for i in window:
		var ch := full[(start + i) % full.length()]
		if ch != " " and randf() < garble:
			ch = "#%&*~/\\.-"[randi() % 9]
		text += ch
	transcript.text = text

func _discover(id: String) -> void:
	match id:
		"carrier":
			GameState.set_flag("heard_carrier")
		"harbor":
			GameState.set_flag("heard_harbor")
		"eas":
			if not GameState.has_flag("heard_eas"):
				GameState.set_flag("heard_eas")
				GameState.add_journal("rec_eas", "Recording: City Hall beacon, 91.5 MHz", "An automated emergency loop on a backup generator: 'remain indoors, conserve water'. Nobody is at the microphone.", "recording")

func _call() -> void:
	if not NetworkManager.link_established("harbor"):
		return
	var a := NetworkManager.analyze_link("harbor")
	if a.get("snr", -99.0) < NetworkManager.LINK_SNR_THRESHOLD - 4.0:
		EventBus.toast.emit("Harbor can't hear you right now (link SNR %.1f dB). Check the tower settings or wait out the storm." % a.get("snr", -99.0), "warning")
		return
	if not GameState.has_flag("dlg_harbor_contact"):
		_tune(98.6)
		close_panel()
		DialogueManager.start("harbor_contact")
	else:
		var lines := ["Harbor-1: Still here. The kids drew a map of your tower.", "Harbor-1: No news from the clinic yet. We keep listening.", "Harbor-1: The carrier counted again at noon. Same numbers."]
		EventBus.toast.emit(lines[randi() % lines.size()], "mission")
		GameState.add_xp("communication", 2)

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

func _feed_audio(_delta: float) -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	var id: String = _current.get("id", "")
	var eff: float = _current.get("eff", -30.0)
	var q := clampf((eff + 6.0) / 26.0, 0.0, 1.0)
	var noise_amp := lerpf(0.22, 0.03, q)
	var sig_amp := q * 0.35
	var dt := 1.0 / MIX_RATE
	for i in frames:
		_audio_t += dt
		var s := randf_range(-1.0, 1.0) * noise_amp
		match id:
			"carrier":
				# Three dits, three dahs, three dits, then a pause: a 4 s cycle.
				var cyc := fmod(_audio_t, 4.0)
				var on := false
				var t := cyc
				var acc := 0.0
				for k in CARRIER_PATTERN.size():
					if t < acc + CARRIER_PATTERN[k]:
						on = k % 2 == 0
						break
					acc += CARRIER_PATTERN[k]
				_phase = fmod(_phase + 820.0 * dt, 1.0)
				s += (sin(_phase * TAU) * sig_amp) if on else 0.0
			"harbor", "eas":
				# Voice-like buzz with a syllable envelope.
				if randf() < 0.0006:
					_env_target = randf_range(0.2, 1.0) if _env_target < 0.1 else 0.0
				_env = lerpf(_env, _env_target, 0.002)
				var f0 := 140.0 if id == "harbor" else 110.0
				_phase = fmod(_phase + f0 * dt, 1.0)
				_phase2 = fmod(_phase2 + (650.0 + 200.0 * sin(_audio_t * 3.0)) * dt, 1.0)
				var buzz := (_phase * 2.0 - 1.0) * 0.5 + sin(_phase2 * TAU) * 0.5
				s += buzz * sig_amp * _env
		_playback.push_frame(Vector2(s, s))

func close_panel() -> void:
	_stop_audio()
	super.close_panel()
