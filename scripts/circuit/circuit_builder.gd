## Pure circuit logic for the assembly bench: netlist evaluation, fault
## diagnosis and multimeter measurements. No UI code lives here so it can be
## unit-tested headlessly.
class_name CircuitBuilder
extends RefCounted

const PIN_LABELS := {"+": "+", "-": "−", "a": "A", "b": "B", "k": "K", "c": "C", "e": "E",
	"in": "IN", "out": "OUT", "core": "core", "shield": "shield"}

## placements: {slot_id: {"item": item_id, "flipped": bool}}
## wires: [["SLOT.pin", "SLOT.pin"], ...]
static func effective_pin(bp: BlueprintData, placements: Dictionary, pin_ref: String) -> String:
	var parts := pin_ref.split(".")
	if parts.size() != 2:
		return pin_ref
	var slot := bp.get_slot(parts[0])
	var p: Dictionary = placements.get(parts[0], {})
	if slot.get("polarized", false) and p.get("flipped", false):
		var names: Array = slot["pins"].keys()
		if names.size() >= 2:
			if parts[1] == names[0]:
				return parts[0] + "." + names[1]
			if parts[1] == names[1]:
				return parts[0] + "." + names[0]
	return pin_ref

static func _find(parent: Dictionary, x: String) -> String:
	if not parent.has(x):
		parent[x] = x
	var root := x
	while parent[root] != root:
		root = parent[root]
	# Path compression
	var cur := x
	while parent[cur] != root:
		var nxt: String = parent[cur]
		parent[cur] = root
		cur = nxt
	return root

static func _union(parent: Dictionary, a: String, b: String) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[ra] = rb

static func pin_label(bp: BlueprintData, pin_ref: String) -> String:
	var parts := pin_ref.split(".")
	if parts.size() != 2:
		return pin_ref
	var slot := bp.get_slot(parts[0])
	return "%s (%s)" % [slot.get("label", parts[0]), PIN_LABELS.get(parts[1], parts[1])]

static func build_groups(bp: BlueprintData, placements: Dictionary, wires: Array) -> Dictionary:
	var parent := {}
	for w in wires:
		if w.size() != 2:
			continue
		var a := effective_pin(bp, placements, w[0])
		var b := effective_pin(bp, placements, w[1])
		_union(parent, a, b)
	return parent

## Returns {ok, faults: [{kind, text, hint, slots: []}], symptoms: [String], completion: 0..1}
static func evaluate(bp: BlueprintData, placements: Dictionary, wires: Array) -> Dictionary:
	var faults: Array = []
	var symptoms: Array = []
	var bad_slots := {}
	var placed_ok := 0
	for slot in bp.slots:
		var sid: String = slot["id"]
		var p: Dictionary = placements.get(sid, {})
		if p.is_empty():
			faults.append({"kind": "missing", "slots": [sid],
				"text": "%s is empty." % slot["label"],
				"hint": "Place a %s in %s." % [Data.item_name(slot["accepts"]), slot["label"]]})
			bad_slots[sid] = true
		elif p.get("item") != slot["accepts"]:
			var wrong := Data.item(p["item"])
			var right := Data.item(slot["accepts"])
			faults.append({"kind": "wrong_part", "slots": [sid],
				"text": "%s holds a %s, but the circuit needs a %s here." % [slot["label"], wrong.display_name if wrong else "?", right.display_name if right else "?"],
				"hint": _wrong_part_hint(right, wrong)})
			bad_slots[sid] = true
		elif slot.get("polarized", false) and p.get("flipped", false):
			faults.append({"kind": "reversed", "slots": [sid],
				"text": "%s is installed backwards." % slot["label"],
				"hint": "Polarized parts only work one way round. Tap it to flip it."})
			placed_ok += 1
		else:
			placed_ok += 1

	var parent := build_groups(bp, placements, wires)
	var nets_ok := 0
	var net_groups: Array = []
	for net in bp.nets:
		var pins: Array = net["pins"]
		var root := _find(parent, pins[0])
		var missing: Array = []
		for i in range(1, pins.size()):
			if _find(parent, pins[i]) != root:
				missing.append(pins[i])
		# Collect the groups this net touches (for short detection).
		var roots := {}
		for pin in pins:
			roots[_find(parent, pin)] = true
		net_groups.append(roots)
		if missing.is_empty():
			nets_ok += 1
		else:
			var txt := "Open connection on the '%s' net: %s is not connected to %s." % [
				net["name"], pin_label(bp, missing[0]), pin_label(bp, pins[0])]
			faults.append({"kind": "open", "slots": [String(missing[0]).split(".")[0]], "text": txt,
				"hint": net.get("explain", "Draw a wire between those pins.")})
			if net.has("symptom"):
				symptoms.append(net["symptom"])

	# Shorts: two different nets sharing an electrical group.
	for i in bp.nets.size():
		for j in range(i + 1, bp.nets.size()):
			var shared := false
			for r in net_groups[i].keys():
				if net_groups[j].has(r):
					shared = true
					break
			if shared:
				var a: String = bp.nets[i]["name"]
				var b: String = bp.nets[j]["name"]
				var is_supply := _net_has(bp.nets[i], bp.supply_pos) and _net_has(bp.nets[j], bp.supply_neg) \
					or _net_has(bp.nets[j], bp.supply_pos) and _net_has(bp.nets[i], bp.supply_neg)
				if is_supply:
					faults.append({"kind": "short", "slots": [], "text": "SHORT CIRCUIT: '%s' is wired straight to '%s'." % [a, b],
						"hint": "The battery is shorted, so the protection fuse opened (no damage). Remove the stray wire."})
					symptoms.append("Battery gets warm and the bench fuse trips.")
				else:
					faults.append({"kind": "short", "slots": [], "text": "Unintended connection between '%s' and '%s'." % [a, b],
						"hint": "Two separate nodes are tied together. Check for an extra wire."})
	var total_steps := bp.slots.size() + bp.nets.size()
	var completion := float(placed_ok + nets_ok) / float(max(total_steps, 1))
	if faults.is_empty():
		completion = 1.0
	return {"ok": faults.is_empty(), "faults": faults, "symptoms": symptoms, "completion": completion}

static func _net_has(net: Dictionary, pin: String) -> bool:
	return pin != "" and (net["pins"] as Array).has(pin)

static func _wrong_part_hint(right: ItemData, wrong: ItemData) -> String:
	if right == null or wrong == null:
		return "Swap it for the part shown on the diagram."
	var r := right.symbol
	var w := wrong.symbol
	if w == "capacitor" and r == "resistor":
		return "A capacitor blocks steady DC current, so nothing downstream gets power."
	if w == "resistor" and r == "capacitor":
		return "A resistor passes DC, so the stage loses its coupling and bias shifts."
	if r == "led" or r == "diode":
		return "This position needs a one-way part (a diode) to work."
	return "%s and %s behave differently. Check the diagram." % [right.display_name, wrong.display_name]

## Multimeter: voltage between two pins. Returns {"text": String, "value": float or null}
## Boards with a battery are solved with DCSolver (real operating point, so
## faulty builds read what a real meter would). Boards without a supply
## (antennas) use the blueprint's nominal net voltages.
static func measure(bp: BlueprintData, placements: Dictionary, wires: Array, pin_a: String, pin_b: String) -> Dictionary:
	var a := effective_pin(bp, placements, pin_a)
	var b := effective_pin(bp, placements, pin_b)
	if bp.supply_neg != "":
		return DCSolver.meter_reading(DCSolver.from_board(bp, placements, wires), a, b)
	return measure_nominal(bp, placements, wires, a, b)

## Ammeter: current through the part in `slot` (into its first terminal).
## Returns {"text", "value": amps or null}.
static func measure_current(bp: BlueprintData, placements: Dictionary, wires: Array, slot: String) -> Dictionary:
	if bp.supply_neg == "":
		return {"text": "no supply on this board", "value": null}
	var c := DCSolver.from_board(bp, placements, wires)
	var i = DCSolver.part_current(DCSolver.solve(c), slot)
	if i == null:
		return {"text": "no part with a DC path here", "value": null}
	return {"text": DeviceModels.si(absf(i), "A"), "value": i}

## Operating point of the whole board (DCSolver result plus the circuit).
static func operating_point(bp: BlueprintData, placements: Dictionary, wires: Array) -> Dictionary:
	var c := DCSolver.from_board(bp, placements, wires)
	var r := DCSolver.solve(c)
	r["circuit"] = c
	return r

## The original rule-based reading (nominal voltage per net).
static func measure_nominal(bp: BlueprintData, placements: Dictionary, wires: Array, a: String, b: String) -> Dictionary:
	var result := evaluate(bp, placements, wires)
	var parent := build_groups(bp, placements, wires)
	var va = _node_voltage(bp, placements, parent, result["ok"], a)
	var vb = _node_voltage(bp, placements, parent, result["ok"], b)
	if va == null or vb == null:
		return {"text": "OL (open: a probe is on a floating node)", "value": null}
	var v: float = va - vb
	return {"text": "%.2f V" % v, "value": v}

static func _node_voltage(bp: BlueprintData, placements: Dictionary, parent: Dictionary, ok: bool, pin: String):
	var root := _find(parent, pin)
	var battery_slot := bp.supply_pos.split(".")[0]
	var bat_ok: bool = placements.get(battery_slot, {}).get("item", "") == bp.get_slot(battery_slot).get("accepts", "")
	var vbat := 9.0
	for net in bp.nets:
		if _net_has(net, bp.supply_pos):
			vbat = float(net.get("volts", 9.0))
	var has_pos := bp.supply_pos != "" and _find(parent, bp.supply_pos) == root
	var has_neg := bp.supply_neg != "" and _find(parent, bp.supply_neg) == root
	if not bat_ok:
		return 0.0 if has_neg or has_pos else null
	if has_pos and has_neg:
		return 0.0
	if has_pos or pin == bp.supply_pos:
		return vbat
	if has_neg or pin == bp.supply_neg:
		return 0.0
	if ok:
		for net in bp.nets:
			if _net_has(net, pin) or _group_touches(parent, root, net):
				return float(net.get("volts", 0.0))
	return null

static func _group_touches(parent: Dictionary, root: String, net: Dictionary) -> bool:
	for p in net["pins"]:
		if _find(parent, p) == root:
			return true
	return false

## Parts needed to build from placements: {item_id: count}
static func parts_used(bp: BlueprintData) -> Dictionary:
	var used := {}
	for slot in bp.slots:
		var id: String = slot["accepts"]
		used[id] = int(used.get(id, 0)) + 1
	return used

## Device test report text when everything is correct. With the board's
## placements and wires the numbers come from the DC solver; without them,
## the nominal design values are shown.
static func test_report(bp: BlueprintData, placements := {}, wires := []) -> Array:
	var op := {}
	if not placements.is_empty() and bp.supply_neg != "":
		op = operating_point(bp, placements, wires)
		if not op["converged"]:
			op = {}
	match bp.test_kind:
		"dc":
			if op.is_empty():
				return ["Supply: 9.00 V", "LED forward voltage: 2.0 V", "Current: (9 − 2) V / 220 Ω ≈ 32 mA", "Result: LED glows. Continuity tester ready."]
			var c: Dictionary = op["circuit"]
			var vs: float = DCSolver.measure_voltage(c, op, "B1.+", "B1.-")["value"]
			var vf: float = DCSolver.measure_voltage(c, op, "D1.a", "D1.k")["value"]
			var i: float = DCSolver.part_current(op, "D1")
			var r_ohm: float = DeviceModels.model("resistor_220")["r"]
			return ["Supply under load: %.2f V" % vs, "LED forward voltage: %.2f V (Shockley model)" % vf,
				"Current: (%.2f − %.2f) V / %d Ω = %s" % [vs, vf, int(r_ohm), DeviceModels.si(i, "A")],
				"Resistor dissipation: %s of 0.25 W" % DeviceModels.si(i * i * r_ohm, "W"),
				"Result: LED glows. Continuity tester ready."]
		"receiver":
			var bias := "Detector output present, Q1 biased at 0.65 V"
			var supply := "Supply: 9.00 V, idle current 4 mA"
			if not op.is_empty():
				var c: Dictionary = op["circuit"]
				var vbe: float = DCSolver.measure_voltage(c, op, "Q1.b", "Q1.e")["value"]
				var vce: float = DCSolver.measure_voltage(c, op, "Q1.c", "Q1.e")["value"]
				bias = "Detector output present, Q1 Vbe %.2f V, Vce %.2f V (%s)" % [vbe, vce, DeviceModels.bjt_region(vbe, vbe - vce)]
				var vs: float = DCSolver.measure_voltage(c, op, "B1.+", "B1.-")["value"]
				supply = "Supply: %.2f V, current %s" % [vs, DeviceModels.si(absf(DCSolver.part_current(op, "B1")), "A")]
			var tau := DeviceModels.rc_tau(DeviceModels.model("resistor_10k")["r"], DeviceModels.model("capacitor_ceramic")["c"])
			return [supply, "Tank circuit resonance sweeps 88–108 MHz", bias,
				"Audio coupling C2·R1: τ = %s (passes speech, blocks DC)" % DeviceModels.si(tau, "s"),
				"Result: audio from the speaker. Receiver works."]
		"antenna":
			return ["Driven element matched through the coax", "SWR 1.4 : 1 at 98.6 MHz", "Forward gain ≈ 9 dBi, beamwidth ≈ 60°", "Result: directional antenna ready to mount."]
	return ["Test passed."]
