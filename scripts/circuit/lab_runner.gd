## Runs a lab project's tests through CircuitSolver: builds the netlist from
## the player's choices and any hidden faults, checks the topology, solves
## each test case and compares the readings with the targets.
class_name LabRunner
extends RefCounted

## picks: choice id -> option index. faults: active faults (repair).
static func build_netlist(p: LabProjectData, picks: Dictionary, faults: Array = [], overrides: Dictionary = {}) -> Array:
	var net: Array = []
	var remove := {}
	var set_fields := {}
	for c in p.choices:
		var cid := String(c["id"])
		var opts: Array = c["options"]
		var idx := clampi(int(picks.get(cid, c.get("start", 0))), 0, opts.size() - 1)
		var field := String(c.get("field", "value"))
		if field == "_present":
			if not bool(opts[idx]):
				remove[String(c.get("target", cid))] = true
		else:
			if not set_fields.has(cid):
				set_fields[cid] = {}
			set_fields[cid][field] = opts[idx]
	for e in p.netlist:
		var id := String(e["id"])
		if remove.has(id):
			continue
		var d: Dictionary = (e as Dictionary).duplicate(true)
		for k in set_fields.get(id, {}).keys():
			d[k] = set_fields[id][k]
		for k in overrides.get(id, {}).keys():
			d[k] = overrides[id][k]
		net.append(d)
	return CircuitSolver.apply_faults(net, faults)

static func option_label(c: Dictionary, idx: int) -> String:
	var labels: Array = c.get("labels", [])
	if idx >= 0 and idx < labels.size():
		return String(labels[idx])
	return str(c["options"][idx])

## Readings at the project's normal conditions (the first test's setup),
## for the multimeter and the oscilloscope.
static func measure(p: LabProjectData, picks: Dictionary, faults: Array = []) -> Dictionary:
	var base: Dictionary = p.tests[0] if not p.tests.is_empty() else {}
	var net := build_netlist(p, picks, faults, base.get("set", {}))
	var topo := CircuitTopology.validate(net)
	if not topo["ok"]:
		return {"ok": false, "error": String(topo["errors"][0])}
	var s := CircuitSolver.new(net)
	if base.has("tran"):
		var tr: Array = base["tran"]
		var r := s.transient(float(tr[0]), float(tr[1]), bool(base.get("from_op", false)))
		if r.get("ok", false):
			r["tran"] = true
		return r
	return s.op()

## {"pass", "tests": [...], "burnt": [ids], "error"}
static func evaluate(p: LabProjectData, picks: Dictionary, faults: Array = []) -> Dictionary:
	var out := {"pass": true, "tests": [], "burnt": [], "error": ""}
	var ratings := {}
	for e in p.netlist:
		if e.has("rating"):
			ratings[String(e["id"])] = float(e["rating"])
	for t in p.tests:
		var net := build_netlist(p, picks, faults, t.get("set", {}))
		var res := {"label": String(t.get("label", "Test")), "pass": true, "checks": [], "error": ""}
		var topo := CircuitTopology.validate(net)
		if not topo["ok"]:
			res["pass"] = false
			res["error"] = String(topo["errors"][0])
			out["tests"].append(res)
			out["pass"] = false
			continue
		var s := CircuitSolver.new(net)
		var r: Dictionary
		var tran: bool = t.has("tran")
		if tran:
			var tr: Array = t["tran"]
			r = s.transient(float(tr[0]), float(tr[1]), bool(t.get("from_op", false)))
		else:
			r = s.op()
		if not r.get("ok", false):
			res["pass"] = false
			res["error"] = String(r.get("error", "The circuit could not be simulated."))
			out["tests"].append(res)
			out["pass"] = false
			continue
		for c in t.get("checks", []):
			var chk := _check(c, r, s, tran)
			res["checks"].append(chk)
			if not chk["pass"]:
				res["pass"] = false
		# Every part with a power rating is checked in every test.
		for id in ratings.keys():
			var pw := _power(r, id, tran)
			if is_nan(pw):
				continue
			if pw > ratings[id]:
				res["pass"] = false
				res["checks"].append({"label": "%s power" % _label_of(p, id), "value": pw, "text": "%s: %s, rated %s: it overheats" % [_label_of(p, id), fmt(pw, "W"), fmt(ratings[id], "W")], "pass": false})
				if not out["burnt"].has(id):
					out["burnt"].append(id)
		out["tests"].append(res)
		if not res["pass"]:
			out["pass"] = false
	return out

static func _label_of(p: LabProjectData, id: String) -> String:
	for e in p.netlist:
		if String(e["id"]) == id:
			return String(e.get("label", id))
	return id

static func _power(r: Dictionary, id: String, tran: bool) -> float:
	if tran:
		return float(r["p_peak"].get(id, NAN))
	return absf(float(r["p"].get(id, NAN))) if r["p"].has(id) else NAN

static func _check(c: Dictionary, r: Dictionary, s: CircuitSolver, tran: bool) -> Dictionary:
	var what := String(c["what"])
	var label := String(c.get("label", what))
	var val := 0.0
	var unit := "V"
	match what:
		"v":
			val = float(r["v"][String(c["node"])][-1]) if tran else float(r["v"].get(String(c["node"]), 0.0))
		"vpeak", "vmin", "ripple":
			if not tran:
				val = float(r["v"].get(String(c["node"]), 0.0))
				if what == "ripple":
					val = 0.0
			else:
				var arrv := _window(r, r["v"].get(String(c["node"]), PackedFloat64Array()), float(c.get("after", 0.0)))
				var mx := -INF
				var mn := INF
				for x in arrv:
					mx = maxf(mx, x)
					mn = minf(mn, x)
				if arrv.is_empty():
					mx = 0.0
					mn = 0.0
				val = mx if what == "vpeak" else (mn if what == "vmin" else mx - mn)
		"ipeak":
			unit = "A"
			if tran:
				var arri := _window(r, r["i"].get(String(c["id"]), PackedFloat64Array()), float(c.get("after", 0.0)))
				for x in arri:
					val = maxf(val, absf(x))
			else:
				val = absf(float(r["i"].get(String(c["id"]), 0.0)))
		"i":
			unit = "A"
			if tran:
				var arr: PackedFloat64Array = r["i"].get(String(c["id"]), PackedFloat64Array())
				val = arr[arr.size() - 1] if arr.size() > 0 else 0.0
			else:
				val = float(r["i"].get(String(c["id"]), 0.0))
			if bool(c.get("invert", false)):
				val = -val
			if bool(c.get("abs", false)):
				val = absf(val)
		"p":
			unit = "W"
			val = _power(r, String(c["id"]), tran)
		"relay":
			var want := bool(c.get("closed", true))
			var closed := s.relay_closed(String(c["id"]))
			return {"label": label, "value": 1.0 if closed else 0.0, "pass": closed == want,
				"text": "%s: %s (wanted %s)" % [label, "closed" if closed else "open", "closed" if want else "open"]}
		"tcross":
			unit = "s"
			val = INF
			var arr2: PackedFloat64Array = r["v"].get(String(c["node"]), PackedFloat64Array())
			var below := bool(c.get("below", true))
			var thr := float(c.get("threshold", 1.0))
			for k in arr2.size():
				if (below and arr2[k] < thr) or (not below and arr2[k] > thr):
					val = float(r["t"][k])
					break
	var lo := float(c.get("min", -INF))
	var hi := float(c.get("max", INF))
	var ok := val >= lo and val <= hi
	var want_txt := ""
	if lo > -INF and hi < INF:
		want_txt = "%s to %s" % [fmt(lo, unit), fmt(hi, unit)]
	elif lo > -INF:
		want_txt = "at least %s" % fmt(lo, unit)
	else:
		want_txt = "at most %s" % fmt(hi, unit)
	var got := "never" if is_inf(val) else fmt(val, unit)
	return {"label": label, "value": val, "unit": unit, "min": lo, "max": hi, "pass": ok,
		"text": "%s: %s (wanted %s)" % [label, got, want_txt]}

## The samples of a transient trace from time `after` onwards.
static func _window(r: Dictionary, arr: PackedFloat64Array, after: float) -> PackedFloat64Array:
	if after <= 0.0:
		return arr
	var t: PackedFloat64Array = r["t"]
	for k in t.size():
		if t[k] >= after:
			return arr.slice(k)
	return PackedFloat64Array()

## Engineering format: 4.7 mA, 12.0 V, 350 mW, 1.10 s.
static func fmt(v: float, unit: String) -> String:
	if is_inf(v) or is_nan(v):
		return "--"
	var a := absf(v)
	if unit == "s":
		return "%.2f s" % v if a >= 1.0 else "%.0f ms" % (v * 1000.0)
	if a >= 1000.0:
		return "%.1f k%s" % [v / 1000.0, unit]
	if a >= 1.0 or a == 0.0:
		return "%.2f %s" % [v, unit]
	if a >= 1e-3:
		return "%.1f m%s" % [v * 1000.0, unit]
	if a >= 1e-6:
		return "%.1f µ%s" % [v * 1e6, unit]
	return "0 %s" % unit
