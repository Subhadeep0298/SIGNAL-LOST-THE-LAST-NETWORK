## Music, ambience and sound effects with independent volume buses.
extends Node

const BUSES := ["Music", "SFX", "Ambient"]
const AUDIO_DIR := "res://assets/audio/"

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music: String = ""
var _ambient: Dictionary = {}   # name -> AudioStreamPlayer
var _ambient_targets: Dictionary = {}  # name -> linear volume
var _tweens: Dictionary = {}   # player -> Tween, so a new fade replaces an old one
var _ducked := false
var _last_sfx: Dictionary = {}  # sound -> msec, to stop the same sound stacking

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	# Gentle reverb on SFX for the workshop space.
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx_idx) == 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.35
		rev.wet = 0.12
		AudioServer.add_bus_effect(sfx_idx, rev)
	# Low-pass on the ambience bus, switched on indoors (rain through the roof).
	var amb_idx := AudioServer.get_bus_index("Ambient")
	if AudioServer.get_bus_effect_count(amb_idx) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 900.0
		AudioServer.add_bus_effect(amb_idx, lp)
		AudioServer.set_bus_effect_enabled(amb_idx, 0, false)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	Settings.changed.connect(apply_volumes)
	apply_volumes()

func _make_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func apply_volumes() -> void:
	_set_bus_linear("Music", Settings.music_volume * (0.35 if _ducked else 1.0))
	_set_bus_linear("SFX", Settings.sfx_volume)
	_set_bus_linear("Ambient", Settings.ambient_volume)

func _set_bus_linear(bus: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(idx, v <= 0.001)

func get_stream(sound_name: String, looped := false) -> AudioStream:
	var key := sound_name + ("#loop" if looped else "")
	if _streams.has(key):
		return _streams[key]
	var path := AUDIO_DIR + sound_name + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if looped and s is AudioStreamWAV:
		s = s.duplicate()
		var wav := s as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_streams[key] = s
	return s

func set_ambient_muffled(on: bool) -> void:
	var idx := AudioServer.get_bus_index("Ambient")
	if idx >= 0 and AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.set_bus_effect_enabled(idx, 0, on)

## Lowers the music while the game is paused.
func set_ducked(on: bool) -> void:
	if _ducked == on:
		return
	_ducked = on
	apply_volumes()

func _fade(p: AudioStreamPlayer, to_db: float, t: float, stop_after := false) -> void:
	if _tweens.has(p) and _tweens[p].is_valid():
		_tweens[p].kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, t)
	if stop_after:
		tw.tween_callback(p.stop)
	_tweens[p] = tw

func play_sfx(sound_name: String, volume_db := 0.0, pitch_var := 0.0) -> void:
	var stream := get_stream(sound_name)
	if stream == null:
		return
	# The same sound triggered twice within 40 ms just sounds louder and phased.
	var now := Time.get_ticks_msec()
	if now - int(_last_sfx.get(sound_name, -1000)) < 40:
		return
	_last_sfx[sound_name] = now
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.play()
			return
	# All busy: steal the first player.
	_sfx_pool[0].stream = stream
	_sfx_pool[0].volume_db = volume_db
	_sfx_pool[0].play()

func play_music(track: String, fade := 2.0) -> void:
	if track == _current_music:
		return
	_current_music = track
	var stream := get_stream(track, true)
	# The player that is (or is becoming) audible fades out; the other one takes the new track.
	var old := _music_a if _music_a.playing and (not _music_b.playing or _music_a.volume_db >= _music_b.volume_db) else _music_b
	var newp := _music_b if old == _music_a else _music_a
	if old.playing:
		_fade(old, -40.0, fade, true)
	if stream:
		if not (newp.playing and newp.stream == stream):
			newp.stream = stream
			newp.volume_db = -40.0
			newp.play()
		_fade(newp, -6.0, fade)
	else:
		newp.stop()

func stop_music(fade := 1.5) -> void:
	_current_music = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			_fade(p, -40.0, fade, true)

## Set ambient layer levels, e.g. {"rain_loop": 0.8, "workshop_hum": 0.3}
func set_ambient(layers: Dictionary, fade := 1.5) -> void:
	for layer_name in layers.keys():
		var target: float = layers[layer_name]
		var p: AudioStreamPlayer = _ambient.get(layer_name)
		if p == null:
			var stream := get_stream(layer_name, true)
			if stream == null:
				continue
			p = _make_player("Ambient")
			p.stream = stream
			p.volume_db = -60.0
			_ambient[layer_name] = p
		if target > 0.001 and not p.playing:
			p.play(randf() * 2.0)
		_ambient_targets[layer_name] = target
		_fade(p, linear_to_db(maxf(target, 0.0001)), fade, target <= 0.001)

func stop_all_ambient() -> void:
	var off := {}
	for k in _ambient.keys():
		off[k] = 0.0
	set_ambient(off, 1.0)
