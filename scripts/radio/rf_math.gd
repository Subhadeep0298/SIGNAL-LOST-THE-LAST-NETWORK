## Receiver and propagation helpers for the radio gameplay.
##
## GAMEPLAY-GRADE, NOT ENGINEERING-GRADE. Each function is a standard
## textbook approximation (thermal noise in a bandwidth, a quadratic
## selectivity curve, cos² polarisation mismatch, Rician/Rayleigh fading via the Nakagami-m
## approximation). They make the radio behave plausibly; they are not a
## substitute for a propagation tool such as ITM/Longley-Rice or a receiver
## design simulation. See docs/signal-model.md.
class_name RFMath
extends RefCounted

## Receiver IF bandwidth choices: [Hz, label]. 25 kHz is the game's default
## and reproduces the original tuning numbers exactly.
const BANDWIDTHS := [[12500.0, "Narrow 12.5 kHz"], [25000.0, "Standard 25 kHz"], [200000.0, "Wide 200 kHz"]]
const REF_BW_HZ := 25000.0
## At the reference bandwidth a signal 0.1 MHz off tune loses 6 dB (the
## homebuilt receiver's broad front end plus dial accuracy). The half-width
## scales with sqrt(bandwidth).
const REF_HALF_WIDTH_MHZ := 0.1
const DETUNE_DB := 6.0
const MAX_REJECT_DB := 60.0
## Cross-polarisation isolation of real antennas (caps the cos² loss).
const MAX_POL_LOSS_DB := 20.0

static func log10(x: float) -> float:
	return log(maxf(x, 1e-30)) / log(10.0)

static func db_to_lin(db: float) -> float:
	return pow(10.0, db / 10.0)

static func lin_to_db(x: float) -> float:
	return 10.0 * log10(x)

## Adds powers given in dBm (or any dB quantity on the same reference).
static func db_sum(values: Array) -> float:
	var t := 0.0
	for v in values:
		t += db_to_lin(float(v))
	return lin_to_db(t) if t > 0.0 else -INF

# ------------------------------------------------------------- receiver

static func thermal_noise_dbm(bw_hz: float, nf_db: float) -> float:
	return -174.0 + 10.0 * log10(bw_hz) + nf_db

static func half_width_mhz(bw_hz: float) -> float:
	return REF_HALF_WIDTH_MHZ * sqrt(bw_hz / REF_BW_HZ)

## Attenuation (dB) of a signal `off_mhz` away from the tuned frequency.
static func selectivity_db(off_mhz: float, bw_hz: float) -> float:
	return minf(DETUNE_DB * pow(off_mhz / half_width_mhz(bw_hz), 2.0), MAX_REJECT_DB)

## Loss when a signal is wider than the filter (only part of it gets in).
static func occupancy_loss_db(signal_bw_hz: float, bw_hz: float) -> float:
	return maxf(0.0, 10.0 * log10(signal_bw_hz / bw_hz))

## Noise floor change relative to the reference bandwidth.
static func bandwidth_noise_db(bw_hz: float) -> float:
	return 10.0 * log10(bw_hz / REF_BW_HZ)

## Effective SNR of one signal (whose `snr` was computed at REF_BW_HZ) when
## tuned to `freq` with filter `bw_hz`.
static func signal_snr_at(s: Dictionary, freq: float, bw_hz: float) -> float:
	var off := absf(freq - float(s["freq"]))
	return float(s["snr"]) - bandwidth_noise_db(bw_hz) - occupancy_loss_db(float(s.get("bw_hz", 16000.0)), bw_hz) - selectivity_db(off, bw_hz)

## What the receiver hears tuned to `freq`: the strongest signal within the
## filter skirt, plus an interference analysis. Returns {} for static, else
## the signal dict with: eff (SINR used by gameplay), snr_only (SNR without
## other signals), interference_db (other signals relative to noise),
## interferers [ids].
static func reception(signals: Array, freq: float, bw_hz := REF_BW_HZ) -> Dictionary:
	var reach := 2.5 * half_width_mhz(bw_hz)
	var best := {}
	var best_snr := -INF
	for s in signals:
		if absf(freq - float(s["freq"])) > reach:
			continue
		var e := signal_snr_at(s, freq, bw_hz)
		if e > best_snr:
			best_snr = e
			best = s
	if best.is_empty():
		return {}
	# Other signals that leak through the filter add to the noise (SINR).
	var others: Array = []
	var ids: Array = []
	for s in signals:
		if s["id"] == best["id"]:
			continue
		var e := signal_snr_at(s, freq, bw_hz)
		if e > -30.0:
			others.append(e)
			ids.append(s["id"])
	var i_rel := db_sum(others) if not others.is_empty() else -INF
	var out: Dictionary = best.duplicate()
	out["snr_only"] = best_snr
	out["interference_db"] = i_rel
	out["interferers"] = ids
	# SINR = S / (N + I) with everything relative to N.
	out["eff"] = best_snr - (lin_to_db(1.0 + db_to_lin(i_rel)) if i_rel > -INF else 0.0)
	return out

## Steps through the band from `start` in `direction` (+1 up, -1 down) and
## returns the first frequency whose reception clears `squelch_db`, wrapping
## once. Returns -1.0 when nothing is found.
static func scan(signals: Array, start: float, direction: int, bw_hz := REF_BW_HZ, squelch_db := -6.0, f_min := 88.0, f_max := 108.0, step := 0.1) -> float:
	var steps := int(round((f_max - f_min) / step))
	var f := start
	var prev := reception(signals, start, bw_hz)
	for _k in steps:
		f = snappedf(f + direction * step, step)
		if f > f_max + 1e-6:
			f = f_min
		elif f < f_min - 1e-6:
			f = f_max
		var r := reception(signals, f, bw_hz)
		# Stop on a peak: rising into it and not rising after it.
		if not r.is_empty() and r["eff"] >= squelch_db:
			var rising: bool = prev.is_empty() or prev["id"] != r["id"] or prev["eff"] < r["eff"]
			var nxt := reception(signals, snappedf(f + direction * step, step), bw_hz)
			if rising and (nxt.is_empty() or nxt["id"] != r["id"] or nxt["eff"] <= r["eff"]):
				return f
		prev = r
	return -1.0

# ------------------------------------------------------------- antennas

## cos² polarisation mismatch between two linear antennas (degrees from
## vertical), capped by real-world cross-polar isolation.
static func polarization_loss_db(pol_a_deg: float, pol_b_deg: float) -> float:
	var c := absf(cos(deg_to_rad(pol_a_deg - pol_b_deg)))
	return minf(-20.0 * log10(maxf(c, 1e-6)), MAX_POL_LOSS_DB)

# ------------------------------------------------------------- multipath

## Rician K-factor (dB) for a path: line of sight keeps a strong direct
## component; any obstruction leaves only scattered paths (Rayleigh).
static func k_factor_db(obstacle_db: float) -> float:
	if obstacle_db <= 0.0:
		return 6.0
	if obstacle_db < 6.0:
		return 0.0
	return -INF

static func fading_name(k_db: float) -> String:
	if k_db == -INF:
		return "Rayleigh (no line of sight)"
	return "Rician K = %.0f dB" % k_db

## Nakagami m that matches a Rician K-factor (m = 1 is Rayleigh).
static func nakagami_m(k_db: float) -> float:
	if k_db == -INF:
		return 1.0
	var k := db_to_lin(k_db)
	return pow(k + 1.0, 2.0) / (2.0 * k + 1.0)

## Probability (0..1) that the instantaneous SNR falls below threshold.
static func outage_probability(mean_snr_db: float, threshold_db: float, k_db: float) -> float:
	var m := nakagami_m(k_db)
	var x := m * db_to_lin(threshold_db - mean_snr_db)
	return gamma_p(m, x)

## Regularised lower incomplete gamma P(a, x) (series; fine for a < 20).
static func gamma_p(a: float, x: float) -> float:
	if x <= 0.0:
		return 0.0
	if x > a + 60.0:
		return 1.0
	var term := 1.0 / a
	var total := term
	for n in range(1, 400):
		term *= x / (a + n)
		total += term
		if term < total * 1e-12:
			break
	return clampf(total * exp(-x + a * log(x) - lgamma(a)), 0.0, 1.0)

## log Γ(z) (Lanczos, g = 7).
static func lgamma(z: float) -> float:
	const C := [0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
		-176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7]
	if z < 0.5:
		return log(PI / absf(sin(PI * z))) - lgamma(1.0 - z)
	z -= 1.0
	var x: float = C[0]
	for i in range(1, 9):
		x += C[i] / (z + i)
	var t := z + 7.5
	return 0.5 * log(TAU) + (z + 0.5) * log(t) - t + log(x)

## One random fading sample (dB relative to the mean power) for the S-meter.
static func fade_sample_db(k_db: float, rng: RandomNumberGenerator) -> float:
	var k := 0.0 if k_db == -INF else db_to_lin(k_db)
	var los := sqrt(k / (k + 1.0))
	var sigma := sqrt(1.0 / (2.0 * (k + 1.0)))
	var re := los + rng.randfn(0.0, sigma)
	var im := rng.randfn(0.0, sigma)
	return 10.0 * log10(maxf(re * re + im * im, 1e-6))
