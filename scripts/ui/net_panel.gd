## Network operations: the city network map and an inspector for each node
## (status, signal, power, settlements served, condition), with build,
## service, repair, upgrade, transmitter power and channel controls.
extends GamePanel

var map: NetMapView
var inspector: VBoxContainer
var summary: Label
var selected := "hub"
var _refresh_t := 0.0
var _sig := ""

func _ready() -> void:
	panel_margin = 14
	selected = String(args.get("node", _default_node()))
	setup("Network Operations", "Backbone radio on 446 MHz · tap a node to inspect it")
	var h := UITheme.hbox(12)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	var left := UITheme.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	h.add_child(left)
	map = NetMapView.new()
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.selected = selected
	map.node_selected.connect(func(id):
		selected = id
		_refresh())
	left.add_child(map)
	var row := UITheme.hbox(8)
	left.add_child(row)
	var all_btn := CheckButton.new()
	all_btn.text = "All usable hops"
	all_btn.focus_mode = Control.FOCUS_NONE
	all_btn.toggled.connect(func(on): map.show_all_hops = on)
	row.add_child(all_btn)
	summary = UITheme.label("", 14, UITheme.DIM, true)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(summary)
	var right := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	inspector = UITheme.vbox(8)
	right.add_child(UITheme.scroll(inspector))
	NetGrid.changed.connect(_refresh)
	EventBus.inventory_changed.connect(_refresh)
	EventBus.storage_changed.connect(_refresh)
	NetGrid.inspect(selected)
	_refresh()

func _default_node() -> String:
	var here := NetSites.site_in(Travel.area())
	if here != "":
		return here
	return "hub"

func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 1.0
		# Battery and condition move with the clock; rebuild only if they changed.
		var s := _signature()
		if s != _sig:
			_refresh()

func _signature() -> String:
	return "%s|%d|%d|%s|%d" % [selected, int(NetGrid.battery_percent(selected)), int(NetGrid.condition(selected)),
		NetGrid.status(selected)["state"], int(NetGrid.solar_now_w(selected))]

func _refresh() -> void:
	if not is_instance_valid(inspector):
		return
	_sig = _signature()
	map.selected = selected
	_update_summary()
	UITheme.clear(inspector)
	var id := selected
	var s := NetSites.site(id)
	var kd := NetSites.kind_def(id)
	inspector.add_child(UITheme.label(String(s["name"]).to_upper(), 22, UITheme.ORANGE))
	inspector.add_child(UITheme.label("%s · %s" % [kd["name"], NetGrid.place_name(id)], 15, UITheme.DIM))
	var st := NetGrid.status(id)
	inspector.add_child(UITheme.label(String(st["text"]), 17, NetMapView.STATE_COLORS.get(st["state"], UITheme.DIM), true))
	if not NetGrid.is_built(id):
		_build_section(id)
		return
	_signal_section(id)
	_power_section(id)
	_people_section(id)
	_condition_section(id)
	_controls_section(id)

func _update_summary() -> void:
	var built := 0
	var on := 0
	for id in NetSites.ORDER:
		if NetGrid.is_built(id):
			built += 1
			if NetGrid.connected(id):
				on += 1
	var busy: Array = []
	for id in NetSites.ORDER:
		if NetGrid.congested(id):
			busy.append(map._short(id))
	var t := "%d of %d nodes connected · %d of %d settlements" % [on, built, NetGrid.connected_settlements().size(), NetSites.settlements().size()]
	if not busy.is_empty():
		t += " · overloaded: " + ", ".join(busy)
	summary.text = t

func _head(t: String) -> void:
	inspector.add_child(UITheme.label(t, 14, UITheme.DIM))

func _line(t: String, c := UITheme.TEXT) -> Label:
	var l := UITheme.label(t, 16, c, true)
	inspector.add_child(l)
	return l

func _cost_lines(cost: Dictionary) -> void:
	for item in cost.keys():
		var have := InventoryManager.total_count(String(item))
		var need := int(cost[item])
		_line("  %s  %d / %d" % [Data.item_name(String(item)), have, need], UITheme.GOOD if have >= need else UITheme.BAD)

func _action(text: String, cb: Callable, check: Dictionary, accent := true) -> void:
	var b := UITheme.button(text, cb, 0, accent)
	b.custom_minimum_size.y = 52
	b.disabled = not bool(check.get("ok", true))
	inspector.add_child(b)
	if not bool(check.get("ok", true)):
		_line(String(check.get("reason", "")), UITheme.DIM)

func _result(r: Dictionary) -> void:
	if not bool(r.get("ok", false)):
		EventBus.toast.emit(String(r.get("reason", "That didn't work.")), "warning")
	_refresh()

# ------------------------------------------------------------ sections

func _build_section(id: String) -> void:
	if not NetGrid.site_unlocked(id):
		_line("Unlock %s on the city map first." % NetGrid.place_name(id), UITheme.DIM)
		return
	var kind := NetSites.kind_of(id)
	match kind:
		"hub":
			_line("A backbone radio on the tower mast, wired to the workshop's TOWER circuit. Every other node talks back to it.")
		"relay":
			_line("A big solar relay up high. It hears most of the city, so most routes will pass through it.")
		"repeater":
			_line("A small solar repeater that bridges two parts of the network.")
		"settlement":
			_line("Puts %s on the network. They run it from their own power. Wants %d voice channels." % [String(NetSites.site(id)["serves"]), int(NetSites.site(id).get("users", 0))])
	if NetSites.kind_def(id).get("power", "") == "solar":
		_line("Solar %d W, battery %d Wh, draws about %.0f W." % [int(NetSites.kind_def(id)["solar_w"]), int(NetSites.kind_def(id)["battery_wh"]),
			float(NetSites.kind_def(id)["base_w"]) + 0.5 * NetSites.TX_DRAW_PER_W], UITheme.DIM)
	_head("PARTS")
	_cost_lines(NetGrid.build_cost(id))
	_action("Install backbone radio" if id == "hub" else "Build node here", func(): _result(NetGrid.build(id)), NetGrid.can_build(id))

func _signal_section(id: String) -> void:
	_head("SIGNAL")
	var r := NetGrid.route(id)
	if r.size() > 1:
		var names: Array = []
		for x in r:
			names.append(map._short(x))
		_line("Route: " + " → ".join(names))
		var l := NetGrid.link(id, r[1])
		_line("Hop to %s: %.0f dB (%s), %d channels" % [map._short(r[1]), float(l["sinr"]), SignalSimulator.quality_name(float(l["sinr"])), int(l["capacity"])],
			SignalSimulator.quality_color(float(l["sinr"])))
		var load := NetGrid.hop_load(id)
		if load > 0:
			_line("Traffic on that hop: %d of %d channels%s" % [load, int(l["capacity"]), "  (overloaded)" if NetGrid.congested(id) else ""],
				UITheme.BAD if NetGrid.congested(id) else UITheme.TEXT)
	elif id != "hub" and NetGrid.online(id):
		var b := NetGrid.best_link(id)
		if not b.is_empty():
			var other: String = b["b"] if b["a"] == id else b["a"]
			_line("Best hop: %s at %.0f dB. A hop needs %.0f dB." % [map._short(other), float(b["sinr"]), NetSites.LINK_SINR], UITheme.WARN)
	# Every other node this one can hear.
	var rows := 0
	for x in NetSites.ORDER:
		if x == id or not NetGrid.online(x) or not NetGrid.online(id):
			continue
		var l := NetGrid.link(id, x)
		if float(l["snr"]) < 0.0:
			continue
		rows += 1
		var t := "  %s  %.0f dB" % [map._short(x), float(l["sinr"])]
		if bool(l["interference_db"]) and String(l["interferer"]) != "":
			t += "  (%s on channel %d is in the way)" % [map._short(String(l["interferer"])), NetGrid.channel(String(l["interferer"]))]
		_line(t, SignalSimulator.quality_color(float(l["sinr"])))
	if rows == 0 and NetGrid.online(id):
		_line("No other node is in range yet.", UITheme.DIM)
	elif not NetGrid.online(id):
		_line("Off the air until it's working again.", UITheme.DIM)

func _power_section(id: String) -> void:
	_head("POWER")
	match NetGrid.power_source(id):
		"workshop":
			_line("Draws %.0f W from the workshop's TOWER circuit." % NetGrid.draw_w(id))
		"local":
			_line("Runs on %s's own power: %.0f W." % [String(NetSites.site(id)["serves"]), NetGrid.draw_w(id)])
		"solar":
			_line("Draws %.1f W · solar %.0f of %.0f W right now" % [NetGrid.draw_w(id), NetGrid.solar_now_w(id), NetGrid.solar_capacity_w(id)])
			var pct := NetGrid.battery_percent(id)
			inspector.add_child(UITheme.bar(UITheme.GOOD if pct > 40 else (UITheme.WARN if pct > 15 else UITheme.BAD), pct, 12))
			_line("Battery %d%% of %d Wh · about %.0f h without sun" % [int(pct), int(NetGrid.battery_capacity(id)), NetGrid.hours_left(id)],
				UITheme.TEXT if NetGrid.hours_left(id) >= 11.0 else UITheme.WARN)
			if NetGrid.hours_left(id) < 11.0 and NetGrid.battery_percent(id) > 90.0:
				_line("A full battery won't last a night at this draw. Lower the transmitter power or fit more battery.", UITheme.WARN)

func _people_section(id: String) -> void:
	var served := NetGrid.served_by(id)
	if NetSites.is_settlement(id):
		_head("SETTLEMENT")
		var svc := NetGrid.service(id)
		if NetGrid.connected(id):
			_line("%s: %d voice channels, %d%% getting through." % [String(NetSites.site(id)["serves"]).capitalize(), int(NetSites.site(id)["users"]), int(svc * 100)],
				UITheme.GOOD if svc >= 0.99 else UITheme.WARN)
			var sup: Dictionary = NetSites.site(id)["supply"]
			var parts: Array = []
			for k in sup.keys():
				parts.append("%d %s" % [int(sup[k]), Data.item_name(String(k))])
			_line("Sends daily: " + ", ".join(parts) + ("" if svc >= 0.5 else " (not while the link is this busy)"), UITheme.DIM)
		else:
			_line("Not connected. They get nothing through, and send nothing.", UITheme.DIM)
	elif not served.is_empty():
		_head("CARRIES TRAFFIC FOR")
		var names: Array = []
		for sid in served:
			names.append(map._short(sid))
		_line(", ".join(names))

func _condition_section(id: String) -> void:
	if id == "hub":
		return
	_head("CONDITION")
	var c := NetGrid.condition(id)
	inspector.add_child(UITheme.bar(UITheme.GOOD if c > 60 else (UITheme.WARN if c > NetSites.FAULT_BELOW else UITheme.BAD), c, 12))
	_line("%d%%%s" % [int(c), "  · below %d%% it can start to fail" % int(NetSites.FAULT_BELOW) if c >= NetSites.FAULT_BELOW else "  · worn: faults likely"],
		UITheme.TEXT if c >= NetSites.FAULT_BELOW else UITheme.WARN)
	if NetGrid.fault(id) != "":
		if NetGrid.fault_known(id):
			_line("Fault: %s. Needs:" % NetSites.FAULTS[NetGrid.fault(id)]["name"], UITheme.BAD)
			_cost_lines(NetGrid.repair_cost(id))
		else:
			_line("Fault: unknown. It isn't answering; go and look.", UITheme.BAD)

func _controls_section(id: String) -> void:
	var conf := NetGrid.can_configure(id)
	_head("TRANSMITTER POWER")
	var pr := UITheme.hbox(6)
	inspector.add_child(pr)
	for lvl in NetSites.POWER_ORDER:
		var b := UITheme.button("%s %s" % [String(lvl).capitalize(), _watts(float(NetSites.POWER_LEVELS[lvl]))], func(): NetGrid.set_power(id, lvl), 0, NetGrid.power_level(id) == lvl)
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not conf
		pr.add_child(b)
	_head("CHANNEL")
	var cr := UITheme.hbox(6)
	inspector.add_child(cr)
	for ch in NetSites.CHANNELS:
		var b := UITheme.button("%d  (%.1f)" % [ch, float(NetSites.CHANNEL_MHZ[ch])], func(): NetGrid.set_channel(id, ch), 0, NetGrid.channel(id) == ch)
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not conf
		cr.add_child(b)
	if not conf:
		_line("Out of reach: go to %s to change its settings." % NetGrid.place_name(id), UITheme.DIM)
	if id == "hub":
		return
	if NetGrid.fault(id) == "board" and Skills.has("remote_reset"):
		_head("FROM THE WORKSHOP")
		_action("Switch to the spare driver", func(): _result(NetGrid.remote_reset(id)), NetGrid.can_remote_reset(id), false)
	if not NetGrid.is_here(id):
		_line("Go to %s to service, repair or upgrade it." % NetGrid.place_name(id), UITheme.DIM)
		return
	_head("ON SITE")
	if NetGrid.fault(id) != "":
		var fixing := "Repair: field fix with 2 mechanical parts" if NetGrid.repair_cost(id) == NetGrid.FIELD_FIX_COST else "Repair: replace the faulty part"
		_action(fixing, func(): _result(NetGrid.repair(id)),
			{"ok": InventoryManager.has_all(NetGrid.repair_cost(id)), "reason": "Missing parts for the repair."})
	_action("Service (%s)" % _cost_text(NetGrid.service_cost()), func(): _result(NetGrid.service_node(id)),
		{"ok": InventoryManager.has_all(NetGrid.service_cost()) and NetGrid.condition(id) < 99.5, "reason": "Nothing to service yet." if NetGrid.condition(id) >= 99.5 else "Missing parts."}, false)
	if NetGrid.power_source(id) == "solar":
		var st: Dictionary = NetGrid.node_state(id)
		_action("Fit another solar panel (%d/%d)" % [int(st.get("solar_up", 0)), NetSites.MAX_UPGRADES], func(): _result(NetGrid.upgrade(id, "solar")),
			{"ok": int(st.get("solar_up", 0)) < NetSites.MAX_UPGRADES and InventoryManager.has_all(NetSites.UPGRADE_COST["solar"]), "reason": "Needs a solar cell." if int(st.get("solar_up", 0)) < NetSites.MAX_UPGRADES else "No room for more."}, false)
		_action("Add a battery pack (%d/%d)" % [int(st.get("batt_up", 0)), NetSites.MAX_UPGRADES], func(): _result(NetGrid.upgrade(id, "battery")),
			{"ok": int(st.get("batt_up", 0)) < NetSites.MAX_UPGRADES and InventoryManager.has_all(NetSites.UPGRADE_COST["battery"]), "reason": "Needs a lithium battery pack." if int(st.get("batt_up", 0)) < NetSites.MAX_UPGRADES else "No room for more."}, false)

static func _watts(w: float) -> String:
	return "%d mW" % int(round(w * 1000.0)) if w < 1.0 else "%d W" % int(w)

func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost.keys():
		parts.append("%d %s" % [int(cost[k]), Data.item_name(String(k))])
	return ", ".join(parts)
