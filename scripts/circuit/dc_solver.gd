## Small nodal-analysis circuit solver for the bench multimeter.
##
## Finds the DC operating point of a board (and simple backward-Euler
## transients for RC circuits) with Newton-Raphson on the device models in
## DeviceModels. It is a gameplay-grade solver: a dense matrix, no ideal
## voltage sources (batteries have internal resistance), SPICE-style junction
## limiting, and a GMIN leak on every node. Inductors are their coil
## resistance (no AC). Typical board: under 12 nodes, about 10 iterations,
## about 1 ms on a desktop CPU.
class_name DCSolver
extends RefCounted

const GMIN := 1e-12
const MAX_ITER := 200
const TOL_V := 1e-7

## Element: {slot, type, nodes: {terminal: node}, p: model params}
## Circuit: {n: node count (0 is ground), elements: [], pin_node: {pin_ref: node}}

static func new_circuit(nodes: int) -> Dictionary:
	return {"n": nodes, "elements": [], "pin_node": {}}

static func add(circuit: Dictionary, slot: String, type: String, nodes: Dictionary, p: Dictionary) -> void:
	circuit["elements"].append({"slot": slot, "type": type, "nodes": nodes, "p": p})

const TERMINALS := {"R": ["a", "b"], "SW": ["a", "b"], "L": ["a", "b"], "C": ["a", "b"],
	"V": ["+", "-"], "D": ["a", "k"], "Q": ["c", "b", "e"]}

## Builds the circuit for a bench board. Ground is the battery's negative
## terminal (or node 0 if the blueprint has no supply).
static func from_board(bp: BlueprintData, placements: Dictionary, wires: Array) -> Dictionary:
	var parent := CircuitBuilder.build_groups(bp, placements, wires)
	var roots := {}
	var pin_node := {}
	var ground_root := ""
	if bp.supply_neg != "":
		ground_root = CircuitBuilder._find(parent, bp.supply_neg)
		roots[ground_root] = 0
	for slot in bp.slots:
		for pin in (slot["pins"] as Dictionary).keys():
			var ref: String = "%s.%s" % [slot["id"], pin]
			var r := CircuitBuilder._find(parent, ref)
			if not roots.has(r):
				roots[r] = roots.size() if ground_root != "" else roots.size() + 1
			pin_node[ref] = roots[r]
	var c := new_circuit(roots.size() + (0 if ground_root != "" else 1))
	c["pin_node"] = pin_node
	for slot in bp.slots:
		var pl: Dictionary = placements.get(slot["id"], {})
		if pl.is_empty():
			continue
		var m := DeviceModels.model(pl.get("item", ""))
		if m.is_empty():
			continue
		var names: Array = (slot["pins"] as Dictionary).keys()
		var want: Array = TERMINALS[m["type"]]
		var nodes := {}
		for i in want.size():
			var t: String = want[i]
			# Use the slot's matching pin name, else its pins in order (a
			# resistor in a capacitor slot still has two legs).
			var pin: String = t if names.has(t) else (names[i] if i < names.size() else "")
			if pin == "":
				nodes = {}
				break
			nodes[t] = pin_node["%s.%s" % [slot["id"], pin]]
		if nodes.size() == want.size():
			add(c, slot["id"], m["type"], nodes, m)
	return c

# ------------------------------------------------------------------ solve

## DC operating point. Returns {converged, iterations, v: Array (node volts),
## floating: {node: true}, currents: {slot: {terminal: amps into it}}}.
static func solve(circuit: Dictionary) -> Dictionary:
	return _newton(circuit, {}, 0.0)

## Backward-Euler transient from `initial` capacitor voltages ({slot: volts},
## missing = 0). Returns [{t, v}] for each step.
static func transient(circuit: Dictionary, dt: float, steps: int, initial := {}) -> Array:
	var vc := {}
	for e in circuit["elements"]:
		if e["type"] == "C":
			vc[e["slot"]] = float(initial.get(e["slot"], 0.0))
	var out: Array = []
	var guess: Array = []
	for k in steps:
		var r := _newton(circuit, vc, dt, guess)
		guess = r["v"]
		for e in circuit["elements"]:
			if e["type"] == "C":
				vc[e["slot"]] = r["v"][e["nodes"]["a"]] - r["v"][e["nodes"]["b"]]
		out.append({"t": (k + 1) * dt, "v": r["v"], "currents": r["currents"]})
	return out

static func _newton(circuit: Dictionary, vc: Dictionary, dt: float, guess: Array = []) -> Dictionary:
	var n: int = circuit["n"]
	var v: Array = guess.duplicate() if guess.size() == n else _zeros(n)
	var junction := {}     # limited junction voltages from the previous iteration
	var it := 0
	var converged := false
	while it < MAX_ITER:
		it += 1
		var g: Array = []
		for i in n:
			g.append(_zeros(n))
		var rhs := _zeros(n)
		for i in n:
			g[i][i] += GMIN
		junction["limited"] = false
		for ei in circuit["elements"].size():
			var e: Dictionary = circuit["elements"][ei]
			_stamp(e, ei, g, rhs, v, junction, vc, dt)
		var sol := _solve_linear(g, rhs, n)
		var dv := 0.0
		for i in range(1, n):
			dv = maxf(dv, absf(sol[i] - v[i]))
		v = sol
		v[0] = 0.0
		if dv < TOL_V and it > 1 and not junction["limited"]:
			converged = true
			break
	var res := {"converged": converged, "iterations": it, "v": v, "floating": floating_nodes(circuit), "currents": {}}
	for e in circuit["elements"]:
		res["currents"][e["slot"]] = _currents(e, v, vc, dt)
	return res

static func _zeros(n: int) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(0.0)
	return a

static func _conductance(g: Array, a: int, b: int, y: float) -> void:
	g[a][a] += y
	g[b][b] += y
	g[a][b] -= y
	g[b][a] -= y

static func _inject(rhs: Array, into: int, from: int, i: float) -> void:
	rhs[into] += i
	rhs[from] -= i

## SPICE pnjlim: keeps Newton from overshooting the exponential.
static func _limit(vnew: float, vold: float, nvt: float, i_s: float) -> float:
	var vcrit := nvt * log(nvt / (sqrt(2.0) * i_s))
	if vnew > vcrit and absf(vnew - vold) > 2.0 * nvt:
		if vold > 0.0:
			var arg := 1.0 + (vnew - vold) / nvt
			return vold + nvt * log(arg) if arg > 0.0 else vcrit
		return nvt * log(maxf(vnew / nvt, 1e-30))
	return vnew

static func _stamp(e: Dictionary, ei: int, g: Array, rhs: Array, v: Array, junction: Dictionary, vc: Dictionary, dt: float) -> void:
	var p: Dictionary = e["p"]
	var nd: Dictionary = e["nodes"]
	match e["type"]:
		"R", "SW", "L":
			_conductance(g, nd["a"], nd["b"], 1.0 / float(p["r"]))
		"V":
			var y := 1.0 / float(p["r"])
			_conductance(g, nd["+"], nd["-"], y)
			_inject(rhs, nd["+"], nd["-"], float(p["v"]) * y)
		"C":
			if dt > 0.0:
				var y: float = float(p["c"]) / dt
				_conductance(g, nd["a"], nd["b"], y)
				_inject(rhs, nd["a"], nd["b"], y * float(vc.get(e["slot"], 0.0)))
			else:
				_conductance(g, nd["a"], nd["b"], GMIN)
		"D":
			var nvt: float = float(p["n"]) * DeviceModels.VT
			var i_s: float = p["is"]
			var vd: float = v[nd["a"]] - v[nd["k"]]
			var vd_l := _limit(vd, junction.get(ei, 0.0), nvt, i_s)
			if absf(vd_l - vd) > 1e-9:
				junction["limited"] = true
			vd = vd_l
			junction[ei] = vd
			var ex := exp(minf(vd / nvt, 80.0))
			var id := i_s * (ex - 1.0)
			var gd := i_s / nvt * ex + GMIN
			_conductance(g, nd["a"], nd["k"], gd)
			_inject(rhs, nd["k"], nd["a"], id - gd * vd)
		"Q":
			var i_s: float = p["is"]
			var bf: float = p["bf"]
			var br: float = p["br"]
			var vt := DeviceModels.VT
			var j: Array = junction.get(ei, [0.0, 0.0])
			var vbe_raw: float = v[nd["b"]] - v[nd["e"]]
			var vbc_raw: float = v[nd["b"]] - v[nd["c"]]
			var vbe: float = _limit(vbe_raw, j[0], vt, i_s)
			var vbc: float = _limit(vbc_raw, j[1], vt, i_s)
			if absf(vbe - vbe_raw) > 1e-9 or absf(vbc - vbc_raw) > 1e-9:
				junction["limited"] = true
			junction[ei] = [vbe, vbc]
			var ef := exp(minf(vbe / vt, 80.0))
			var er := exp(minf(vbc / vt, 80.0))
			var ic := i_s * (ef - er) - i_s / br * (er - 1.0)
			var ib := i_s / bf * (ef - 1.0) + i_s / br * (er - 1.0)
			var dic_be := i_s / vt * ef
			var dic_bc := -i_s / vt * er - i_s / (br * vt) * er
			var dib_be := i_s / (bf * vt) * ef + GMIN
			var dib_bc := i_s / (br * vt) * er + GMIN
			var c: int = nd["c"]
			var b: int = nd["b"]
			var em: int = nd["e"]
			# Terminal currents into the device, linearised around (vbe, vbc):
			# f = f0 + d/dvbe * (vb - ve) + d/dvbc * (vb - vc).
			var rows := [[c, ic, dic_be, dic_bc], [b, ib, dib_be, dib_bc]]
			var ie := -(ic + ib)
			rows.append([em, ie, -(dic_be + dib_be), -(dic_bc + dib_bc)])
			for r in rows:
				var t: int = r[0]
				var f0: float = r[1]
				var d_be: float = r[2]
				var d_bc: float = r[3]
				g[t][b] += d_be + d_bc
				g[t][em] -= d_be
				g[t][c] -= d_bc
				rhs[t] -= f0 - d_be * vbe - d_bc * vbc

static func _currents(e: Dictionary, v: Array, vc: Dictionary, dt: float) -> Dictionary:
	var p: Dictionary = e["p"]
	var nd: Dictionary = e["nodes"]
	match e["type"]:
		"R", "SW", "L":
			var i: float = (v[nd["a"]] - v[nd["b"]]) / float(p["r"])
			return {"a": i, "b": -i}
		"V":
			var i: float = (v[nd["+"]] - v[nd["-"]] - float(p["v"])) / float(p["r"])
			return {"+": i, "-": -i}
		"C":
			var i := 0.0
			if dt > 0.0:
				i = float(p["c"]) / dt * ((v[nd["a"]] - v[nd["b"]]) - float(vc.get(e["slot"], 0.0)))
			return {"a": i, "b": -i}
		"D":
			var i := DeviceModels.diode_current(v[nd["a"]] - v[nd["k"]], p["is"], p["n"])
			return {"a": i, "k": -i}
		"Q":
			var q := DeviceModels.bjt_currents(v[nd["b"]] - v[nd["e"]], v[nd["b"]] - v[nd["c"]], p["is"], p["bf"], p["br"])
			return {"c": q["ic"], "b": q["ib"], "e": -q["ie"]}
	return {}

## Nodes with no DC path to ground (a meter on them reads OL).
static func floating_nodes(circuit: Dictionary) -> Dictionary:
	var n: int = circuit["n"]
	var adj: Array = []
	for i in n:
		adj.append([])
	for e in circuit["elements"]:
		if e["type"] == "C":
			continue
		var ns: Array = e["nodes"].values()
		for a in ns:
			for b in ns:
				if a != b:
					adj[a].append(b)
	var seen := {0: true}
	var stack: Array = [0]
	while not stack.is_empty():
		var x: int = stack.pop_back()
		for y in adj[x]:
			if not seen.has(y):
				seen[y] = true
				stack.append(y)
	var out := {}
	for i in n:
		if not seen.has(i):
			out[i] = true
	return out

## Gaussian elimination with partial pivoting. Rows/columns of ground (0)
## are dropped.
static func _solve_linear(g: Array, rhs: Array, n: int) -> Array:
	var m := n - 1
	var a: Array = []
	for i in m:
		var row: Array = []
		for j in m:
			row.append(g[i + 1][j + 1])
		row.append(rhs[i + 1])
		a.append(row)
	for col in m:
		var piv := col
		for r in range(col + 1, m):
			if absf(a[r][col]) > absf(a[piv][col]):
				piv = r
		if piv != col:
			var tmp = a[col]
			a[col] = a[piv]
			a[piv] = tmp
		var d: float = a[col][col]
		if absf(d) < 1e-30:
			continue
		for r in range(col + 1, m):
			var f: float = a[r][col] / d
			if f == 0.0:
				continue
			for k in range(col, m + 1):
				a[r][k] -= f * a[col][k]
	var x := _zeros(n)
	for i in range(m - 1, -1, -1):
		var s: float = a[i][m]
		for k in range(i + 1, m):
			s -= a[i][k] * x[k + 1]
		x[i + 1] = s / a[i][i] if absf(a[i][i]) > 1e-30 else 0.0
	return x

# --------------------------------------------------------------- readings

## Voltage between two board pins, as the bench multimeter shows it.
static func measure_voltage(circuit: Dictionary, res: Dictionary, pin_a: String, pin_b: String) -> Dictionary:
	var pn: Dictionary = circuit["pin_node"]
	if not pn.has(pin_a) or not pn.has(pin_b):
		return {"text": "OL (open: a probe is on a floating node)", "value": null}
	var na: int = pn[pin_a]
	var nb: int = pn[pin_b]
	if res["floating"].has(na) or res["floating"].has(nb):
		return {"text": "OL (open: a probe is on a floating node)", "value": null}
	var val: float = res["v"][na] - res["v"][nb]
	return {"text": "%.2f V" % val, "value": val}

## A real multimeter reading: the meter's 10 MΩ input is added between the
## probes before solving, so a node reached only through a non-conducting
## part shows the "ghost" voltage a real meter would. Nodes with no DC path
## at all read OL.
const METER_R := 1e7

static func meter_reading(circuit: Dictionary, pin_a: String, pin_b: String) -> Dictionary:
	var pn: Dictionary = circuit["pin_node"]
	var fl := floating_nodes(circuit)
	if not pn.has(pin_a) or not pn.has(pin_b) or fl.has(pn[pin_a]) or fl.has(pn[pin_b]):
		return {"text": "OL (open: a probe is on a floating node)", "value": null}
	var c := circuit.duplicate()
	c["elements"] = (circuit["elements"] as Array).duplicate()
	add(c, "_meter", "R", {"a": pn[pin_a], "b": pn[pin_b]}, {"r": METER_R})
	var res := solve(c)
	var val: float = res["v"][pn[pin_a]] - res["v"][pn[pin_b]]
	return {"text": "%.2f V" % val, "value": val}

## Current through a part (into its first terminal), as an ammeter in
## series would read it.
static func part_current(res: Dictionary, slot: String) -> Variant:
	var c: Dictionary = res["currents"].get(slot, {})
	if c.is_empty():
		return null
	return c.values()[0]
