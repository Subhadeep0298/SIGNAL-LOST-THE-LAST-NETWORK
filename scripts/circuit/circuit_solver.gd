## A small electrical simulator for lab projects: modified nodal analysis
## with Newton iteration for the non-linear parts and backward Euler steps
## for time-domain runs. Pure and deterministic: give it a netlist, get
## node voltages, element currents and power back.
##
## It does not check whether a circuit makes sense; CircuitTopology does
## that first. The bench's existing circuit builder is separate and is not
## affected by this solver.
##
## Netlist: an Array of element dictionaries
##   {"id": "R1", "type": "R", "n": ["a", "b"], "value": 1000.0, ...}
## Node "0" is ground. Element types and their terminals:
##   R  resistor         [a, b]               value: ohms
##   V  voltage source   [plus, minus]        value: volts, r: internal ohms,
##                                           sine: {amp, freq} added in time runs,
##                                           pwl: [[t, volts], ...] replaces value
##   I  current source   [from, to]           value: amps pushed into "to"
##   C  capacitor        [a, b]               value: farads, ic: start volts
##   L  inductor         [a, b]               value: henries, r: winding ohms
##   D  diode / LED      [anode, cathode]     is, n (emission), rs
##   Z  zener diode      [anode, cathode]     vz: breakdown volts
##   Q  NPN transistor   [c, b, e]            beta, is
##   M  N-MOSFET         [d, g, s]            vt: threshold, k: A/V^2
##   OA op-amp           [plus, minus, out]   gain, vmax, vmin (output rails)
##   REG regulator       [in, gnd, out]       vout, drop (dropout), iq
##   T  transformer      [p1, p2, s1, s2]     ratio (secondary / primary)
##   SW switch           [a, b]               on: bool
##   RLY relay           [coil_a, coil_b, com, no]  r, l, pull_in (amps)
class_name CircuitSolver
extends RefCounted

const VT := 0.025852          # thermal voltage at 27 °C
const GMIN := 1e-12
const R_OFF := 1e9
const R_ON := 0.05
const MAX_ITER := 200

const ARITY := {"R": 2, "V": 2, "I": 2, "C": 2, "L": 2, "D": 2, "Z": 2, "Q": 3, "M": 3,
	"OA": 3, "REG": 3, "T": 4, "SW": 2, "RLY": 4}

var elements: Array = []
var node_index: Dictionary = {}   # node name -> row (ground is -1)
var node_names: Array = []
var _branch: Dictionary = {}       # element id -> extra unknown index
var _size := 0
var _time := 0.0
var _dt := 0.0                     # 0 means a DC operating point
var _prev_x := PackedFloat64Array()
var _junction: Dictionary = {}     # limiting memory for p-n junctions
var _relay_on: Dictionary = {}
var _gmin := GMIN
var _limited := false              # a junction was clamped this iteration
var _source_scale := 1.0
var last_error := ""

func _init(netlist: Array) -> void:
	for e in netlist:
		elements.append((e as Dictionary).duplicate(true))
	for e in elements:
		for nm in e["n"]:
			var s := String(nm)
			if s != "0" and not node_index.has(s):
				node_index[s] = node_names.size()
				node_names.append(s)
	_size = node_names.size()
	for e in elements:
		var t := String(e["type"])
		if t in ["V", "L", "OA", "REG", "T", "RLY"]:
			_branch[String(e["id"])] = _size
			_size += 1
	for e in elements:
		if String(e["type"]) == "RLY":
			_relay_on[String(e["id"])] = false

# ------------------------------------------------------------ public

## DC operating point. Capacitors are open, inductors are shorts.
func op() -> Dictionary:
	_dt = 0.0
	_time = 0.0
	_junction.clear()
	var x := _solve_robust(PackedFloat64Array())
	if x.is_empty():
		return {"ok": false, "error": last_error}
	return _report(x)

## Time-domain run from a DC start (capacitors at their "ic", or 0 V).
## Returns sampled node voltages and element currents, plus peaks.
func transient(t_end: float, dt: float, start_from_op := false) -> Dictionary:
	var x := PackedFloat64Array()
	x.resize(_size)
	if start_from_op:
		var o := op()
		if not o.get("ok", false):
			return o
		x = _prev_x.duplicate()
	else:
		_relay_on_reset()
	_prev_x = x.duplicate()
	_cap_state_init(start_from_op)
	var out := {"ok": true, "t": PackedFloat64Array(), "v": {}, "i": {}, "p_peak": {}, "v_peak": {}, "v_min": {}}
	for nm in node_names:
		out["v"][nm] = PackedFloat64Array()
		out["v_peak"][nm] = -INF
		out["v_min"][nm] = INF
	for e in elements:
		out["i"][String(e["id"])] = PackedFloat64Array()
		out["p_peak"][String(e["id"])] = 0.0
	_dt = dt
	var steps := int(ceil(t_end / dt))
	_time = 0.0
	for s in steps:
		_time = (s + 1) * dt
		var xn := _solve(x)
		if xn.is_empty():
			# Halve the step a few times before giving up.
			var ok := false
			for k in 4:
				_dt = dt / pow(2.0, k + 1)
				var t0 := _time - dt
				var xi := x
				var good := true
				for sub in int(pow(2.0, k + 1)):
					_time = t0 + (sub + 1) * _dt
					var xs := _solve(xi)
					if xs.is_empty():
						good = false
						break
					_advance_state(xs)
					xi = xs
				if good:
					xn = xi
					ok = true
					break
			_dt = dt
			if not ok:
				out["ok"] = false
				out["error"] = "The simulation did not settle at t = %.4f s." % _time
				return out
		else:
			_advance_state(xn)
		x = xn
		var rep := _report(x)
		out["t"].append(_time)
		for nm in node_names:
			var v: float = rep["v"][nm]
			out["v"][nm].append(v)
			out["v_peak"][nm] = maxf(out["v_peak"][nm], v)
			out["v_min"][nm] = minf(out["v_min"][nm], v)
		for id in rep["i"].keys():
			out["i"][id].append(float(rep["i"][id]))
			out["p_peak"][id] = maxf(out["p_peak"][id], float(rep["p"][id]))
	return out

## Copies a netlist with faults applied. A fault is
## {"id": element, "kind": "open"|"short"|"value"|"dead", "pin": terminal index, "factor": x}
static func apply_faults(netlist: Array, faults: Array) -> Array:
	var out: Array = []
	for e in netlist:
		out.append((e as Dictionary).duplicate(true))
	for f in faults:
		for i in out.size():
			var e: Dictionary = out[i]
			if String(e["id"]) != String(f.get("id", "")):
				continue
			var kind := String(f.get("kind", "open"))
			var t := String(e["type"])
			if kind == "open":
				var pin := int(f.get("pin", 0))
				var n: Array = e["n"]
				n[pin] = "open_%s_%d" % [e["id"], pin]
				# Keep the floating node from making the matrix singular.
				out.append({"id": "_leak_%s" % e["id"], "type": "R", "n": [n[pin], "0"], "value": R_OFF})
			elif kind == "short":
				var pins: Array = f.get("pins", [0, 1])
				out[i] = {"id": e["id"], "type": "R", "n": [e["n"][pins[0]], e["n"][pins[1]]], "value": 0.01, "faulted": t}
			elif kind == "value":
				e["value"] = float(e.get("value", 0.0)) * float(f.get("factor", 1.0))
			elif kind == "dead":
				# A dead regulator or op-amp: output stuck at zero.
				if t in ["REG"]:
					e["vout"] = 0.0
				elif t == "OA":
					e["vmax"] = 0.0
					e["vmin"] = 0.0
	return out

# ------------------------------------------------------------ solving

func _solve_robust(x0: PackedFloat64Array) -> PackedFloat64Array:
	var x := _solve(x0)
	if not x.is_empty():
		_settle_relays(x)
		return _prev_x
	# Gmin stepping: start with leaky nodes and tighten.
	var g := 1e-3
	var xs := x0
	var good := true
	while g >= GMIN * 0.99:
		_gmin = g
		var r := _solve(xs)
		if r.is_empty():
			good = false
			break
		xs = r
		g /= 10.0
	_gmin = GMIN
	if good:
		var r2 := _solve(xs)
		if not r2.is_empty():
			_settle_relays(r2)
			return _prev_x
	# Source stepping: ramp every source up from zero.
	xs = PackedFloat64Array()
	_junction.clear()
	for k in range(1, 11):
		_source_scale = k / 10.0
		var r3 := _solve(xs)
		if r3.is_empty():
			_source_scale = 1.0
			last_error = "The circuit has no stable operating point (check for loops or floating parts)."
			return PackedFloat64Array()
		xs = r3
	_source_scale = 1.0
	_settle_relays(xs)
	return _prev_x

func _settle_relays(x: PackedFloat64Array) -> void:
	var cur := x
	for k in 4:
		var changed := false
		for e in elements:
			if String(e["type"]) != "RLY":
				continue
			var id := String(e["id"])
			var i := absf(cur[_branch[id]])
			var pull := float(e.get("pull_in", 0.03))
			var on: bool = _relay_on[id]
			if not on and i >= pull:
				_relay_on[id] = true
				changed = true
			elif on and i < pull * 0.6:
				_relay_on[id] = false
				changed = true
		if not changed:
			break
		var r := _solve(cur)
		if r.is_empty():
			break
		cur = r
	_prev_x = cur

func _relay_on_reset() -> void:
	for id in _relay_on.keys():
		_relay_on[id] = false

func _solve(x0: PackedFloat64Array) -> PackedFloat64Array:
	var x := x0.duplicate()
	if x.size() != _size:
		x.resize(_size)
	for it in MAX_ITER:
		var a: Array = []
		for r in _size:
			var row := PackedFloat64Array()
			row.resize(_size)
			a.append(row)
		var b := PackedFloat64Array()
		b.resize(_size)
		_limited = false
		for r in node_names.size():
			a[r][r] += _gmin
		for e in elements:
			_stamp(e, a, b, x)
		var xn := _gauss(a, b)
		if xn.is_empty():
			last_error = "The circuit cannot be solved (a part is shorted or a node has no path)."
			return PackedFloat64Array()
		var conv := true
		for i in _size:
			var d := xn[i] - x[i]
			if not is_finite(xn[i]):
				last_error = "The simulation blew up."
				return PackedFloat64Array()
			if absf(d) > 1e-6 + 1e-6 * absf(xn[i]):
				conv = false
			# Damp large voltage swings so exponentials don't overshoot.
			if i < node_names.size() and absf(d) > 5.0:
				xn[i] = x[i] + signf(d) * 5.0
				conv = false
		x = xn
		if conv and it > 0 and not _limited:
			return x
	last_error = "The simulation did not converge."
	return PackedFloat64Array()

static func _gauss(a: Array, b: PackedFloat64Array) -> PackedFloat64Array:
	var n := b.size()
	var m: Array = []
	for r in n:
		var row: PackedFloat64Array = (a[r] as PackedFloat64Array).duplicate()
		row.append(b[r])
		m.append(row)
	for c in n:
		var piv := c
		var best := absf(m[c][c])
		for r in range(c + 1, n):
			if absf(m[r][c]) > best:
				best = absf(m[r][c])
				piv = r
		if best < 1e-18:
			return PackedFloat64Array()
		if piv != c:
			var tmp = m[c]
			m[c] = m[piv]
			m[piv] = tmp
		var pr: PackedFloat64Array = m[c]
		var inv := 1.0 / pr[c]
		for r in range(c + 1, n):
			var row2: PackedFloat64Array = m[r]
			var f := row2[c] * inv
			if f == 0.0:
				continue
			for k in range(c, n + 1):
				row2[k] -= f * pr[k]
			m[r] = row2
	var x := PackedFloat64Array()
	x.resize(n)
	for r in range(n - 1, -1, -1):
		var row3: PackedFloat64Array = m[r]
		var s := row3[n]
		for k in range(r + 1, n):
			s -= row3[k] * x[k]
		x[r] = s / row3[r]
	return x

# ------------------------------------------------------------ stamps

func _ni(name) -> int:
	var s := String(name)
	return -1 if s == "0" else int(node_index[s])

func _v(x: PackedFloat64Array, idx: int) -> float:
	return 0.0 if idx < 0 else x[idx]

static func _add(a: Array, r: int, c: int, val: float) -> void:
	if r < 0 or c < 0:
		return
	a[r][c] += val

static func _addb(b: PackedFloat64Array, r: int, val: float) -> void:
	if r >= 0:
		b[r] += val

func _conductance(a: Array, p: int, q: int, g: float) -> void:
	_add(a, p, p, g)
	_add(a, q, q, g)
	_add(a, p, q, -g)
	_add(a, q, p, -g)

## Linearised non-linear device: terminal currents i0 (into the device at
## each terminal) and their derivatives jac[k][j] with respect to the
## terminal voltages, at terminal voltages v0.
func _stamp_nl(a: Array, b: PackedFloat64Array, idx: Array, i0: Array, jac: Array, v0: Array) -> void:
	for k in idx.size():
		var rk: int = idx[k]
		if rk < 0:
			continue
		var rhs: float = i0[k]
		for j in idx.size():
			rhs -= jac[k][j] * v0[j]
			_add(a, rk, idx[j], jac[k][j])
		b[rk] -= rhs

func _source_value(e: Dictionary) -> float:
	var v := float(e.get("value", 0.0))
	if e.has("pwl"):
		v = _pwl(e["pwl"], _time)
	if e.has("sine") and _dt > 0.0:
		var s: Dictionary = e["sine"]
		v += float(s.get("amp", 0.0)) * sin(TAU * float(s.get("freq", 50.0)) * _time)
	return v * _source_scale

## Piecewise-linear source: [[t, value], ...], held flat past the ends.
static func _pwl(points: Array, t: float) -> float:
	if points.is_empty():
		return 0.0
	if t <= float(points[0][0]):
		return float(points[0][1])
	for k in range(1, points.size()):
		var t1 := float(points[k][0])
		if t <= t1:
			var t0 := float(points[k - 1][0])
			var v0 := float(points[k - 1][1])
			var v1 := float(points[k][1])
			return v0 + (v1 - v0) * (t - t0) / maxf(t1 - t0, 1e-12)
	return float(points[points.size() - 1][1])

func _stamp(e: Dictionary, a: Array, b: PackedFloat64Array, x: PackedFloat64Array) -> void:
	var t := String(e["type"])
	var id := String(e["id"])
	var n: Array = e["n"]
	match t:
		"R":
			_conductance(a, _ni(n[0]), _ni(n[1]), 1.0 / maxf(float(e["value"]), 1e-6))
		"SW":
			_conductance(a, _ni(n[0]), _ni(n[1]), 1.0 / (R_ON if bool(e.get("on", false)) else R_OFF))
		"V":
			var p := _ni(n[0])
			var m := _ni(n[1])
			var j: int = _branch[id]
			_add(a, p, j, 1.0)
			_add(a, m, j, -1.0)
			_add(a, j, p, 1.0)
			_add(a, j, m, -1.0)
			_add(a, j, j, -float(e.get("r", 0.0)))
			b[j] += _source_value(e)
		"I":
			var iv := _source_value(e)
			_addb(b, _ni(n[0]), -iv)
			_addb(b, _ni(n[1]), iv)
		"C":
			var p := _ni(n[0])
			var m := _ni(n[1])
			if _dt > 0.0:
				var geq := float(e["value"]) / _dt
				var vprev := float(e.get("_v", 0.0))
				_conductance(a, p, m, geq)
				_addb(b, p, geq * vprev)
				_addb(b, m, -geq * vprev)
		"L":
			var p := _ni(n[0])
			var m := _ni(n[1])
			var j: int = _branch[id]
			var ldt := float(e["value"]) / _dt if _dt > 0.0 else 0.0
			_add(a, p, j, 1.0)
			_add(a, m, j, -1.0)
			_add(a, j, p, 1.0)
			_add(a, j, m, -1.0)
			_add(a, j, j, -(ldt + float(e.get("r", 0.0))))
			b[j] += -ldt * float(e.get("_i", 0.0))
		"RLY":
			# Coil: resistance and inductance in series on its own branch.
			var p := _ni(n[0])
			var m := _ni(n[1])
			var j: int = _branch[id]
			var ldt := float(e.get("l", 0.0)) / _dt if _dt > 0.0 else 0.0
			_add(a, p, j, 1.0)
			_add(a, m, j, -1.0)
			_add(a, j, p, 1.0)
			_add(a, j, m, -1.0)
			_add(a, j, j, -(ldt + float(e.get("r", 120.0))))
			b[j] += -ldt * float(e.get("_i", 0.0))
			var on: bool = _relay_on.get(id, false)
			_conductance(a, _ni(n[2]), _ni(n[3]), 1.0 / (R_ON if on else R_OFF))
		"D", "Z":
			_stamp_diode(e, a, b, x)
		"Q":
			_stamp_bjt(e, a, b, x)
		"M":
			_stamp_mos(e, a, b, x)
		"OA":
			var vp := _ni(n[0])
			var vm := _ni(n[1])
			var o := _ni(n[2])
			var j: int = _branch[id]
			var gain := float(e.get("gain", 1e5))
			var hi := float(e.get("vmax", 12.0))
			var lo := float(e.get("vmin", 0.0))
			var mid := (hi + lo) / 2.0
			var half := maxf((hi - lo) / 2.0, 1e-3)
			var xin := _v(x, vp) - _v(x, vm)
			var arg := (gain * xin - mid) / half
			var th := tanh(clampf(arg, -40.0, 40.0))
			var f0 := mid + half * th
			var dfdx := gain * (1.0 - th * th)
			_add(a, o, j, 1.0)
			# Where the output sits now, as a fraction of the swing (-1..1).
			var u := (_v(x, o) - mid) / half
			var edge := 1.0 - 1e-6
			var sat_hi := u >= edge and f0 > hi - 0.01 * half
			var sat_lo := u <= -edge and f0 < lo + 0.01 * half
			if sat_hi or sat_lo:
				# Settled against a rail and the input agrees: out = f(in).
				_add(a, j, o, 1.0)
				_add(a, j, vp, -dfdx)
				_add(a, j, vm, dfdx)
				b[j] += f0 - dfdx * xin
			else:
				# Inverse form, gain*xin = mid + half*atanh(u): smooth in the
				# output, so feedback loops converge instead of bouncing
				# between the rails.
				var ul := clampf(u, -edge, edge)
				if ul != u:
					_limited = true
				var ol := mid + half * ul
				var d := 1.0 / (1.0 - ul * ul)
				var rhs := mid + half * 0.5 * log((1.0 + ul) / (1.0 - ul)) - d * ol
				_add(a, j, vp, 1.0)
				_add(a, j, vm, -1.0)
				_add(a, j, o, -d / gain)
				b[j] += rhs / gain
		"REG":
			var vi := _ni(n[0])
			var g := _ni(n[1])
			var o := _ni(n[2])
			var j: int = _branch[id]
			var vreg := float(e.get("vout", 5.0))
			var drop := float(e.get("drop", 2.0))
			var iq := float(e.get("iq", 0.005))
			var u := _v(x, vi) - _v(x, g)
			var res := _reg_curve(u, vreg, drop)
			var gout: float = res[0]
			var dg: float = res[1]
			# Constraint: V(out) - V(gnd) - g(V(in) - V(gnd)) = 0
			_add(a, j, o, 1.0)
			_add(a, j, g, -1.0 + dg)
			_add(a, j, vi, -dg)
			b[j] += gout - dg * u
			# Currents: out supplies -j, input draws it back plus quiescent.
			_add(a, o, j, 1.0)
			_add(a, vi, j, -1.0)
			var q := iq * clampf(u, 0.0, 1.0) * _source_scale
			_addb(b, vi, -q)
			_addb(b, g, q)
		"T":
			var p1 := _ni(n[0])
			var p2 := _ni(n[1])
			var s1 := _ni(n[2])
			var s2 := _ni(n[3])
			var j: int = _branch[id]
			var ratio := float(e.get("ratio", 1.0))
			_add(a, p1, j, 1.0)
			_add(a, p2, j, -1.0)
			_add(a, s1, j, -1.0 / ratio)
			_add(a, s2, j, 1.0 / ratio)
			_add(a, j, s1, 1.0)
			_add(a, j, s2, -1.0)
			_add(a, j, p1, -ratio)
			_add(a, j, p2, ratio)

## Regulator output for input u: the smaller of the set voltage and the
## input minus dropout, never below zero. Smooth so Newton behaves.
static func _reg_curve(u: float, vreg: float, drop: float) -> Array:
	var k := 0.05
	var a1 := vreg
	var a2 := u - drop
	# softmin(a1, a2)
	var m := minf(a1, a2)
	var e1 := exp(-(a1 - m) / k)
	var e2 := exp(-(a2 - m) / k)
	var sm := m - k * log(e1 + e2)
	var dsm := e2 / (e1 + e2)
	# softplus(sm)
	var sp: float
	var dsp: float
	if sm > 20.0 * k:
		sp = sm
		dsp = 1.0
	else:
		sp = k * log(1.0 + exp(sm / k))
		dsp = 1.0 / (1.0 + exp(-sm / k))
	return [sp, dsp * dsm]

func _pnjlim(key: String, vnew: float, nvt: float, isat: float) -> float:
	var vold: float = _junction.get(key, 0.0)
	var vcrit := nvt * log(nvt / (sqrt(2.0) * isat))
	if vnew > vcrit and absf(vnew - vold) > 2.0 * nvt:
		if vold > 0.0:
			var arg := 1.0 + (vnew - vold) / nvt
			vnew = vold + nvt * log(arg) if arg > 0.0 else vcrit
		else:
			vnew = nvt * log(vnew / nvt)
		_limited = true
	_junction[key] = vnew
	return vnew

static func _exp_safe(v: float) -> float:
	return exp(minf(v, 80.0))

## Diode current and conductance for junction voltage v.
func _junction_iv(v: float, isat: float, nvt: float) -> Array:
	var ex := _exp_safe(v / nvt)
	return [isat * (ex - 1.0), isat * ex / nvt]

func _stamp_diode(e: Dictionary, a: Array, b: PackedFloat64Array, x: PackedFloat64Array) -> void:
	var n: Array = e["n"]
	var pa := _ni(n[0])
	var pk := _ni(n[1])
	var id := String(e["id"])
	var isat := float(e.get("is", 1e-14))
	var nvt := float(e.get("n_emit", 1.0)) * VT
	var vd := _v(x, pa) - _v(x, pk)
	var vlim := _pnjlim(id + ":f", vd, nvt, isat)
	var fw := _junction_iv(vlim, isat, nvt)
	var i: float = fw[0]
	var g: float = fw[1]
	if String(e["type"]) == "Z":
		# Reverse breakdown: current isb·exp(x / VT) with x = -v - vz,
		# flowing cathode to anode. Each branch is linearised around its
		# own limited voltage.
		var vz := float(e.get("vz", 5.1))
		var isb := float(e.get("isb", 5e-3))
		var xl := _pnjlim(id + ":z", -vd - vz, VT, 1e-12)
		var b0 := isb * _exp_safe(xl / VT)
		var gb := b0 / VT
		var ieq := (i - g * vlim) - b0 + gb * (vz + xl)
		_conductance(a, pa, pk, g + gb + _gmin)
		_addb(b, pa, -ieq)
		_addb(b, pk, ieq)
		return
	var ieq2 := i - g * vlim
	_conductance(a, pa, pk, g + _gmin)
	_addb(b, pa, -ieq2)
	_addb(b, pk, ieq2)

func _stamp_bjt(e: Dictionary, a: Array, b: PackedFloat64Array, x: PackedFloat64Array) -> void:
	var n: Array = e["n"]
	var ci := _ni(n[0])
	var bi := _ni(n[1])
	var ei := _ni(n[2])
	var id := String(e["id"])
	var isat := float(e.get("is", 1e-14))
	var bf := float(e.get("beta", 100.0))
	var br := 1.0
	var vc := _v(x, ci)
	var vb := _v(x, bi)
	var ve := _v(x, ei)
	var vbe := _pnjlim(id + ":be", vb - ve, VT, isat)
	var vbc := _pnjlim(id + ":bc", vb - vc, VT, isat)
	var f := _junction_iv(vbe, isat, VT)
	var r := _junction_iv(vbc, isat, VT)
	var icc: float = f[0]
	var gbe: float = f[1]
	var iec: float = r[0]
	var gbc: float = r[1]
	var ic := icc - iec * (1.0 + 1.0 / br)
	var ib := icc / bf + iec / br
	var ie := -(ic + ib)
	# Derivatives with respect to (vc, vb, ve) at the limited voltages.
	var dic := [gbc * (1.0 + 1.0 / br), gbe - gbc * (1.0 + 1.0 / br), -gbe]
	var dib := [-gbc / br, gbe / bf + gbc / br, -gbe / bf]
	var die := [-(dic[0] + dib[0]), -(dic[1] + dib[1]), -(dic[2] + dib[2])]
	# Terminal voltages consistent with the limited junction voltages.
	var v0 := [ve + vbe - vbc, ve + vbe, ve]
	_stamp_nl(a, b, [ci, bi, ei], [ic, ib, ie], [dic, dib, die], v0)
	_conductance(a, ci, ei, _gmin)
	_conductance(a, bi, ei, _gmin)

func _stamp_mos(e: Dictionary, a: Array, b: PackedFloat64Array, x: PackedFloat64Array) -> void:
	var n: Array = e["n"]
	var di := _ni(n[0])
	var gi := _ni(n[1])
	var si := _ni(n[2])
	var vt := float(e.get("vt", 2.0))
	var k := float(e.get("k", 2.0))
	var lam := float(e.get("lambda", 0.01))
	var vd := _v(x, di)
	var vg := _v(x, gi)
	var vs := _v(x, si)
	var swap := vd < vs
	if swap:
		var tmp := vd
		vd = vs
		vs = tmp
	var vgs := vg - vs
	var vds := vd - vs
	# Smooth overdrive so the switch-on edge has a continuous slope.
	var sm := 0.04
	var z := (vgs - vt) / sm
	var vov := sm * log(1.0 + _exp_safe(z)) if z < 30.0 else vgs - vt
	var dvov := 1.0 / (1.0 + exp(-clampf(z, -60.0, 60.0)))
	var idd: float
	var gm: float
	var gds: float
	if vds < vov:
		idd = k * (vov * vds - vds * vds / 2.0) * (1.0 + lam * vds)
		gm = k * vds * dvov * (1.0 + lam * vds)
		gds = k * (vov - vds) * (1.0 + lam * vds) + k * (vov * vds - vds * vds / 2.0) * lam
	else:
		idd = 0.5 * k * vov * vov * (1.0 + lam * vds)
		gm = k * vov * dvov * (1.0 + lam * vds)
		gds = 0.5 * k * vov * vov * lam
	# Current into the (effective) drain, out of the source.
	var dd := [gds, gm, -gm - gds]   # d/d(vd, vg, vs)
	var ds := [-gds, -gm, gm + gds]
	var dg := [0.0, 0.0, 0.0]
	if swap:
		# Effective drain is the source node: map back.
		_stamp_nl(a, b, [si, gi, di], [idd, 0.0, -idd], [dd, dg, ds], [vd, vg, vs])
	else:
		_stamp_nl(a, b, [di, gi, si], [idd, 0.0, -idd], [dd, dg, ds], [vd, vg, vs])
	_conductance(a, di, si, _gmin + 1e-9)

# ------------------------------------------------------------ state

func _cap_state_init(from_op: bool) -> void:
	for e in elements:
		var t := String(e["type"])
		var n: Array = e["n"]
		if t == "C":
			if from_op:
				e["_v"] = _v(_prev_x, _ni(n[0])) - _v(_prev_x, _ni(n[1]))
			else:
				e["_v"] = float(e.get("ic", 0.0))
		elif t == "L" or t == "RLY":
			e["_i"] = _prev_x[_branch[String(e["id"])]] if from_op else 0.0

func _advance_state(x: PackedFloat64Array) -> void:
	for e in elements:
		var t := String(e["type"])
		var n: Array = e["n"]
		if t == "C":
			e["_i_now"] = float(e["value"]) / _dt * ((_v(x, _ni(n[0])) - _v(x, _ni(n[1]))) - float(e.get("_v", 0.0)))
			e["_v"] = _v(x, _ni(n[0])) - _v(x, _ni(n[1]))
		elif t == "L" or t == "RLY":
			e["_i"] = x[_branch[String(e["id"])]]
	_settle_relays_step(x)

func _settle_relays_step(x: PackedFloat64Array) -> void:
	for e in elements:
		if String(e["type"]) != "RLY":
			continue
		var id := String(e["id"])
		var i := absf(x[_branch[id]])
		var pull := float(e.get("pull_in", 0.03))
		if not _relay_on[id] and i >= pull:
			_relay_on[id] = true
		elif _relay_on[id] and i < pull * 0.6:
			_relay_on[id] = false

# ------------------------------------------------------------ results

func relay_closed(id: String) -> bool:
	return bool(_relay_on.get(id, false))

func _report(x: PackedFloat64Array) -> Dictionary:
	var v := {}
	for nm in node_names:
		v[nm] = x[node_index[nm]]
	var cur := {}
	var pw := {}
	for e in elements:
		var id := String(e["id"])
		var t := String(e["type"])
		var n: Array = e["n"]
		var va := _v(x, _ni(n[0]))
		var vb := _v(x, _ni(n[1]))
		var i := 0.0
		var p := 0.0
		match t:
			"R":
				i = (va - vb) / maxf(float(e["value"]), 1e-6)
				p = i * (va - vb)
			"SW":
				i = (va - vb) / (R_ON if bool(e.get("on", false)) else R_OFF)
				p = i * (va - vb)
			"V":
				i = -x[_branch[id]]       # delivered out of the + terminal
				p = -i * (va - vb)        # negative: a source supplies power
			"I":
				i = _source_value(e)
				p = -i * (vb - va)
			"C":
				i = float(e.get("_i_now", 0.0)) if _dt > 0.0 else 0.0
				p = i * (va - vb)
			"L", "RLY":
				i = x[_branch[id]]
				p = i * i * float(e.get("r", 0.0 if t == "L" else 120.0))
			"D", "Z":
				var nvt := float(e.get("n_emit", 1.0)) * VT
				var vd := va - vb
				i = float(e.get("is", 1e-14)) * (_exp_safe(vd / nvt) - 1.0)
				if t == "Z":
					i -= float(e.get("isb", 5e-3)) * _exp_safe((-vd - float(e.get("vz", 5.1))) / VT)
				p = i * vd
			"Q":
				var vc := _v(x, _ni(n[0]))
				var vbb := _v(x, _ni(n[1]))
				var ve := _v(x, _ni(n[2]))
				var isat := float(e.get("is", 1e-14))
				var icc := isat * (_exp_safe((vbb - ve) / VT) - 1.0)
				var iec := isat * (_exp_safe((vbb - vc) / VT) - 1.0)
				var ic := icc - iec * 2.0
				var ib := icc / float(e.get("beta", 100.0)) + iec
				i = ic
				p = ic * (vc - ve) + ib * (vbb - ve)
				e["_ib"] = ib
			"M":
				var vd2 := _v(x, _ni(n[0]))
				var vg := _v(x, _ni(n[1]))
				var vs := _v(x, _ni(n[2]))
				i = _mos_id(e, vd2, vg, vs)
				p = i * (vd2 - vs)
			"OA":
				i = -x[_branch[id]]
				p = 0.0
			"REG":
				i = -x[_branch[id]]
				var vin := va
				var vout := _v(x, _ni(n[2]))
				var vg2 := vb
				p = i * (vin - vout) + float(e.get("iq", 0.005)) * (vin - vg2)
			"T":
				i = x[_branch[id]]
				p = 0.0
		cur[id] = i
		pw[id] = p
	return {"ok": true, "v": v, "i": cur, "p": pw}

func _mos_id(e: Dictionary, vd: float, vg: float, vs: float) -> float:
	var sgn := 1.0
	if vd < vs:
		var t := vd
		vd = vs
		vs = t
		sgn = -1.0
	var vt := float(e.get("vt", 2.0))
	var k := float(e.get("k", 2.0))
	var lam := float(e.get("lambda", 0.01))
	var z := (vg - vs - vt) / 0.04
	var vov := 0.04 * log(1.0 + _exp_safe(z)) if z < 30.0 else vg - vs - vt
	var vds := vd - vs
	if vds < vov:
		return sgn * k * (vov * vds - vds * vds / 2.0) * (1.0 + lam * vds)
	return sgn * 0.5 * k * vov * vov * (1.0 + lam * vds)
