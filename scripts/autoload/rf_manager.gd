## Radio investigation: the wideband field scanner, receiver filters, other
## transmitters and interference, recordings and identification, direction
## finding with a handheld Yagi, and triangulating a transmitter from
## bearings taken in different places.
##
## The FM band keeps the Chapter 1 receiver rules exactly. VHF and UHF use a
## filter model: each transmitter occupies a bandwidth, the receiver filter
## lets through the part that overlaps it, and everything else in the filter
## counts as interference.
extends Node

const RECORD_SECONDS := 4.0
const MIN_BEARING_DB := 3.0
## Two bearings must cross at least this steeply to give a position.
const MIN_CROSS_DEG := 15.0
## How close an estimate must be to call the transmitter found.
const LOCATE_TOLERANCE_M := 230.0
## Buildings bend signals: each place adds its own small bearing error.
const MULTIPATH_DEG := 6.0
const DF_GAIN_DBI := 6.0
const DF_BEAMWIDTH := 60.0
const DF_HEIGHT := 1.8
const SCANNER_ITEM := "df_kit"
const CARRIER_FREQ := 104.3

var settings: Dictionary = {}
var recordings: Dictionary = {}      # source id -> {quality, area, day, freq}
var identified: Array = []
var bearings: Dictionary = {}        # source id -> [{area, bearing, reading, day}]
var _cache: Dictionary = {}
var _rec := {"id": "", "t": 0.0, "sum": 0.0, "n": 0}

func _ready() -> void:
	reset_new_game()
	EventBus.network_changed.connect(func(): _cache.clear())
	EventBus.weather_changed.connect(func(_s): _cache.clear())
	EventBus.flag_set.connect(_on_flag)
	EventBus.mission_started.connect(func(_m): _sources_changed())
	EventBus.mission_completed.connect(func(_m): _sources_changed())

func reset_new_game() -> void:
	settings = {"band": "fm", "freq": {"fm": 98.0, "vhf": 145.5, "uhf": 433.92}, "filter": "standard",
		"span": 0, "bearing": 0.0}
	recordings = {}
	identified = []
	bearings = {}
	_cache = {}
	_rec = {"id": "", "t": 0.0, "sum": 0.0, "n": 0}

func _on_flag(f: String) -> void:
	if f.begins_with("rf_found_") or f.begins_with("restored_") or f == "heard_harbor" or f == "railyard_radio_fixed" \
			or f == "c3_started" or f.begins_with("ending_"):
		_sources_changed()

func _sources_changed() -> void:
	_cache.clear()
	if NetworkManager:
		NetworkManager._cache.clear()
	EventBus.rf_changed.emit()

# ------------------------------------------------------------ settings

func has_scanner() -> bool:
	return InventoryManager.total_count(SCANNER_ITEM) > 0

func band() -> String:
	return String(settings.get("band", "fm"))

func freq() -> float:
	return float(settings["freq"].get(band(), RfSources.band(band())["min"]))

func filter_id() -> String:
	return "standard" if RfSources.band(band()).get("legacy", false) else String(settings.get("filter", "standard"))

func filter_hz() -> float:
	return float(RfSources.FILTERS[filter_id()]["hz"])

func set_band(b: String) -> void:
	if RfSources.BANDS.has(b):
		settings["band"] = b
		EventBus.rf_changed.emit()

func set_freq(f: float) -> void:
	var bd := RfSources.band(band())
	var step := float(bd["step"])
	f = clampf(snappedf(f, step), float(bd["min"]), float(bd["max"]))
	settings["freq"][band()] = snappedf(f, 0.0001)

func set_filter(id: String) -> void:
	if RfSources.FILTERS.has(id):
		settings["filter"] = id

## Finest span needs the spectrum analyzer in the electronics lab.
func span_allowed(i: int) -> bool:
	if i == 2:
		return WorkshopManager.has_equipment("spectrum_analyzer")
	return i >= 0 and i < RfSources.SPANS.size()

func set_span(i: int) -> void:
	if span_allowed(i):
		settings["span"] = i

func span_range() -> Vector2:
	var bd := RfSources.band(band())
	var lo := float(bd["min"])
	var hi := float(bd["max"])
	var span := float(RfSources.SPANS[clampi(int(settings.get("span", 0)), 0, RfSources.SPANS.size() - 1)])
	if span <= 0.0 or span >= hi - lo:
		return Vector2(lo, hi)
	var c := clampf(freq(), lo + span / 2.0, hi - span / 2.0)
	return Vector2(c - span / 2.0, c + span / 2.0)

func set_bearing(deg: float) -> void:
	settings["bearing"] = fposmod(roundf(deg), 360.0)

func bearing() -> float:
	return float(settings.get("bearing", 0.0))

# ------------------------------------------------------------ receivers

func handheld_noise_figure() -> float:
	return maxf(8.0 - NetworkManager.comm_skill_bonus(), 3.5)

## The handheld Yagi's gain: the antenna test range trims it too.
func df_gain() -> float:
	return DF_GAIN_DBI + (1.5 if WorkshopManager.has_equipment("antenna_range") else 0.0)

## The field scanner with its handheld Yagi, wherever you are standing.
func scanner_rx(area := "") -> Dictionary:
	if area == "":
		area = Travel.area()
	return {"pos": Travel.map_pos_of(area), "height": DF_HEIGHT, "area": area, "handheld": true,
		"antenna": {"gain_dbi": df_gain(), "beamwidth_deg": DF_BEAMWIDTH, "bearing_deg": bearing()},
		"noise_figure_db": handheld_noise_figure()}

## The scanner plugged into the workshop's antenna feed (tower or whip).
func lab_rx() -> Dictionary:
	var rx := NetworkManager.active_rx()
	rx["area"] = Travel.HOME
	rx["handheld"] = false
	return rx

# ------------------------------------------------------------ transmitters

func is_on(id: String) -> bool:
	var s := RfSources.source(id)
	if s.is_empty():
		return false
	var off := String(s.get("off_flag", ""))
	if off != "" and GameState.has_flag(off):
		return false
	return Cond.check(s.get("active_if", {}))

## Every transmitter on the air now, as uniform entries:
## {id, band, freq, bw, mode, name, tx, legacy, no_bearing}
func on_air() -> Array:
	if _cache.has("on_air"):
		return _cache["on_air"]
	var out: Array = []
	# Chapter 1 stations, exactly as the communication lab hears them.
	for loc_id in Data.locations.keys():
		var loc: LocationData = Data.location(loc_id)
		if loc.tx_power_w <= 0.0:
			continue
		out.append({"id": loc_id, "band": "fm", "freq": loc.frequency_mhz, "bw": 12500.0, "mode": "voice",
			"name": loc.display_name, "tx": NetworkManager.location_tx(loc), "legacy": true, "pos": loc.map_pos})
	if Saga.carrier_on():
		out.append({"id": "carrier", "band": "fm", "freq": CARRIER_FREQ, "bw": 500.0, "mode": "morse",
			"name": "Unknown carrier", "legacy": true, "no_bearing": true})
	for id in RfSources.SOURCES.keys():
		if not is_on(id):
			continue
		var s: Dictionary = RfSources.SOURCES[id]
		out.append({"id": id, "band": s["band"], "freq": float(s["freq"]), "bw": float(s["bw"]), "mode": s["mode"],
			"name": s["name"], "pos": s["pos"], "legacy": false,
			"tx": {"pos": s["pos"], "height": float(s["height"]), "power_w": float(s["power_w"]),
				"antenna": {"gain_dbi": float(s["gain"])}, "freq_mhz": float(s["freq"])}})
	_cache["on_air"] = out
	return out

func entry(id: String) -> Dictionary:
	for e in on_air():
		if e["id"] == id:
			return e
	return {}

## Direction a bearing measurement points at from a place: the true bearing
## plus that place's multipath error for that transmitter.
func apparent_bearing(id: String, area: String, from: Vector2, to: Vector2) -> float:
	var d := to - from
	var true_b := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)
	var h := absi(hash(area + ":" + id)) % 1000
	return fposmod(true_b + (float(h) / 999.0 * 2.0 - 1.0) * MULTIPATH_DEG, 360.0)

static func true_bearing(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)

## Received power (dBm) of one transmitter at a receiver, before the filter.
func received_dbm(e: Dictionary, rx: Dictionary) -> float:
	if e.get("no_bearing", false):
		return -97.0
	var key := "pr|%s|%s|%.1f" % [e["id"], str(rx["pos"]), float(rx["height"])]
	var iso: float
	if _cache.has(key):
		iso = _cache[key]
	else:
		var rx_iso := {"pos": rx["pos"], "height": rx["height"], "antenna": {"gain_dbi": 0.0},
			"bandwidth_hz": 25000.0, "noise_figure_db": 6.0}
		iso = SignalSimulator.link_budget(e["tx"], rx_iso)["pr_dbm"]
		_cache[key] = iso
	return iso + _rx_gain(e, rx)

func _rx_gain(e: Dictionary, rx: Dictionary) -> float:
	var a: Dictionary = rx.get("antenna", {})
	var bw := float(a.get("beamwidth_deg", 360.0))
	if bw >= 359.0 or not rx.get("handheld", false):
		return SignalSimulator.antenna_gain(a, rx["pos"], e["tx"]["pos"])
	var app := apparent_bearing(String(e["id"]), String(rx.get("area", "")), rx["pos"], e["tx"]["pos"])
	var diff := absf(fposmod(app - float(a.get("bearing_deg", 0.0)) + 180.0, 360.0) - 180.0)
	return float(a.get("gain_dbi", 0.0)) - minf(12.0 * pow(diff / bw, 2.0), 20.0)

func noise_dbm(rx: Dictionary, bw_hz: float) -> float:
	return SignalSimulator.noise_floor(bw_hz, float(rx.get("noise_figure_db", 7.0)), rx["pos"])

static func overlap_fraction(f: float, rx_bw_hz: float, fs: float, sig_bw_hz: float) -> float:
	var a0 := f - rx_bw_hz / 2e6
	var a1 := f + rx_bw_hz / 2e6
	var b0 := fs - sig_bw_hz / 2e6
	var b1 := fs + sig_bw_hz / 2e6
	var ov := minf(a1, b1) - maxf(a0, b0)
	if ov <= 0.0:
		return 0.0
	return clampf(ov / maxf(b1 - b0, 1e-9), 0.0, 1.0)

static func db_sum(values: Array) -> float:
	var lin := 0.0
	for v in values:
		lin += pow(10.0, float(v) / 10.0)
	return 10.0 * log10(lin) if lin > 0.0 else -999.0

## What the receiver hears at a frequency: the strongest signal in the
## filter and its signal to noise and interference ratio ("eff", dB).
## Returns {} for static.
func reception(rx: Dictionary, f: float, bd := "", flt := "") -> Dictionary:
	if bd == "":
		bd = RfSources.band_of(f)
	var bdef := RfSources.band(bd)
	if bdef.get("legacy", false):
		return _legacy_reception(rx, f)
	var bw := float(RfSources.FILTERS[flt if flt != "" else filter_id()]["hz"])
	var n := noise_dbm(rx, bw)
	var caps: Array = []
	var nearby := false
	for e in on_air():
		if e["band"] != bd:
			continue
		var fs := float(e["freq"])
		var pr := received_dbm(e, rx)
		var frac := overlap_fraction(f, bw, fs, float(e["bw"]))
		if frac > 0.0:
			caps.append({"e": e, "cap": pr + 10.0 * log10(frac), "pr": pr, "frac": frac})
		if absf(fs - f) < 0.05 and pr > n and float(e["bw"]) < 1e6:
			nearby = true
	if caps.is_empty():
		return {}
	caps.sort_custom(func(a, b): return a["cap"] > b["cap"])
	var dom: Dictionary = caps[0]
	var others: Array = [n]
	for i in range(1, caps.size()):
		others.append(caps[i]["cap"])
	var ni := db_sum(others)
	var eff: float = dom["cap"] - ni
	if eff < -6.0:
		return {}
	var e: Dictionary = dom["e"]
	var interf := db_sum(others.slice(1)) if others.size() > 1 else -999.0
	# "nearby" means another transmitter close by in frequency is strong here.
	var near_other := false
	if nearby:
		for c in caps.slice(1):
			if c["pr"] > n:
				near_other = true
		for x in on_air():
			if x["band"] == bd and x["id"] != e["id"] and absf(float(x["freq"]) - f) < 0.05 and float(x["bw"]) < 1e6 and received_dbm(x, rx) > n:
				near_other = true
	return {"id": e["id"], "name": e["name"], "mode": e["mode"], "freq": e["freq"], "eff": eff, "pr": dom["cap"],
		"noise": n, "interference": interf, "frac": dom["frac"], "nearby_interferer": near_other,
		"no_bearing": e.get("no_bearing", false)}

## The Chapter 1 receiver rule: 25 kHz, strongest station within 0.25 MHz,
## 6 dB lost per 0.1 MHz of detuning squared.
func _legacy_reception(rx: Dictionary, f: float) -> Dictionary:
	var n := noise_dbm(rx, 25000.0)
	var best := {}
	var best_eff := -99.0
	for e in on_air():
		if e["band"] != "fm":
			continue
		var off: float = absf(f - float(e["freq"]))
		if off > 0.25:
			continue
		var pr := received_dbm(e, rx)
		var snr := pr - n
		var eff: float = snr - pow(off / 0.1, 2.0) * 6.0
		if eff > best_eff:
			best_eff = eff
			best = {"id": e["id"], "name": e["name"], "mode": e["mode"], "freq": e["freq"], "eff": eff, "pr": pr,
				"noise": n, "interference": -999.0, "frac": 1.0, "nearby_interferer": false,
				"no_bearing": e.get("no_bearing", false)}
	if best.is_empty() or best_eff < -6.0:
		return {}
	return best

## What the spectrum display shows: each transmitter's level above the
## noise in the current filter, with its width in MHz.
func spectrum_signals(rx: Dictionary, bd := "") -> Array:
	if bd == "":
		bd = band()
	var legacy: bool = RfSources.band(bd).get("legacy", false)
	var bw := 25000.0 if legacy else filter_hz()
	var n := noise_dbm(rx, bw)
	var out: Array = []
	for e in on_air():
		if e["band"] != bd:
			continue
		var pr := received_dbm(e, rx)
		var sbw := float(e["bw"])
		var level: float = pr + 10.0 * log10(minf(1.0, bw / sbw)) - n
		out.append({"id": e["id"], "freq": float(e["freq"]), "snr": level, "bw_mhz": sbw / 1e6 if not legacy else 0.0})
	return out

## Comm lab FM list for the Chapter 1 radio: the new FM sources, measured
## with the lab's receiver, in the radio panel's format.
func lab_fm_extras() -> Array:
	var rx := NetworkManager.active_rx()
	var n := noise_dbm(rx, 25000.0)
	var out: Array = []
	for e in on_air():
		if e["band"] != "fm" or e.get("legacy", false):
			continue
		var pr := received_dbm(e, rx)
		out.append({"id": e["id"], "freq": e["freq"], "snr": pr - n, "pr": pr, "name": e["name"]})
	return out

## Text heard on a source (empty for none).
func transcript(id: String) -> String:
	return String(RfSources.source(id).get("text", ""))

# ------------------------------------------------------------ progress flags

## Called by the scanner screen with what it is hearing.
func note_reception(r: Dictionary) -> void:
	if r.is_empty():
		return
	var id := String(r["id"])
	if not RfSources.SOURCES.has(id):
		return
	if r["eff"] >= 0.0 and not GameState.has_flag("rf_tuned_" + id):
		GameState.set_flag("rf_tuned_" + id)
	if r["eff"] >= 8.0 and r.get("nearby_interferer", false) and not GameState.has_flag("rf_clean_" + id):
		GameState.set_flag("rf_clean_" + id)
		EventBus.toast.emit("Clean copy: the interference is out of your filter.", "info")

# ------------------------------------------------------------ recording

func recording_progress() -> float:
	return clampf(float(_rec["t"]) / RECORD_SECONDS, 0.0, 1.0)

func recording_id() -> String:
	return String(_rec["id"])

func cancel_recording() -> void:
	_rec = {"id": "", "t": 0.0, "sum": 0.0, "n": 0}

func start_recording(r: Dictionary) -> bool:
	if r.is_empty() or r["eff"] < 0.0:
		return false
	_rec = {"id": String(r["id"]), "t": 0.0, "sum": 0.0, "n": 0}
	return true

## Advance a recording. Returns "recording", "saved", "lost" or "".
func record_step(r: Dictionary, delta: float, area := "") -> String:
	if _rec["id"] == "":
		return ""
	if r.is_empty() or String(r["id"]) != String(_rec["id"]) or r["eff"] < 0.0:
		cancel_recording()
		return "lost"
	_rec["t"] = float(_rec["t"]) + delta
	_rec["sum"] = float(_rec["sum"]) + float(r["eff"])
	_rec["n"] = int(_rec["n"]) + 1
	if float(_rec["t"]) < RECORD_SECONDS:
		return "recording"
	var id := String(_rec["id"])
	var q := float(_rec["sum"]) / maxf(1.0, float(_rec["n"]))
	cancel_recording()
	save_recording(id, q, float(r["freq"]), area if area != "" else Travel.area())
	return "saved"

func save_recording(id: String, quality: float, f: float, area: String) -> void:
	var old: Dictionary = recordings.get(id, {})
	if old.is_empty() or quality > float(old.get("quality", -99.0)):
		recordings[id] = {"quality": snappedf(quality, 0.1), "area": area, "day": GameState.day(), "freq": f}
	GameState.add_xp("communication", 3)
	Story.note_recording(id, area)
	EventBus.rf_changed.emit()

func source_name(id: String) -> String:
	if identified.has(id):
		return String(RfSources.source(id).get("ident", ""))
	var e := entry(id)
	if not e.is_empty():
		return String(e["name"])
	var s := RfSources.source(id)
	if not s.is_empty():
		return String(s["name"])
	var loc: LocationData = Data.location(id)
	return loc.display_name if loc else ("Unknown carrier" if id == "carrier" else id)

func mode_of(id: String) -> String:
	if id == "carrier":
		return "morse"
	if RfSources.SOURCES.has(id):
		return String(RfSources.SOURCES[id]["mode"])
	return "voice"

## Identify a recording. Returns {ok, text}.
func identify(id: String) -> Dictionary:
	if not recordings.has(id):
		return {"ok": false, "text": "Record it first."}
	if id == "carrier":
		GameState.set_flag("rf_carrier_analysed")
		return {"ok": false, "text": "The decoder finds a repeating group, 7 3 1 2, but no station format it knows. Whatever sends it follows no standard on file."}
	var s := RfSources.source(id)
	if s.is_empty():
		var loc: LocationData = Data.location(id)
		return {"ok": true, "text": "Known station: %s." % (loc.display_name if loc else id)}
	var mode := String(s["mode"])
	var need := float(RfSources.MODES[mode]["identify_db"])
	var q := float(recordings[id]["quality"])
	if q < need:
		return {"ok": false, "text": "Too noisy to identify (%.0f dB, needs %.0f dB for %s). Aim the antenna, narrow the filter or move closer, then record again." % [q, need, RfSources.MODES[mode]["name"].to_lower()]}
	if not identified.has(id):
		identified.append(id)
		GameState.set_flag("rf_id_" + id)
		GameState.add_xp("communication", 10)
		GameState.add_journal("rf_" + id, "Signal: " + String(s["ident"]), "%s on %s MHz. %s" % [RfSources.MODES[mode]["name"], RfSources._fmt(float(s["freq"])), String(s.get("about", ""))], "recording")
		EventBus.rf_changed.emit()
	return {"ok": true, "text": "%s. %s" % [String(s["ident"]), String(s.get("about", ""))]}

# ------------------------------------------------------------ direction finding

## Readings all the way round (every `step` degrees) at the current tuning.
func sweep(rx: Dictionary, f: float, step := 10.0) -> Array:
	var out: Array = []
	var a := 0.0
	var saved := float(rx["antenna"]["bearing_deg"])
	while a < 360.0:
		rx["antenna"]["bearing_deg"] = a
		var r := reception(rx, f)
		out.append(r["eff"] if not r.is_empty() else -10.0)
		a += step
	rx["antenna"]["bearing_deg"] = saved
	return out

## Take a bearing on whatever the scanner hears at its current setting,
## from where you are standing. Returns {ok, text}.
func take_bearing() -> Dictionary:
	var rx := scanner_rx()
	var r := reception(rx, freq())
	if r.is_empty() or r["eff"] < MIN_BEARING_DB:
		return {"ok": false, "text": "Nothing strong enough to take a bearing on. Turn the antenna to the strongest reading first."}
	var id := String(r["id"])
	if r.get("no_bearing", false):
		if not GameState.has_flag("rf_carrier_no_bearing"):
			GameState.set_flag("rf_carrier_no_bearing")
			GameState.add_journal("rf_carrier_df", "The carrier has no direction", "With the handheld Yagi the 104.3 carrier reads the same whichever way I point it. A real transmitter is always louder in one direction.", "clue")
		return {"ok": false, "text": "The carrier reads the same in every direction. There's no bearing to take."}
	var s := RfSources.source(id)
	if not s.is_empty() and String(s.get("district", "")) == Travel.area():
		if Skills.has("close_df") and s.get("hunt", false):
			return close_in(id)
		return {"ok": false, "text": "The signal overloads the receiver from every side here. It's somewhere in this district, but there are too many buildings to search. Take bearings from other districts to pin it down."}
	var list: Array = bearings.get(id, [])
	var kept: Array = []
	for b in list:
		if String(b["area"]) != Travel.area():
			kept.append(b)
	kept.append({"area": Travel.area(), "bearing": bearing(), "reading": snappedf(float(r["eff"]), 0.1), "day": GameState.day()})
	bearings[id] = kept
	if not s.is_empty():
		GameState.set_flag("rf_bearing1_" + id)
		if kept.size() >= 2:
			GameState.set_flag("rf_bearing2_" + id)
	GameState.add_xp("communication", 4)
	var text := "Bearing %d° on %s from %s." % [int(bearing()), source_name(id), area_name(Travel.area())]
	var est := check_located(id)
	if est.get("text", "") != "":
		text += " " + String(est["text"])
	EventBus.rf_changed.emit()
	return {"ok": true, "text": text}

## RF engineering 3: inside the transmitter's district, turn the gain down
## and walk the signal to its building.
func close_in(id: String) -> Dictionary:
	var s := RfSources.source(id)
	if not GameState.has_flag("rf_located_" + id):
		GameState.set_flag("rf_located_" + id)
		GameState.add_xp("rf", 15)
		EventBus.toast.emit("Transmitter located: %s." % area_name(String(s["district"])), "mission")
		EventBus.rf_changed.emit()
	return {"ok": true, "text": "You switch in the attenuator and follow the signal street by street. It's coming from somewhere right here in %s. Go and look." % area_name(String(s["district"]))}

## RF engineering 2: the strongest direction from a sweep, refined to 2°.
## Returns -1 when nothing rises above the noise.
func peak_bearing(rx: Dictionary, f: float) -> float:
	var coarse := sweep(rx, f, 10.0)
	var best := 0
	for i in coarse.size():
		if float(coarse[i]) > float(coarse[best]):
			best = i
	if float(coarse[best]) <= -10.0:
		return -1.0
	var saved := float(rx["antenna"]["bearing_deg"])
	var top := best * 10.0
	var top_v := -INF
	var a := best * 10.0 - 10.0
	while a <= best * 10.0 + 10.0:
		rx["antenna"]["bearing_deg"] = fposmod(a, 360.0)
		var r := reception(rx, f)
		var v: float = r["eff"] if not r.is_empty() else -10.0
		if v > top_v:
			top_v = v
			top = fposmod(a, 360.0)
		a += 2.0
	rx["antenna"]["bearing_deg"] = saved
	return top

func delete_bearing(id: String, area: String) -> void:
	var kept: Array = []
	for b in bearings.get(id, []):
		if String(b["area"]) != area:
			kept.append(b)
	bearings[id] = kept
	EventBus.rf_changed.emit()

static func area_name(area: String) -> String:
	if area == Travel.HOME:
		return "your street"
	var d: DistrictData = Data.district(area)
	return d.display_name if d else area

static func bearing_dir(deg: float) -> Vector2:
	var t := deg_to_rad(deg)
	return Vector2(sin(t), -cos(t))

## Least-squares crossing point of bearing lines [{pos, bearing}].
## Returns {ok, pos, radius, cross_deg, reason}.
static func triangulate(lines: Array) -> Dictionary:
	if lines.size() < 2:
		return {"ok": false, "reason": "one"}
	var a11 := 0.0
	var a12 := 0.0
	var a22 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var dirs: Array = []
	for l in lines:
		var d := bearing_dir(float(l["bearing"]))
		dirs.append(d)
		var nrm := Vector2(-d.y, d.x)
		var p: Vector2 = l["pos"]
		var k := nrm.dot(p)
		a11 += nrm.x * nrm.x
		a12 += nrm.x * nrm.y
		a22 += nrm.y * nrm.y
		b1 += nrm.x * k
		b2 += nrm.y * k
	var cross := 0.0
	for i in dirs.size():
		for j in range(i + 1, dirs.size()):
			var ang := rad_to_deg(acos(clampf(absf((dirs[i] as Vector2).dot(dirs[j])), 0.0, 1.0)))
			cross = maxf(cross, ang)
	var det := a11 * a22 - a12 * a12
	if cross < MIN_CROSS_DEG or absf(det) < 1e-6:
		return {"ok": false, "reason": "parallel", "cross_deg": cross}
	var x := Vector2((a22 * b1 - a12 * b2) / det, (a11 * b2 - a12 * b1) / det)
	var res := 0.0
	for i in lines.size():
		var d: Vector2 = dirs[i]
		var p: Vector2 = lines[i]["pos"]
		if (x - p).dot(d) < 0.0:
			return {"ok": false, "reason": "behind", "cross_deg": cross}
		var nrm := Vector2(-d.y, d.x)
		res += pow(nrm.dot(x - p), 2.0)
	var rms := sqrt(res / lines.size())
	var spread := 1.0 / maxf(sin(deg_to_rad(cross)), 0.2)
	return {"ok": true, "pos": x, "radius": clampf(70.0 + rms * 2.0 * spread, 70.0, 600.0), "cross_deg": cross}

func lines_for(id: String) -> Array:
	var out: Array = []
	for b in bearings.get(id, []):
		out.append({"pos": Travel.map_pos_of(String(b["area"])), "bearing": float(b["bearing"]), "area": b["area"]})
	return out

func estimate(id: String) -> Dictionary:
	return triangulate(lines_for(id))

## After a new bearing: is the transmitter pinned down? Returns {text}.
func check_located(id: String) -> Dictionary:
	var lines := lines_for(id)
	if lines.size() < 2:
		return {"text": "Take a bearing from another district to cross it."}
	var est := triangulate(lines)
	if not est["ok"]:
		match String(est.get("reason", "")):
			"parallel":
				return {"text": "The bearings are nearly parallel. Take one from a place off to the side."}
			"behind":
				return {"text": "The bearings don't meet in front of you. Check them; one may point the wrong way."}
		return {"text": ""}
	var s := RfSources.source(id)
	var where := nearest_district(est["pos"])
	if s.is_empty() or not s.get("hunt", false):
		return {"text": "The lines cross near %s." % area_name(where)}
	var err: float = (est["pos"] as Vector2).distance_to(s["pos"])
	if err <= LOCATE_TOLERANCE_M:
		if not GameState.has_flag("rf_located_" + id):
			GameState.set_flag("rf_located_" + id)
			GameState.add_xp("communication", 25)
			EventBus.toast.emit("Transmitter located: %s." % area_name(String(s["district"])), "mission")
		return {"text": "The lines cross in %s. Go and look." % area_name(String(s["district"]))}
	return {"text": "The lines cross near %s, but they don't agree well. Retake a doubtful bearing or add one from a third place." % area_name(where)}

static func nearest_district(p: Vector2) -> String:
	var best := Travel.HOME
	var bd := p.distance_to(Travel.map_pos_of(Travel.HOME))
	for id in Data.districts.keys():
		var d := p.distance_to(Data.district(id).map_pos)
		if d < bd:
			bd = d
			best = id
	return best

func located(id: String) -> bool:
	return GameState.has_flag("rf_located_" + id)

func found(id: String) -> bool:
	return GameState.has_flag("rf_found_" + id)

## Hunt sites to show in a district: located but not yet investigated
## (and found ones that stay, like the telemetry box).
func sites_in(district_id: String) -> Array:
	var out: Array = []
	for id in RfSources.hunts():
		var s := RfSources.source(id)
		if String(s["district"]) == district_id and located(id):
			out.append(id)
	return out

## Walk up to the source. Returns {ok, title, body}.
func investigate(id: String) -> Dictionary:
	var s := RfSources.source(id)
	if s.is_empty() or not located(id):
		return {"ok": false}
	if found(id):
		return {"ok": true, "title": String(s["find_title"]), "body": String(s["find_body"]), "again": true}
	GameState.set_flag("rf_found_" + id)
	if String(s.get("find_flag", "")) != "":
		GameState.set_flag(String(s["find_flag"]))
	var rw: Dictionary = s.get("reward", {})
	for item in rw.get("items", {}).keys():
		var n := int(rw["items"][item])
		var got := InventoryManager.add(String(item), n)
		if got < n:
			InventoryManager.add_to_storage(String(item), n - got)
	for sk in rw.get("xp", {}).keys():
		GameState.add_xp(String(sk), int(rw["xp"][sk]))
	GameState.add_journal("rf_find_" + id, String(s["find_title"]), String(s["find_body"]), "clue")
	_sources_changed()
	return {"ok": true, "title": String(s["find_title"]), "body": String(s["find_body"]), "again": false}

# ------------------------------------------------------------ save

func get_save_data() -> Dictionary:
	return {"settings": settings, "recordings": recordings, "identified": identified, "bearings": bearings}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	var st: Dictionary = d.get("settings", {})
	for k in ["band", "filter", "span", "bearing"]:
		if st.has(k):
			settings[k] = st[k]
	if not RfSources.BANDS.has(String(settings["band"])):
		settings["band"] = "fm"
	if not RfSources.FILTERS.has(String(settings["filter"])):
		settings["filter"] = "standard"
	settings["span"] = clampi(int(settings["span"]), 0, RfSources.SPANS.size() - 1)
	for b in st.get("freq", {}).keys():
		if settings["freq"].has(b):
			settings["freq"][b] = float(st["freq"][b])
	for id in d.get("recordings", {}).keys():
		var r: Dictionary = d["recordings"][id]
		recordings[String(id)] = {"quality": float(r.get("quality", 0.0)), "area": String(r.get("area", Travel.HOME)),
			"day": int(r.get("day", 1)), "freq": float(r.get("freq", 0.0))}
	for id in d.get("identified", []):
		if RfSources.SOURCES.has(String(id)) and not identified.has(String(id)):
			identified.append(String(id))
	for id in d.get("bearings", {}).keys():
		var arr: Array = []
		for b in d["bearings"][id]:
			arr.append({"area": String(b.get("area", Travel.HOME)), "bearing": float(b.get("bearing", 0.0)),
				"reading": float(b.get("reading", 0.0)), "day": int(b.get("day", 1))})
		bearings[String(id)] = arr
	_cache.clear()

static func log10(x: float) -> float:
	return log(maxf(x, 1e-12)) / log(10.0)
