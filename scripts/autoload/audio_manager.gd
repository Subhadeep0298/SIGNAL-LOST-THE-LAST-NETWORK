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
	_set_bus_linear("Music", Settings.music_volume)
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

func play_sfx(sound_name: String, volume_db := 0.0, pitch_var := 0.0) -> void:
	var stream := get_stream(sound_name)
	if stream == null:
		return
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
	var old := _music_a if _music_a.playing else null
	var newp := _music_b if old == _music_a else _music_a
	if old == null:
		newp = _music_a
	if old:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, fade)
		tw.tween_callback(old.stop)
	if stream:
		newp.stream = stream
		newp.volume_db = -40.0
		newp.play()
		var tw2 := create_tween()
		tw2.tween_property(newp, "volume_db", -6.0, fade)

func stop_music(fade := 1.5) -> void:
	_current_music = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -40.0, fade)
			tw.tween_callback(p.stop)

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
		var tw := create_tween()
		tw.tween_property(p, "volume_db", linear_to_db(maxf(target, 0.0001)), fade)
		if target <= 0.001:
			tw.tween_callback(p.stop)

func stop_all_ambient() -> void:
	var off := {}
	for k in _ambient.keys():
		off[k] = 0.0
	set_ambient(off, 1.0)
