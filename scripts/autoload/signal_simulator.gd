## Simplified radio propagation for gameplay.
##
## Received power:   Pr(dBm) = Pt(dBm) + Gt(dBi) + Gr(dBi) - PL(dB) - cable loss
## Path loss:        PL = FSPL(1 m) + 10·n·log10(d) + obstacle loss + weather loss
##   where n (the path-loss exponent) falls from ~3.3 (street level clutter)
##   towards ~2.3 as antennas are raised, and obstacles only add loss when the
##   straight line between the antennas passes below the obstacle's height.
## Noise:            N = -174 + 10·log10(BW) + NF + interference + weather
## SNR = Pr - N. Quality bands drive the UI and link rules.
## Also: polarisation mismatch, a fading class (Rician/Rayleigh) per path,
## and receiver bandwidth/selectivity in RFMath. Gameplay-grade: see
## docs/signal-model.md for what is and is not modelled.
extends Node

const CELL := 10.0
const GRID_W := 200
const GRID_H := 200
const CABLE_LOSS_DB := 1.5
const SAMPLE_STEP := 25.0
const MAX_OBSTACLE_LOSS := 60.0
## Generic urban clutter (vegetation, vehicles, small structures).
const CLUTTER_DB := 3.0

var _height := PackedFloat32Array()
var _loss := PackedFloat32Array()
var _ids := PackedInt32Array()

func _ready() -> void:
	_rasterize()

func _rasterize() -> void:
	_height.resize(GRID_W * GRID_H)
	_loss.resize(GRID_W * GRID_H)
	_ids.resize(GRID_W * GRID_H)
	_height.fill(0.0)
	_loss.fill(0.0)
	_ids.fill(-1)
	for i in CityMap.OBSTACLES.size():
		var o: Array = CityMap.OBSTACLES[i]
		var r: Rect2 = o[0]
		var x0 := clampi(int(r.position.x / CELL), 0, GRID_W - 1)
		var y0 := clampi(int(r.position.y / CELL), 0, GRID_H - 1)
		var x1 := clampi(int(r.end.x / CELL), 0, GRID_W - 1)
		var y1 := clampi(int(r.end.y / CELL), 0, GRID_H - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var k := y * GRID_W + x
				_height[k] = o[1]
				_loss[k] = o[2]
				_ids[k] = i

static func watts_to_dbm(w: float) -> float:
	return 10.0 * log(maxf(w, 1e-6) * 1000.0) / log(10.0)

static func log10(x: float) -> float:
	return log(maxf(x, 1e-9)) / log(10.0)

static func fspl_1m(f_mhz: float) -> float:
	return 20.0 * log10(f_mhz) - 27.55

static func path_loss_exponent(h_a: float, h_b: float) -> float:
	var avg := (h_a + h_b) * 0.5
	return lerpf(3.3, 2.3, clampf((avg - 2.0) / 38.0, 0.0, 1.0))

## Directional antenna pattern (parabolic main lobe, capped side/back lobe).
static func antenna_gain(antenna: Dictionary, from: Vector2, to: Vector2) -> float:
	var g: float = antenna.get("gain_dbi", 0.0)
	var bw: float = antenna.get("beamwidth_deg", 360.0)
	if bw >= 359.0:
		return g
	var dir := to - from
	# Map bearing: 0° = north (-y), clockwise.
	var bearing := fposmod(rad_to_deg(atan2(dir.x, -dir.y)), 360.0)
	var diff := absf(fposmod(bearing - float(antenna.get("bearing_deg", 0.0)) + 180.0, 360.0) - 180.0)
	var atten := minf(12.0 * pow(diff / bw, 2.0), 20.0)
	return g - atten

## Returns {"pl": total_db, "obstacle_db": .., "blocked_by": [names], "distance": m}
func path_loss(f_mhz: float, a: Vector2, h_a: float, b: Vector2, h_b: float) -> Dictionary:
	var d := maxf(a.distance_to(b), 1.0)
	var n := path_loss_exponent(h_a, h_b)
	var pl := fspl_1m(f_mhz) + 10.0 * n * log10(d)
	var obstacle := 0.0
	var blocked: Array = []
	var steps := int(clampf(d / SAMPLE_STEP, 2.0, 120.0))
	var last_id := -1
	for s in range(1, steps):
		var t := float(s) / steps
		var p := a.lerp(b, t)
		var gx := int(p.x / CELL)
		var gy := int(p.y / CELL)
		if gx < 0 or gy < 0 or gx >= GRID_W or gy >= GRID_H:
			last_id = -1
			continue
		var k := gy * GRID_W + gx
		var id := _ids[k]
		if id < 0:
			last_id = -1
			continue
		var line_h := lerpf(h_a, h_b, t)
		var excess := _height[k] - line_h
		if excess > -2.0 and id != last_id:
			# Partial (knife-edge-ish) loss near the edge, full loss when well below.
			var frac := clampf(0.35 + (excess + 2.0) / 10.0, 0.0, 1.0)
			obstacle += _loss[k] * frac
			blocked.append(CityMap.OBSTACLES[id][3])
			last_id = id
		elif excess <= -2.0:
			last_id = -1
	obstacle = minf(obstacle, MAX_OBSTACLE_LOSS)
	var weather_db: float = ResourceManager.weather_params()["loss_db"] if is_inside_tree() else 0.0
	return {"pl": pl + obstacle + weather_db + CLUTTER_DB, "obstacle_db": obstacle, "blocked_by": blocked,
		"distance": d, "exponent": n, "weather_db": weather_db}

func interference_at(p: Vector2) -> float:
	var total := 0.0
	for z in CityMap.INTERFERENCE:
		var dist := p.distance_to(z[0])
		if dist < z[1]:
			total += z[2] * (1.0 - dist / z[1] * 0.6)
	return total

func noise_floor(bandwidth_hz: float, noise_figure_db: float, at: Vector2) -> float:
	var w: float = ResourceManager.weather_params()["noise_db"] if is_inside_tree() else 0.0
	return -174.0 + 10.0 * log10(bandwidth_hz) + noise_figure_db + interference_at(at) + w

## Full link budget between a transmitter and receiver dictionary:
## {pos: Vector2, height: float, power_w: float, antenna: {gain_dbi, beamwidth_deg, bearing_deg},
##  bandwidth_hz, noise_figure_db, freq_mhz}
func link_budget(tx: Dictionary, rx: Dictionary) -> Dictionary:
	var f: float = tx.get("freq_mhz", 100.0)
	var pl := path_loss(f, tx["pos"], tx["height"], rx["pos"], rx["height"])
	var gt := antenna_gain(tx.get("antenna", {}), tx["pos"], rx["pos"])
	var gr := antenna_gain(rx.get("antenna", {}), rx["pos"], tx["pos"])
	var pt := watts_to_dbm(tx.get("power_w", 1.0))
	# Antenna orientation: polarisation mismatch (0 deg = vertical).
	var pol := RFMath.polarization_loss_db(float(tx.get("antenna", {}).get("pol_deg", 0.0)), float(rx.get("antenna", {}).get("pol_deg", 0.0)))
	var pr: float = pt + gt + gr - pl["pl"] - CABLE_LOSS_DB - pol
	var n := noise_floor(rx.get("bandwidth_hz", 25000.0), rx.get("noise_figure_db", 6.0), rx["pos"])
	var snr := pr - n
	var out := pl.duplicate()
	# Multipath: the mean is in the path loss; fading describes the spread
	# around it (Rician with line of sight, Rayleigh without).
	var k := RFMath.k_factor_db(pl["obstacle_db"])
	out.merge({"pt_dbm": pt, "gt": gt, "gr": gr, "pol_db": pol, "pr_dbm": pr, "noise_dbm": n, "snr": snr,
		"quality": quality_name(snr), "k_db": k, "fading": RFMath.fading_name(k),
		"interference_db": interference_at(rx["pos"])})
	return out

static func quality_name(snr: float) -> String:
	if snr >= 20.0:
		return "Excellent"
	if snr >= 12.0:
		return "Good"
	if snr >= 6.0:
		return "Weak"
	if snr >= 0.0:
		return "Garbled"
	return "No signal"

static func quality_color(snr: float) -> Color:
	if snr >= 20.0:
		return Color(0.35, 0.95, 1.0)
	if snr >= 12.0:
		return Color(0.4, 0.95, 0.5)
	if snr >= 6.0:
		return Color(1.0, 0.85, 0.3)
	if snr >= 0.0:
		return Color(1.0, 0.5, 0.2)
	return Color(0.6, 0.15, 0.2)

## Coverage image (res x res) for a transmitter, evaluated for a handheld
## receiver at 2 m. Returns an Image with per-pixel quality colours.
## Extra loss for a handheld radio indoors (body + wall penetration).
const HANDHELD_INDOOR_LOSS_DB := 16.0

func coverage_image(tx: Dictionary, res: int = 64, rx_height := 2.0) -> Image:
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var rx := {"height": rx_height, "antenna": {"gain_dbi": 2.0}, "bandwidth_hz": 25000.0, "noise_figure_db": 7.0}
	var cell := CityMap.SIZE.x / res
	for y in res:
		for x in res:
			rx["pos"] = Vector2((x + 0.5) * cell, (y + 0.5) * cell)
			var lb := link_budget(tx, rx)
			var snr: float = lb["snr"] - HANDHELD_INDOOR_LOSS_DB
			var c := quality_color(snr)
			c.a = 0.0 if snr < 0.0 else clampf(0.28 + snr / 60.0, 0.28, 0.6)
			img.set_pixel(x, y, c)
	return img

func obstacle_at(p: Vector2) -> String:
	var gx := int(p.x / CELL)
	var gy := int(p.y / CELL)
	if gx < 0 or gy < 0 or gx >= GRID_W or gy >= GRID_H:
		return ""
	var id := _ids[gy * GRID_W + gx]
	return CityMap.OBSTACLES[id][3] if id >= 0 else ""
