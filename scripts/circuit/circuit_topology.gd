## Checks that a netlist is a circuit the solver can work with, before any
## numbers are computed: known parts, the right number of pins, a ground,
## no part left dangling, no voltage sources fighting in a loop, and a DC
## path to ground from every node. Kept apart from CircuitSolver so a bad
## layout gets a plain explanation instead of a maths error.
class_name CircuitTopology
extends RefCounted

## Returns {"ok": bool, "errors": [String], "warnings": [String]}.
static func validate(netlist: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var ids := {}
	var pins := {}        # node -> number of terminals touching it
	var has_ground := false
	for e in netlist:
		if not (e is Dictionary) or not e.has("id") or not e.has("type") or not e.has("n"):
			errors.append("A part is missing its name, type or connections.")
			continue
		var id := String(e["id"])
		var t := String(e["type"])
		if ids.has(id):
			errors.append("Two parts are both called %s." % id)
		ids[id] = true
		if not CircuitSolver.ARITY.has(t):
			errors.append("%s is an unknown kind of part (%s)." % [id, t])
			continue
		var n: Array = e["n"]
		if n.size() != int(CircuitSolver.ARITY[t]):
			errors.append("%s needs %d connections, not %d." % [id, CircuitSolver.ARITY[t], n.size()])
			continue
		for nm in n:
			var s := String(nm)
			if s == "0":
				has_ground = true
			pins[s] = int(pins.get(s, 0)) + 1
		if t in ["R", "C", "L"] and float(e.get("value", 0.0)) <= 0.0:
			errors.append("%s needs a value above zero." % id)
		if t in ["R", "C", "L", "D", "Z", "SW", "V", "I"] and String(n[0]) == String(n[1]):
			if t == "V":
				errors.append("%s has both terminals on the same node: a dead short across the source." % id)
			else:
				warnings.append("%s has both ends on the same node and does nothing." % id)
	if not errors.is_empty():
		return {"ok": false, "errors": errors, "warnings": warnings}
	if not has_ground:
		errors.append("Nothing is connected to ground (node 0), so no voltage can be measured.")
	for nm in pins.keys():
		if nm != "0" and int(pins[nm]) < 2:
			warnings.append("Node %s only touches one pin, so nothing flows through it." % nm)
	# Voltage sources, inductors, transformer windings and op-amp/regulator
	# outputs all fix a voltage or a short. A loop made only of those has no
	# single answer.
	var uf := {}
	for e in netlist:
		var t := String(e["type"])
		var pairs: Array = []
		var n: Array = e["n"]
		match t:
			"V", "L":
				pairs.append([n[0], n[1]])
			"T":
				pairs.append([n[2], n[3]])
			"OA":
				pairs.append([n[2], "0"])
			"REG":
				pairs.append([n[2], n[1]])
		for pr in pairs:
			var ra := _find(uf, String(pr[0]))
			var rb := _find(uf, String(pr[1]))
			if ra == rb:
				errors.append("%s closes a loop of voltage sources or windings; one of them must go." % e["id"])
			else:
				uf[ra] = rb
	# DC path to ground: everything except capacitors (and open relays and
	# switches, which still count as a path for this check).
	var dc := {}
	for e in netlist:
		var t := String(e["type"])
		if t == "C":
			continue
		var n: Array = e["n"]
		var groups: Array = []
		match t:
			"T":
				groups = [[n[0], n[1]], [n[2], n[3]]]
			"RLY":
				groups = [[n[0], n[1]], [n[2], n[3]]]
			_:
				groups = [n]
		for g in groups:
			for k in range(1, g.size()):
				var ra := _find(dc, String(g[0]))
				var rb := _find(dc, String(g[k]))
				if ra != rb:
					dc[ra] = rb
	var ground := _find(dc, "0")
	var floating: Array = []
	for nm in pins.keys():
		if nm != "0" and _find(dc, nm) != ground:
			floating.append(nm)
	if not floating.is_empty():
		floating.sort()
		warnings.append("No DC path to ground from %s; the solver will treat it as floating." % ", ".join(floating))
	return {"ok": errors.is_empty(), "errors": errors, "warnings": warnings}

static func _find(uf: Dictionary, x: String) -> String:
	var r := x
	while uf.has(r) and uf[r] != r:
		r = uf[r]
	# Path compression.
	var c := x
	while uf.has(c) and uf[c] != r:
		var nx: String = uf[c]
		uf[c] = r
		c = nx
	return r
