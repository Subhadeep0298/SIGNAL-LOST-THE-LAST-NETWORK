## Component models for the electronics bench.
##
## GAMEPLAY-GRADE, NOT ENGINEERING-GRADE. These are the textbook first-order
## models (Ohm's law, ideal RC exponentials, the Shockley diode equation and
## the Ebers-Moll transistor with constant beta). They are accurate enough to
## teach how circuits behave and to give believable meter readings. They
## leave out temperature, tolerances, parasitics, breakdown, beta roll-off,
## capacitor ESR/leakage and everything AC/RF. Do not use them to design
## real hardware; use a SPICE simulator for that. See docs/electronics-sim.md.
class_name DeviceModels
extends RefCounted

## Thermal voltage kT/q at 27 °C.
const VT := 0.025852

## Electrical model for each item that can sit in a bench slot.
## type: R (resistor), V (battery: EMF + internal resistance), C, L (DC: coil
## resistance), D (diode: saturation current, emission coefficient),
## Q (NPN: saturation current, forward/reverse beta), SW (closed switch).
## Items without an entry (antennas, rods, coax) have no DC model.
const MODELS := {
	"resistor_220": {"type": "R", "r": 220.0, "p_max": 0.25},
	"resistor_10k": {"type": "R", "r": 10000.0, "p_max": 0.25},
	"capacitor_ceramic": {"type": "C", "c": 100e-9},
	"capacitor_variable": {"type": "C", "c": 150e-12},
	"inductor_coil": {"type": "L", "l": 0.3e-6, "r": 0.05},
	"speaker": {"type": "R", "r": 6.5},          # voice-coil DC resistance of an 8 ohm speaker
	"switch_toggle": {"type": "SW", "r": 0.02},
	"battery_9v": {"type": "V", "v": 9.0, "r": 1.5},
	# LED: Vf = 2.0 V at 20 mA (n = 2). If max 40 mA.
	"led_red": {"type": "D", "is": 3.2e-19, "n": 2.0, "i_max": 0.04},
	# Germanium 1N34A: about 0.3 V at 1 mA.
	"diode_germanium": {"type": "D", "is": 2.5e-7, "n": 1.4, "i_max": 0.05},
	# 2N3904: Is 6.7 fA, hFE 150 (datasheet 100-300), beta_r 4.
	"transistor_npn": {"type": "Q", "is": 6.734e-15, "bf": 150.0, "br": 4.0, "p_max": 0.625},
}

static func model(item_id: String) -> Dictionary:
	return MODELS.get(item_id, {})

# ---------------------------------------------------------------- resistors

static func ohm_current(v: float, r: float) -> float:
	return v / r

static func power(v: float, i: float) -> float:
	return v * i

static func series(rs: Array) -> float:
	var t := 0.0
	for r in rs:
		t += float(r)
	return t

static func parallel(rs: Array) -> float:
	var g := 0.0
	for r in rs:
		g += 1.0 / float(r)
	return 1.0 / g if g > 0.0 else INF

static func divider(vin: float, r_top: float, r_bottom: float) -> float:
	return vin * r_bottom / (r_top + r_bottom)

# --------------------------------------------------------------- capacitors

static func rc_tau(r: float, c: float) -> float:
	return r * c

## Capacitor voltage t seconds after a step from v0 towards vs through R.
## Charging and discharging are the same equation (vs = 0 discharges).
static func rc_voltage(v0: float, vs: float, tau: float, t: float) -> float:
	return vs + (v0 - vs) * exp(-t / tau)

## Current into the capacitor at time t (positive while charging).
static func rc_current(v0: float, vs: float, r: float, tau: float, t: float) -> float:
	return (vs - v0) / r * exp(-t / tau)

## Time for the capacitor to go from v0 to v on its way to vs.
static func rc_time_to(v0: float, vs: float, v: float, tau: float) -> float:
	var ratio := (v - vs) / (v0 - vs)
	return -tau * log(ratio) if ratio > 0.0 else INF

static func cap_energy(c: float, v: float) -> float:
	return 0.5 * c * v * v

# ------------------------------------------------------------------- diodes

## Shockley equation: I = Is (exp(V / nVt) - 1).
static func diode_current(v: float, i_s: float, n: float) -> float:
	return i_s * (exp(minf(v / (n * VT), 80.0)) - 1.0)

## Forward voltage at current i.
static func diode_voltage(i: float, i_s: float, n: float) -> float:
	return n * VT * log(i / i_s + 1.0)

## Series resistor + diode from a supply: solves Vs = I R + Vd(I) by
## bisection on the current. Returns {i, vd}.
static func diode_series(vs: float, r: float, i_s: float, n: float) -> Dictionary:
	if vs <= 0.0:
		var i_rev := -i_s
		return {"i": i_rev, "vd": vs - i_rev * r}
	var lo := 0.0
	var hi := vs / r
	for _k in 80:
		var mid := 0.5 * (lo + hi)
		if mid * r + diode_voltage(mid, i_s, n) > vs:
			hi = mid
		else:
			lo = mid
	var i := 0.5 * (lo + hi)
	return {"i": i, "vd": diode_voltage(i, i_s, n)}

# -------------------------------------------------------------- transistors

## Ebers-Moll (transport form) NPN. Returns {ic, ib, ie}.
static func bjt_currents(vbe: float, vbc: float, i_s: float, bf: float, br: float) -> Dictionary:
	var ef := exp(minf(vbe / VT, 80.0)) - 1.0
	var er := exp(minf(vbc / VT, 80.0)) - 1.0
	var ic := i_s * (ef - er) - i_s / br * er
	var ib := i_s / bf * ef + i_s / br * er
	return {"ic": ic, "ib": ib, "ie": ic + ib}

## Operating region from the junction voltages (0.5 V turn-on rule of thumb).
static func bjt_region(vbe: float, vbc: float) -> String:
	var be := vbe > 0.5
	var bc := vbc > 0.4
	if be and bc:
		return "saturation"
	if be:
		return "active"
	if bc:
		return "reverse"
	return "cutoff"

## Hand-calculation of a common-emitter switch (what you would do on paper):
## base resistor rb from vin, collector load rc from vcc.
## Returns {region, ib, ic, vce}. Uses Vbe(on) 0.7 V and Vce(sat) 0.2 V.
static func bjt_switch(vin: float, rb: float, vcc: float, rc: float, beta: float) -> Dictionary:
	if vin <= 0.7:
		return {"region": "cutoff", "ib": 0.0, "ic": 0.0, "vce": vcc}
	var ib := (vin - 0.7) / rb
	var ic_sat := (vcc - 0.2) / rc
	if beta * ib >= ic_sat:
		return {"region": "saturation", "ib": ib, "ic": ic_sat, "vce": 0.2}
	var ic := beta * ib
	return {"region": "active", "ib": ib, "ic": ic, "vce": vcc - ic * rc}

# ------------------------------------------------------------------ format

static func si(value: float, unit: String) -> String:
	var a := absf(value)
	if a >= 1.0 or a == 0.0:
		return "%.2f %s" % [value, unit]
	if a >= 1e-3:
		return "%.1f m%s" % [value * 1e3, unit]
	if a >= 1e-6:
		return "%.1f µ%s" % [value * 1e6, unit]
	return "%.1f n%s" % [value * 1e9, unit]
