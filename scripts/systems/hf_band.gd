## Long distance radio on short wave (Chapter 4). Signals bounce off the
## ionosphere, so the right band depends on the hour and the distance:
##   - above the maximum usable frequency (MUF) a signal passes into space;
##   - in daylight the lower ionosphere soaks up low frequencies;
##   - low bands are noisier.
## A gameplay approximation of real HF planning, not a propagation model.
class_name HfBand
extends RefCounted

const BANDS := {
	"80m": {"name": "80 m", "mhz": 3.7},
	"40m": {"name": "40 m", "mhz": 7.1},
	"20m": {"name": "20 m", "mhz": 14.2},
	"15m": {"name": "15 m", "mhz": 21.2},
}
const BAND_ORDER := ["80m", "40m", "20m", "15m"]
const HOP_KM := 3000.0
const NEED_SNR := 10.0
## Beamwidth of the wire beam on the workshop roof (degrees).
const BEAM := 70.0
const BASE_DB := 42.0

## Critical frequency of the F layer (MHz): highest in mid afternoon.
static func critical_mhz(hour: float) -> float:
	return 6.0 + 3.0 * cos((hour - 14.0) / 24.0 * TAU)

## 0 at night to 1 around noon.
static func daylight(hour: float) -> float:
	if hour < 6.0 or hour > 19.5:
		return 0.0
	return clampf(sin((hour - 6.0) / 13.5 * PI), 0.0, 1.0)

static func hops(km: float) -> int:
	return maxi(1, int(ceil(km / HOP_KM)))

## Maximum usable frequency for a path (MHz).
static func muf(km: float, hour: float) -> float:
	return critical_mhz(hour) * (1.0 + 2.2 * minf(km / hops(km), HOP_KM) / HOP_KM)

static func absorption_db(mhz: float, km: float, hour: float) -> float:
	return 420.0 * daylight(hour) * hops(km) / pow(mhz + 1.0, 2.0)

static func noise_db(mhz: float) -> float:
	return 22.0 - 18.0 * log(mhz) / log(10.0)

static func spread_db(km: float) -> float:
	return 20.0 * log(maxf(km, 240.0) / 240.0) / log(10.0) + 3.0 * (hops(km) - 1)

static func aim_db(beam_deg: float, bearing: float) -> float:
	var d := absf(fposmod(beam_deg - bearing + 180.0, 360.0) - 180.0)
	return minf(12.0 * pow(d / BEAM, 2.0), 20.0)

## {ok, snr, muf, open, why}: whether a call would get through, and the
## reason in words when it wouldn't.
static func path(band: String, km: float, bearing: float, beam_deg: float, hour: float) -> Dictionary:
	var f := float(BANDS[band]["mhz"])
	var m := muf(km, hour)
	var out := {"muf": m, "open": f <= m, "snr": -99.0, "ok": false, "why": ""}
	if f > m:
		out["why"] = "%.1f MHz is above the highest usable frequency for this path (%.1f MHz). The signal passes straight into space. Go lower, or wait for the afternoon." % [f, m]
		return out
	var ab := absorption_db(f, km, hour)
	var aim := aim_db(beam_deg, bearing)
	var s := BASE_DB - spread_db(km) - ab - noise_db(f) - aim
	out["snr"] = s
	out["ok"] = s >= NEED_SNR
	if not out["ok"]:
		if aim >= 3.0 and s + aim >= NEED_SNR:
			out["why"] = "The path is open, but the beam points the wrong way."
		elif ab >= 5.0:
			out["why"] = "Daylight soaks up this band (%.0f dB lost). Go higher, or wait for dark." % ab
		else:
			out["why"] = "Too weak over this distance. A higher band loses less, if it's still under the usable limit."
	return out
