## The lab annex: build rooms and install instruments, work through circuit
## projects on a live schematic, and use the bench machines.
extends GamePanel

var tab := "projects"
var tab_row: HBoxContainer
var body: Control
var project_id := ""
var picks: Dictionary = {}
var view: SchematicView
var scope: ScopeTrace
var results_box: VBoxContainer
var status_label: Label
var _measure_cache: Dictionary = {}
var _healthy_cache: Dictionary = {}
var _probed := ""

func _ready() -> void:
	panel_margin = 16
	setup("Lab Annex", "Rooms and instruments · circuit projects · bench machines")
	tab_row = UITheme.hbox(8)
	content.add_child(tab_row)
	body = UITheme.vbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	tab = String(args.get("tab", "projects" if not WorkshopManager.labs.is_empty() else "rooms"))
	project_id = String(args.get("project", ""))
	EventBus.labs_changed.connect(_rebuild)
	_rebuild()

func _rebuild() -> void:
	if not is_instance_valid(body):
		return
	UITheme.clear(tab_row)
	for t in [["rooms", "Rooms & instruments"], ["projects", "Circuit projects"], ["bench", "Bench machines"]]:
		var b := UITheme.button(t[1], func():
			tab = t[0]
			_rebuild(), 0, tab == t[0])
		tab_row.add_child(b)
	tab_row.add_child(UITheme.spacer())
	var pw := UITheme.label(_power_line(), 16, UITheme.GOOD if WorkshopManager.labs_powered() else UITheme.WARN)
	tab_row.add_child(pw)
	UITheme.clear(body)
	_actions = null
	_choice_upd = []
	view = null
	scope = null
	match tab:
		"rooms":
			_build_rooms()
		"projects":
			_build_projects()
		"bench":
			_build_bench()

func _power_line() -> String:
	if WorkshopManager.labs.is_empty():
		return "No labs built yet"
	if WorkshopManager.labs_powered():
		return "Labs powered · %d W" % int(WorkshopManager.lab_load_watts())
	return "Labs unpowered: switch on LABS in the power station"

# ------------------------------------------------------------ rooms

func _build_rooms() -> void:
	var list := UITheme.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := UITheme.scroll(list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	for rid in Labs.ORDER:
		var r := Labs.room(rid)
		var built := WorkshopManager.has_lab(rid)
		var card := UITheme.card(UITheme.PANEL_LIGHT, r["color"] if built else UITheme.BORDER, 12)
		list.add_child(card)
		var v := UITheme.vbox(6)
		card.add_child(v)
		var head := UITheme.hbox(10)
		v.add_child(head)
		head.add_child(UITheme.label(String(r["name"]).to_upper(), 20, r["color"]))
		head.add_child(UITheme.spacer())
		head.add_child(UITheme.label("BUILT · %d W" % int(r["load"]) if built else "NOT BUILT", 15, UITheme.GOOD if built else UITheme.DIM))
		v.add_child(UITheme.label(String(r["desc"]), 16, UITheme.DIM, true))
		if not built:
			var row := UITheme.hbox(10)
			v.add_child(row)
			var why := WorkshopManager.lab_blocker(rid)
			row.add_child(UITheme.label("Cost: " + Labs.cost_text(r["cost"]), 16, UITheme.TEXT, true))
			row.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var b := UITheme.button("Build", func():
				if WorkshopManager.build_lab(rid):
					_rebuild(), 160, true)
			b.disabled = why != ""
			row.add_child(b)
			if why != "":
				v.add_child(UITheme.label(why, 15, UITheme.WARN, true))
			continue
		for eid in Labs.equipment_in(rid):
			var e := Labs.equipment(eid)
			var has := WorkshopManager.has_equipment(eid)
			var row2 := UITheme.hbox(10)
			v.add_child(row2)
			var info := UITheme.vbox(2)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row2.add_child(info)
			info.add_child(UITheme.label(("✓ " if has else "") + String(e["name"]), 18, UITheme.GOOD if has else UITheme.TEXT))
			info.add_child(UITheme.label(String(e["effect"]), 15, UITheme.DIM, true))
			if not has:
				var why2 := WorkshopManager.equipment_blocker(eid)
				info.add_child(UITheme.label("Cost: " + Labs.cost_text(e["cost"]), 14, UITheme.WARN if why2 != "" else UITheme.CYAN, true))
				var b2 := UITheme.button("Install", func():
					if WorkshopManager.install_equipment(eid):
						_rebuild(), 140)
				b2.disabled = why2 != ""
				row2.add_child(b2)

# ------------------------------------------------------------ projects

func _build_projects() -> void:
	var all := WorkshopManager.available_projects()
	if all.is_empty():
		body.add_child(UITheme.label("Build a lab first. The advanced electronics lab opens the first projects.", 19, UITheme.DIM, true))
		body.add_child(UITheme.button("Go to rooms", func():
			tab = "rooms"
			_rebuild(), 0, true))
		return
	if project_id == "" or WorkshopManager.project(project_id) == null or not all.has(WorkshopManager.project(project_id)):
		project_id = all[0].id
		for p in all:
			if WorkshopManager.project_done(p.id) == 0 and WorkshopManager.project_blocker(p) == "":
				project_id = p.id
				break
	var split := UITheme.hbox(10)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	var list := UITheme.vbox(6)
	var lsc := UITheme.scroll(list)
	lsc.custom_minimum_size = Vector2(270, 0)
	lsc.size_flags_horizontal = Control.SIZE_FILL
	lsc.size_flags_stretch_ratio = 0.0
	split.add_child(lsc)
	for p in all:
		var done := WorkshopManager.project_done(p.id)
		var blocked := WorkshopManager.project_blocker(p) != ""
		var tag := "✓ " if done > 0 else ("· " if blocked else "")
		var b := UITheme.button("%s%s\n%s · level %d" % [tag, p.title, Labs.room(p.lab)["short"], p.level], func():
			project_id = p.id
			picks = {}
			_measure_cache = {}
			_healthy_cache = {}
			_probed = ""
			_rebuild(), 0, p.id == project_id)
		b.custom_minimum_size.y = 70
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)
	var right := UITheme.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_build_project_detail(right, WorkshopManager.project(project_id))

func _build_project_detail(root: VBoxContainer, p: LabProjectData) -> void:
	var st := WorkshopManager.project_state(p.id)
	if picks.is_empty():
		picks = (st.get("picks", {}) as Dictionary).duplicate()
	var top := UITheme.hbox(10)
	root.add_child(top)
	top.add_child(UITheme.label(p.title.to_upper(), 22, Labs.room(p.lab)["color"]))
	top.add_child(UITheme.spacer())
	var done := WorkshopManager.project_done(p.id)
	if done > 0:
		top.add_child(UITheme.label("Completed %d×" % done, 15, UITheme.GOOD))
	var cols := UITheme.hbox(10)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	var left := UITheme.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	cols.add_child(left)
	view = SchematicView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.set_project(p)
	view.picks = picks
	view.selectable_parts = p.kind == "repair"
	view.node_clicked.connect(_on_probe)
	view.part_clicked.connect(func(_id): _refresh_actions())
	left.add_child(view)
	if WorkshopManager.has_equipment("oscilloscope"):
		scope = ScopeTrace.new()
		scope.custom_minimum_size = Vector2(0, 90)
		left.add_child(scope)
	left.add_child(UITheme.label("Tap a dot to measure the voltage there." + (" Tap a part to select it." if p.kind == "repair" else ""), 14, UITheme.DIM, true))
	var rv := UITheme.vbox(8)
	var rsc := UITheme.scroll(rv)
	rsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(rsc)
	rv.add_child(UITheme.label(p.brief, 16, UITheme.TEXT, true))
	var blocker := WorkshopManager.project_blocker(p)
	if blocker != "":
		rv.add_child(UITheme.label(blocker, 16, UITheme.WARN, true))
	for c in p.choices:
		rv.add_child(_choice_row(c))
	results_box = UITheme.vbox(4)
	rv.add_child(results_box)
	status_label = UITheme.label("", 15, UITheme.DIM, true)
	rv.add_child(status_label)
	_refresh_actions()
	if done > 0:
		var lc := UITheme.card(Color(0.06, 0.12, 0.1), UITheme.GOOD, 10)
		lc.add_child(UITheme.label("What you learned: " + p.lesson, 15, UITheme.TEXT, true))
		rv.add_child(lc)

var _actions: HBoxContainer
func _refresh_actions() -> void:
	if not is_instance_valid(results_box):
		return
	var p := WorkshopManager.project(project_id)
	if _actions == null or not is_instance_valid(_actions):
		_actions = UITheme.hbox(8)
		results_box.get_parent().add_child(_actions)
		results_box.get_parent().move_child(_actions, results_box.get_index())
	UITheme.clear(_actions)
	var blocked := WorkshopManager.project_blocker(p) != ""
	if p.kind == "design":
		var b := UITheme.button("Power up and test", func(): _run_test(p), 0, true)
		b.disabled = blocked
		_actions.add_child(b)
		if WorkshopManager.has_equipment("assembly_line") and WorkshopManager.project_done(p.id) > 0 and p.reward_item != "":
			_actions.add_child(UITheme.button("Make another", func():
				var err := WorkshopManager.make_another(p)
				_status(err if err != "" else "Built another %s." % Data.item_name(p.reward_item), err == ""), 0))
	else:
		var sel := view.selected_part if view else ""
		var lbl := "Replace part" if sel == "" else "Replace " + _label_of(p, sel)
		var b2 := UITheme.button(lbl, func(): _replace(p), 0, true)
		b2.disabled = blocked or sel == ""
		_actions.add_child(b2)

func _choice_row(c: Dictionary) -> Control:
	var row := UITheme.hbox(8)
	var cid := String(c["id"])
	var opts: Array = c["options"]
	var lab := UITheme.label(String(c.get("label", cid)), 16, UITheme.DIM)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lab)
	var val := UITheme.label("", 18, UITheme.CYAN)
	val.custom_minimum_size = Vector2(110, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var upd := func():
		val.text = LabRunner.option_label(c, clampi(int(picks.get(cid, c.get("start", 0))), 0, opts.size() - 1))
	var step := func(d: int):
		var i := clampi(int(picks.get(cid, c.get("start", 0))) + d, 0, opts.size() - 1)
		picks[cid] = i
		upd.call()
		_measure_cache = {}
		_on_picks_changed()
	row.add_child(UITheme.button("<", func(): step.call(-1), 56))
	row.add_child(val)
	row.add_child(UITheme.button(">", func(): step.call(1), 56))
	_choice_upd.append(upd)
	upd.call()
	return row

var _choice_upd: Array = []
func _on_picks_changed() -> void:
	for u in _choice_upd:
		if u.is_valid():
			u.call()
	if view:
		view.picks = picks
		view.burnt = []
		view.readings = {}
		view.queue_redraw()
	UITheme.clear(results_box)
	if _probed != "":
		_on_probe(_probed)

func _faults(p: LabProjectData) -> Array:
	return WorkshopManager.current_faults(p)

func _measure(p: LabProjectData) -> Dictionary:
	var key := str(picks) + ":" + str(_faults(p))
	if not _measure_cache.has(key):
		_measure_cache[key] = LabRunner.measure(p, picks, _faults(p))
	return _measure_cache[key]

func _healthy(p: LabProjectData) -> Dictionary:
	var key := str(picks)
	if not _healthy_cache.has(key):
		_healthy_cache[key] = LabRunner.measure(p, picks, [])
	return _healthy_cache[key]

static func _node_value(r: Dictionary, node: String) -> float:
	var v = r.get("v", {}).get(node, null)
	if v == null:
		return NAN
	if typeof(v) == TYPE_PACKED_FLOAT64_ARRAY:
		return float(v[v.size() - 1]) if v.size() > 0 else NAN
	return float(v)

func _on_probe(node: String) -> void:
	var p := WorkshopManager.project(project_id)
	if WorkshopManager.project_blocker(p) != "":
		_status(WorkshopManager.project_blocker(p), false)
		return
	_probed = node
	WorkshopManager.record_probe(p.id)
	AudioManager.play_sfx("scan_tick", -8.0)
	var r := _measure(p)
	if not r.get("ok", false):
		_status("The meter reads nothing useful: " + String(r.get("error", "")), false)
		return
	var val := _node_value(r, node)
	var col := UITheme.CYAN
	var note := ""
	if p.kind == "repair" and WorkshopManager.has_equipment("function_generator"):
		var h := _node_value(_healthy(p), node)
		var ok := absf(val - h) <= maxf(0.15, absf(h) * 0.1)
		col = UITheme.GOOD if ok else UITheme.BAD
		note = " normal" if ok else " (should be %s)" % LabRunner.fmt(h, "V")
	view.readings[node] = {"text": LabRunner.fmt(val, "V") + note, "color": col}
	view.queue_redraw()
	if scope and r.has("tran"):
		scope.set_trace(r["t"], r["v"].get(node, PackedFloat64Array()), node)

func _run_test(p: LabProjectData) -> void:
	AudioManager.play_sfx("power_on", -6.0)
	var res := WorkshopManager.test_design(p, picks)
	UITheme.clear(results_box)
	view.burnt = res.get("burnt", [])
	view.queue_redraw()
	if res.get("error", "") != "":
		results_box.add_child(UITheme.label(String(res["error"]), 15, UITheme.BAD, true))
	for t in res.get("tests", []):
		results_box.add_child(UITheme.label(("PASS  " if t["pass"] else "FAIL  ") + String(t["label"]), 17, UITheme.GOOD if t["pass"] else UITheme.BAD))
		if t.get("error", "") != "":
			results_box.add_child(UITheme.label("   " + String(t["error"]), 14, UITheme.WARN, true))
		for c in t.get("checks", []):
			results_box.add_child(UITheme.label("   " + String(c["text"]), 14, UITheme.TEXT if c["pass"] else UITheme.WARN, true))
	var lost: Array = res.get("lost", [])
	if not lost.is_empty():
		var names: Array = []
		for it in lost:
			names.append(Data.item_name(String(it)))
		results_box.add_child(UITheme.label("Burnt out and lost: " + ", ".join(names) + ". A programmable supply would have limited the current.", 14, UITheme.BAD, true))
	if res.get("pass", false):
		_success(p, res.get("reward", {}))
	else:
		AudioManager.play_sfx("beep_err", -6.0)

func _replace(p: LabProjectData) -> void:
	var sel := view.selected_part
	var res := WorkshopManager.replace_part(p, sel)
	if not res.get("ok", false):
		_status(String(res.get("error", "")), false)
		return
	AudioManager.play_sfx("solder", -4.0)
	_measure_cache = {}
	view.readings = {}
	view.selected_part = ""
	if res.get("fixed", false):
		_success(p, res.get("reward", {}))
	else:
		_status("You replaced %s, but the readings haven't changed. The fault is somewhere else." % _label_of(p, sel), false)
		view.queue_redraw()
		_refresh_actions()

func _success(p: LabProjectData, reward: Dictionary) -> void:
	var msg := "It works! +%d %s XP." % [int(reward.get("xp", 0)), String(reward.get("skill", ""))]
	if String(reward.get("item", "")) != "":
		msg += " You keep the %s." % Data.item_name(String(reward["item"]))
	elif reward.get("need_parts", false):
		msg += " You lacked the parts (%s) to build it onto a board." % Labs.cost_text(p.parts)
	elif p.kind == "design" and not WorkshopManager.has_equipment("pcb_assembly") and p.reward_item != "":
		msg += " With a PCB assembly station you could keep the finished module."
	EventBus.toast.emit("%s complete." % p.title, "mission")
	picks = {}
	_measure_cache = {}
	_healthy_cache = {}
	_probed = ""
	_rebuild()
	_status(msg, true)

func _status(msg: String, good: bool) -> void:
	if is_instance_valid(status_label):
		status_label.text = msg
		status_label.add_theme_color_override("font_color", UITheme.GOOD if good else UITheme.WARN)

static func _label_of(p: LabProjectData, id: String) -> String:
	for e in p.netlist:
		if String(e["id"]) == id:
			return String(e.get("label", id))
	return id

# ------------------------------------------------------------ bench

func _build_bench() -> void:
	var v := UITheme.vbox(10)
	var sc := UITheme.scroll(v)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	status_label = UITheme.label("", 16, UITheme.DIM, true)
	var rows := [
		["Charge a flat 9 V battery", "charging_station", "Uses 20 Wh from the battery bank. Have %d flat." % InventoryManager.total_count("battery_9v_flat"),
			func(): return WorkshopManager.charge_flat_battery()],
		["Assemble a Li-ion pack", "pack_assembly", "4 Li-ion cells + 1 copper wire. Have %d cells." % InventoryManager.total_count("li_ion_cell"),
			func(): return WorkshopManager.assemble_pack()],
		["Add a pack to the battery bank", "pack_assembly", "Each pack adds 25%% capacity. Installed %d of %d." % [WorkshopManager.packs, Labs.MAX_PACKS],
			func(): return WorkshopManager.install_pack()],
		["Sort circuit board scrap", "sorting_bins", "2 scrap boards → 3 useful parts. Have %d scrap." % InventoryManager.total_count("circuit_board_scrap"),
			func():
				var got := WorkshopManager.sort_scrap()
				if got.is_empty():
					return "You need 2 circuit board scraps."
				var names: Array = []
				for g in got:
					names.append(Data.item_name(String(g)))
				_status("Sorted out: " + ", ".join(names) + ".", true)
				return ""],
		["Etch a blank PCB", "pcb_production", "2 copper wire + 1 scrap board → 1 blank PCB.",
			func(): return WorkshopManager.etch_pcb()],
	]
	for r in rows:
		var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.BORDER, 10)
		v.add_child(card)
		var row := UITheme.hbox(10)
		card.add_child(row)
		var info := UITheme.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var has: bool = WorkshopManager.has_equipment(r[1]) or (r[1] == "sorting_bins" and WorkshopManager.can_sort())
		info.add_child(UITheme.label(r[0], 18, UITheme.TEXT if has else UITheme.DIM))
		info.add_child(UITheme.label(r[2] if has else "Needs the %s." % String(Labs.equipment(r[1])["name"]).to_lower(), 15, UITheme.DIM, true))
		var cb: Callable = r[3]
		var b := UITheme.button("Do it", func():
			var err: String = cb.call()
			if err != "":
				_status(err, false)
				AudioManager.play_sfx("beep_err", -6.0)
			else:
				AudioManager.play_sfx("beep_ok", -6.0)
				var keep := status_label.text if status_label.text.begins_with("Sorted") else "Done."
				_rebuild()
				_status(keep, true), 140)
		b.disabled = not has
		row.add_child(b)
	if WorkshopManager.has_equipment("energy_monitor"):
		v.add_child(UITheme.label("Energy monitor: watching the battery. It switches off lights and labs below 12% and turns them back on above 25%.", 15, UITheme.CYAN, true))
	v.add_child(status_label)
