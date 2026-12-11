## Communication infrastructure: nodes, tower configuration and links.
extends Node

const LINK_SNR_THRESHOLD := 10.0
const TOWER_LOCAL := Vector2(14, -25)   # 3D world x/z of the tower
const ANTENNAS := {
	"telescopic": {"name": "Telescopic whip", "gain_dbi": 0.0, "beamwidth_deg": 360.0},
	"omni": {"name": "Tower omni (repaired)", "gain_dbi": 3.0, "beamwidth_deg": 360.0},
	"yagi": {"name": "3-element Yagi", "gain_dbi": 9.0, "beamwidth_deg": 60.0},
}
const MAST_HEIGHTS := [15.0, 20.0, 25.0]
const MAX_TX_W := 10.0

const POLARIZATIONS := {"vertical": 0.0, "horizontal": 90.0}
var tower_config: Dictionary = {"antenna": "omni", "bearing_deg": 0.0, "power_w": 2.0, "height": 15.0, "polarization": "vertical"}
var links: Dictionary = {}          # link_id -> {established: bool}
var _cache: Dictionary = {}

func reset_new_game() -> void:
	tower_config = {"antenna": "omni", "bearing_deg": 0.0, "power_w": 2.0, "height": 15.0, "polarization": "vertical"}
	links = {}
	_cache = {}

func _ready() -> void:
	EventBus.network_changed.connect(func(): _cache.clear())
	EventBus.power_changed.connect(_on_power_changed)
	EventBus.weather_changed.connect(func(_s): _cache.clear())

var _last_tower_online := false
func _on_power_changed() -> void:
	var on := tower_online()
	if on:
		GameState.set_flag("tower_online")
	if on != _last_tower_online:
		_last_tower_online = on
		_cache.clear()
		EventBus.network_changed.emit()

func workshop_pos() -> Vector2:
	return GameState.MAP_ORIGIN

func tower_pos() -> Vector2:
	return GameState.MAP_ORIGIN + TOWER_LOCAL

func tower_repaired() -> bool:
	return GameState.has_flag("tower_repaired")

func yagi_mounted() -> bool:
	return GameState.has_flag("yagi_mounted")

func tower_online() -> bool:
	return tower_repaired() and ResourceManager.circuit_on("tower")

func tower_tx_power_w() -> float:
	return float(tower_config.get("power_w", 2.0)) if tower_repaired() else 0.0

func set_tower_config(key: String, value: Variant) -> void:
	if key == "antenna" and value == "yagi" and not yagi_mounted():
		return
	if key == "power_w":
		value = clampf(float(value), 0.5, MAX_TX_W)
	if key == "height":
		value = float(value)
	if key == "polarization" and not POLARIZATIONS.has(value):
		return
	tower_config[key] = value
	_cache.clear()
	EventBus.network_changed.emit()
	EventBus.power_changed.emit()

func comm_skill_bonus() -> float:
	var bonus := 0.5 * (GameState.skill_level("communication") - 1)
	if ResearchManager.is_researched("semiconductor_tech"):
		bonus += 1.0
	return bonus

func tower_antenna() -> Dictionary:
	var a: Dictionary = ANTENNAS[tower_config["antenna"]].duplicate()
	a["bearing_deg"] = tower_config["bearing_deg"]
	a["pol_deg"] = POLARIZATIONS.get(tower_config.get("polarization", "vertical"), 0.0)
	return a

func tower_tx() -> Dictionary:
	return {"pos": tower_pos(), "height": tower_config["height"], "power_w": tower_config["power_w"],
		"antenna": tower_antenna(), "freq_mhz": 98.6}

func tower_rx() -> Dictionary:
	return {"pos": tower_pos(), "height": tower_config["height"], "antenna": tower_antenna(),
		"bandwidth_hz": 25000.0, "noise_figure_db": maxf(6.0 - comm_skill_bonus(), 3.0)}

func workshop_rx() -> Dictionary:
	return {"pos": workshop_pos(), "height": 5.0, "antenna": ANTENNAS["telescopic"],
		"bandwidth_hz": 25000.0, "noise_figure_db": maxf(7.0 - comm_skill_bonus(), 3.0)}

## Receiver currently feeding the comm lab: tower antenna via coax if online.
func active_rx() -> Dictionary:
	return tower_rx() if tower_online() else workshop_rx()

func active_rx_name() -> String:
	return "Tower antenna (%s, %d m)" % [ANTENNAS[tower_config["antenna"]]["name"], int(tower_config["height"])] if tower_online() else "Rooftop whip (5 m)"

func location_tx(loc: LocationData) -> Dictionary:
	return {"pos": loc.map_pos, "height": loc.antenna_height, "power_w": loc.tx_power_w,
		"antenna": {"gain_dbi": loc.gain_dbi}, "freq_mhz": loc.frequency_mhz}

func location_rx(loc: LocationData) -> Dictionary:
	return {"pos": loc.map_pos, "height": loc.antenna_height, "antenna": {"gain_dbi": loc.gain_dbi},
		"bandwidth_hz": 25000.0, "noise_figure_db": 15.0}  # old marine set + generator noise

## Live analysis of the tower <-> settlement link (both directions).
func analyze_link(loc_id: String) -> Dictionary:
	var key := "link_" + loc_id
	if _cache.has(key):
		return _cache[key]
	var loc: LocationData = Data.location(loc_id)
	if loc == null:
		return {}
	var result := {"location": loc_id, "online": tower_online()}
	var down := SignalSimulator.link_budget(location_tx(loc), tower_rx())
	var tx := tower_tx()
	tx["freq_mhz"] = loc.frequency_mhz
	var up := SignalSimulator.link_budget(tx, location_rx(loc))
	result["down"] = down
	result["up"] = up
	result["snr"] = minf(down["snr"], up["snr"])
	result["viable"] = tower_online() and result["snr"] >= LINK_SNR_THRESHOLD
	# Multipath: share of time the weaker direction fades below the threshold.
	var weak: Dictionary = down if down["snr"] <= up["snr"] else up
	result["outage"] = RFMath.outage_probability(result["snr"], LINK_SNR_THRESHOLD, weak["k_db"])
	result["established"] = bool(links.get("tower_" + loc_id, {}).get("established", false))
	_cache[key] = result
	return result

func establish_link(loc_id: String) -> Dictionary:
	var a := analyze_link(loc_id)
	if a.is_empty():
		return {"ok": false, "reason": "Unknown destination."}
	if not tower_repaired():
		return {"ok": false, "reason": "The tower is not repaired."}
	if not tower_online():
		return {"ok": false, "reason": "The tower has no power. Enable the TOWER circuit at the power station."}
	if a["snr"] < LINK_SNR_THRESHOLD:
		var weakest := "uplink" if a["up"]["snr"] < a["down"]["snr"] else "downlink"
		return {"ok": false, "reason": "Link margin too low (%s SNR %.1f dB, need %.0f dB)." % [weakest, a["snr"], LINK_SNR_THRESHOLD]}
	var id := "tower_" + loc_id
	links[id] = {"established": true}
	_cache.clear()
	AudioManager.play_sfx("signal_lock")
	GameState.add_xp("communication", 60)
	GameState.set_flag("link_" + loc_id)
	EventBus.link_established.emit(id)
	EventBus.network_changed.emit()
	return {"ok": true}

func link_established(loc_id: String) -> bool:
	return bool(links.get("tower_" + loc_id, {}).get("established", false))

## Transmissions audible on the radio at the active receiver.
## Returns [{id, freq, snr, pr}]
func radio_signals() -> Array:
	if _cache.has("radio"):
		return _cache["radio"]
	var out: Array = []
	var rx := active_rx()
	rx["bandwidth_hz"] = 25000.0
	for loc_id in Data.locations.keys():
		var loc: LocationData = Data.location(loc_id)
		if loc.tx_power_w <= 0.0:
			continue
		var lb := SignalSimulator.link_budget(location_tx(loc), rx)
		out.append({"id": loc_id, "freq": loc.frequency_mhz, "snr": lb["snr"], "pr": lb["pr_dbm"], "name": loc.display_name,
			"bw_hz": 16000.0, "k_db": lb["k_db"]})
	# The mystery carrier: identical strength everywhere, no bearing.
	var n := SignalSimulator.noise_floor(25000.0, rx["noise_figure_db"], rx["pos"])
	out.append({"id": "carrier", "freq": 104.3, "snr": -97.0 - n, "pr": -97.0, "name": "Unknown carrier",
		"bw_hz": 2000.0, "k_db": 20.0})   # rock steady: no fading at all
	_cache["radio"] = out
	return out

func get_save_data() -> Dictionary:
	return {"tower": tower_config, "links": links}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	var t: Dictionary = d.get("tower", {})
	for k in tower_config.keys():
		if t.has(k):
			tower_config[k] = t[k]
	if tower_config["antenna"] == "yagi" and not GameState.has_flag("yagi_mounted"):
		tower_config["antenna"] = "omni"
	tower_config["power_w"] = clampf(float(tower_config["power_w"]), 0.5, MAX_TX_W)
	if not POLARIZATIONS.has(tower_config.get("polarization", "")):
		tower_config["polarization"] = "vertical"
	links = d.get("links", {})
	_last_tower_online = tower_online()
