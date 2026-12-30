## A satellite pass over the earth station dish: where the satellite is in
## the sky, how its frequency shifts, and how well the dish hears it. Pure
## maths with no state, so the tracking screen and the tests share it.
##
## Simplified on purpose: the path is a straight chord on the sky plot, the
## Doppler curve is the usual S shape, and the link budget is one line.
class_name SatPass
extends RefCounted

## How long a pass lasts on screen (seconds).
const DURATION := 75.0
## Game minutes between passes (one orbit).
const ORBIT_MIN := 95.0
const ALTITUDE_KM := 550.0
## Half-power beamwidth of the repaired dish (degrees).
const BEAMWIDTH := 16.0
const MAX_DOPPLER_KHZ := 10.0
## Receiver bandwidth: this much mistuning costs 12 dB.
const TUNE_WIDTH_KHZ := 3.0
## SNR straight overhead with perfect aim and tuning.
const PEAK_SNR := 25.0
## Data comes through above this.
const LOCK_SNR := 10.0
## Seconds of good lock a full download needs.
const LOCK_SECONDS := 26.0
## How fast the old dish motors turn, in sky plot units a second.
const SLEW := 0.2

## The chord of pass n: [rise point, set point] on the unit sky plot
## (north is up, the centre is straight overhead). Deterministic per pass.
static func chord(n: int) -> Array:
	var h := absi(hash("lantern-pass-%d" % n))
	var dir := deg_to_rad(float(h % 360))
	var miss := 0.15 + float((h / 360) % 40) / 100.0
	if (h / 14400) % 2 == 0:
		miss = -miss
	var along := Vector2(sin(dir), -cos(dir))
	var side := Vector2(-along.y, along.x)
	var half := sqrt(1.0 - miss * miss)
	return [side * miss - along * half, side * miss + along * half]

## Sky plot position at t seconds into pass n.
static func sky(n: int, t: float) -> Vector2:
	var c := chord(n)
	return (c[0] as Vector2).lerp(c[1], clampf(t / DURATION, 0.0, 1.0))

static func azimuth(p: Vector2) -> float:
	return fposmod(rad_to_deg(atan2(p.x, -p.y)), 360.0)

static func elevation(p: Vector2) -> float:
	return 90.0 * (1.0 - clampf(p.length(), 0.0, 1.0))

static func _unit(p: Vector2) -> Vector3:
	var az := deg_to_rad(azimuth(p))
	var el := deg_to_rad(elevation(p))
	return Vector3(cos(el) * sin(az), sin(el), -cos(el) * cos(az))

## Angle between two directions in the sky (degrees).
static func angle_between(a: Vector2, b: Vector2) -> float:
	return rad_to_deg(acos(clampf(_unit(a).dot(_unit(b)), -1.0, 1.0)))

## Frequency shift in kHz: high as it approaches, low as it leaves.
static func doppler_khz(t: float) -> float:
	var u := 1.0 - 2.0 * clampf(t / DURATION, 0.0, 1.0)
	return MAX_DOPPLER_KHZ * u / sqrt(u * u + 0.09) * sqrt(1.09)

## Distance to the satellite at an elevation (km).
static func slant_km(el: float) -> float:
	var re := 6371.0
	var s := sin(deg_to_rad(maxf(el, 0.0)))
	return sqrt(re * re * s * s + 2.0 * re * ALTITUDE_KM + ALTITUDE_KM * ALTITUDE_KM) - re * s

## Signal to noise (dB) with the dish at `aim` and the receiver tuned
## `tune_khz` away from the nominal frequency.
static func snr(n: int, t: float, aim: Vector2, tune_khz: float) -> float:
	var p := sky(n, t)
	var far := 20.0 * log(slant_km(elevation(p)) / ALTITUDE_KM) / log(10.0)
	var off := minf(12.0 * pow(angle_between(p, aim) / BEAMWIDTH, 2.0), 40.0)
	var mis := minf(12.0 * pow((tune_khz - doppler_khz(t)) / TUNE_WIDTH_KHZ, 2.0), 40.0)
	return PEAK_SNR - far - off - mis

## Where the dish points after `delta` seconds of turning towards a target.
static func slew(from: Vector2, to: Vector2, delta: float) -> Vector2:
	return from.move_toward(to, SLEW * delta)
