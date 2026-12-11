## Electronics bench: pick a blueprint, assemble on the board, test it.
extends GamePanel

var board: BoardView
var bp_list: VBoxContainer
var parts_box: VBoxContainer
var tray: VBoxContainer
var step_label: Label
var reading_label: Label
var actions: HFlowContainer
var info_scroll: ScrollContainer
var left_col: Control
var right_col: Control
var mode_btn: Button
var meter_btn: Button
var diagram_btn: Button
var test_btn: Button
var result_layer: Control
var current_bp: BlueprintData

class TrayItem extends Button:
	var item_id := ""
	var bench
	func _get_drag_data(_at: Vector2) -> Variant:
		if bench.board.available(item_id) <= 0:
			return null
		var prev := SchematicDraw.ItemIcon.new(Data.item(item_id), 64)
		set_drag_preview(prev)
		return {"item": item_id}

func _ready() -> void:
	panel_margin = 14
	setup("Electronics Bench", "Soldering station · oscilloscope · multimeter · bench supply")
	var h := UITheme.hbox(10)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	# Left: blueprints + parts checklist
	var left := UITheme.vbox(6)
	left.custom_minimum_size = Vector2(250, 0)
	h.add_child(left)
	left_col = left
	left.add_child(UITheme.label("BLUEPRINTS", 14, UITheme.DIM))
	bp_list = UITheme.vbox(6)
	left.add_child(bp_list)
	left.add_child(UITheme.label("PARTS NEEDED", 14, UITheme.DIM))
	parts_box = UITheme.vbox(2)
	left.add_child(UITheme.scroll(parts_box))
	# Centre: board + step bar
	var mid := UITheme.vbox(6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var board_holder := Control.new()
	board_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The board draws itself into this holder; never let it collapse.
	board_holder.custom_minimum_size = Vector2(300, 170)
	mid.add_child(board_holder)
	board = BoardView.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_holder.add_child(board)
	result_layer = Control.new()
	result_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.add_child(result_layer)
	var info := UITheme.card(Color(0.07, 0.1, 0.16), Color(0, 0, 0, 0), 10)
	var iv := UITheme.vbox(2)
	info.add_child(iv)
	step_label = UITheme.label("", 18, UITheme.ORANGE, true)
	iv.add_child(step_label)
	reading_label = UITheme.label("", 16, UITheme.CYAN, true)
	reading_label.visible = false
	iv.add_child(reading_label)
	iv.add_child(UITheme.label("Tap a placed part to flip/remove it, a wire to delete it.", 14, UITheme.DIM, true))
	# Long advanced-mode texts scroll inside a capped box instead of
	# squeezing the board on short screens.
	info_scroll = ScrollContainer.new()
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.add_child(info)
	mid.add_child(info_scroll)
	iv.resized.connect(_fit_info)
	SafeArea.track(self, func(): _fit_info.call_deferred())
	# Flow container: action buttons wrap instead of running off screen.
	actions = HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	mid.add_child(actions)
	# Right: parts tray
	var right := UITheme.vbox(6)
	right.custom_minimum_size = Vector2(230, 0)
	h.add_child(right)
	right_col = right
	right.add_child(UITheme.label("PARTS TRAY  (tap or drag)", 14, UITheme.DIM))
	tray = UITheme.vbox(6)
	right.add_child(UITheme.scroll(tray))
	test_btn = UITheme.button("POWER ON & TEST", _run_test, 0, true)
	test_btn.custom_minimum_size.y = 70
	right.add_child(test_btn)

	board.guided = not Settings.assembly_mode_advanced
	board.changed.connect(_on_board_changed)
	board.message.connect(func(t, k): EventBus.toast.emit(t, k))
	board.slot_selected.connect(func(_s): _refresh_actions())
	board.probe_reading.connect(func(t):
		reading_label.visible = true
		reading_label.text = "MULTIMETER  " + t)
	_refresh_blueprints()
	var first := ""
	for id in _blueprint_order():
		if ResearchManager.is_blueprint_unlocked(id):
			first = id
			if WorkshopManager.built_count(id) == 0:
				break
	if first != "":
		_select(first)
	else:
		step_label.text = "No blueprints yet. Research Basic Circuits at the research station to unlock your first build."
		test_btn.disabled = true
	_refresh_actions()

func _add_header_extras(header: HBoxContainer) -> void:
	mode_btn = UITheme.button("", _toggle_mode, 200)
	header.add_child(mode_btn)
	_update_mode_btn()

func _update_mode_btn() -> void:
	if mode_btn:
		mode_btn.text = "Mode: ADVANCED" if Settings.assembly_mode_advanced else "Mode: GUIDED"

func _toggle_mode() -> void:
	Settings.assembly_mode_advanced = not Settings.assembly_mode_advanced
	Settings.save_settings()
	board.guided = not Settings.assembly_mode_advanced
	board.meter_mode = false
	board.meter_amps = false
	_update_mode_btn()
	_refresh_tray()
	_refresh_step()
	_refresh_actions()

func _blueprint_order() -> Array:
	var ids := Data.blueprints.keys()
	ids.sort_custom(func(a, b): return Data.blueprint(a).level < Data.blueprint(b).level)
	return ids

func _refresh_blueprints() -> void:
	UITheme.clear(bp_list)
	for id in _blueprint_order():
		var b := Data.blueprint(id)
		var unlocked := ResearchManager.is_blueprint_unlocked(id)
		var built := WorkshopManager.built_count(id)
		var txt := "L%d  %s" % [b.level, b.display_name]
		if not unlocked:
			txt += "\n(locked: research)"
		elif built > 0:
			txt += "\nBuilt x%d" % built
		var btn := UITheme.button(txt, func(): _select(id), 0)
		btn.custom_minimum_size.y = 64
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 15)
		btn.disabled = not unlocked
		if current_bp and current_bp.id == id:
			btn.add_theme_stylebox_override("normal", UITheme.sb(Color(0.2, 0.3, 0.45), UITheme.CYAN, 10, 2, 12))
		bp_list.add_child(btn)

func _select(id: String) -> void:
	_save_assembly()
	current_bp = Data.blueprint(id)
	board.load_blueprint(current_bp, WorkshopManager.assemblies.get(id, {}))
	board.armed_item = ""
	test_btn.disabled = false
	_clear_result()
	_refresh_blueprints()
	_refresh_parts()
	_refresh_tray()
	_refresh_step()
	_refresh_actions()

func _save_assembly() -> void:
	if current_bp:
		WorkshopManager.assemblies[current_bp.id] = board.state().duplicate(true)

func _on_board_changed() -> void:
	_save_assembly()
	_clear_result()
	_refresh_parts()
	_refresh_tray()
	_refresh_step()

func _refresh_parts() -> void:
	UITheme.clear(parts_box)
	if current_bp == null:
		return
	var need := CircuitBuilder.parts_used(current_bp)
	for k in current_bp.extra_cost.keys():
		need[k] = int(need.get(k, 0)) + int(current_bp.extra_cost[k])
	for id in need.keys():
		var have := InventoryManager.total_count(id)
		var ok := have >= int(need[id])
		parts_box.add_child(UITheme.label("%s %s  %d/%d" % ["+" if ok else "-", Data.item_name(id), min(have, need[id]), need[id]], 15, UITheme.GOOD if ok else UITheme.BAD, true))

func _refresh_tray() -> void:
	UITheme.clear(tray)
	if current_bp == null:
		return
	var ids: Array = []
	if board.guided:
		for s in current_bp.slots:
			if not ids.has(s["accepts"]):
				ids.append(s["accepts"])
	else:
		for id in Data.items.keys():
			var it := Data.item(id)
			if it.is_component() and InventoryManager.total_count(id) > 0:
				ids.append(id)
		ids.sort()
	for id in ids:
		var it := Data.item(id)
		var t := TrayItem.new()
		t.item_id = id
		t.bench = self
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(0, 60)
		t.toggle_mode = true
		t.button_pressed = board.armed_item == id
		var avail := board.available(id)
		var row := UITheme.hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 6
		t.add_child(row)
		row.add_child(SchematicDraw.ItemIcon.new(it, 46))
		var l := UITheme.label("%s\nx%d available" % [it.display_name, max(avail, 0)], 14, UITheme.TEXT if avail > 0 else UITheme.DIM, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		t.disabled = avail <= 0
		t.pressed.connect(func():
			board.armed_item = "" if board.armed_item == id else id
			AudioManager.play_sfx("ui_click", -8.0)
			_refresh_tray())
		tray.add_child(t)

func _refresh_step() -> void:
	if current_bp == null:
		return
	if board.guided:
		var st := board.current_step()
		if st.is_empty():
			step_label.text = "All parts placed and wired. Press POWER ON & TEST."
		elif st["type"] == "place":
			var slot := current_bp.get_slot(st["slot"])
			step_label.text = "Step %d/%d: Place the %s in %s. %s" % [st["index"] + 1, st["total"], Data.item_name(slot["accepts"]), slot["label"], current_bp.slot_hints.get(st["slot"], "")]
		else:
			step_label.text = "Step %d/%d: Wire %s to %s ('%s' net). Tap one pin, then the other." % [st["index"] + 1, st["total"], CircuitBuilder.pin_label(current_bp, st["a"]), CircuitBuilder.pin_label(current_bp, st["b"]), st["net"]]
	else:
		var res := CircuitBuilder.evaluate(current_bp, board.placements, board.wires)
		step_label.text = "ADVANCED: follow the diagram, choose parts yourself, then test. Progress %d%%. %s" % [int(res["completion"] * 100), current_bp.learning_notes[0] if not current_bp.learning_notes.is_empty() else ""]

func _refresh_actions() -> void:
	UITheme.clear(actions)
	if current_bp == null:
		return
	if board.selected_slot != "":
		var sid := board.selected_slot
		var slot := current_bp.get_slot(sid)
		actions.add_child(UITheme.label(slot["label"], 16, UITheme.CYAN))
		if slot.get("polarized", false):
			actions.add_child(UITheme.button("Flip", func(): board.flip_slot(sid); _refresh_actions(), 100))
		actions.add_child(UITheme.button("Remove", func(): board.remove_slot(sid); _refresh_actions(), 120))
		actions.add_child(UITheme.button("Done", func(): board.selected_slot = ""; _refresh_actions(), 100))
		return
	if board.selected_wire >= 0:
		actions.add_child(UITheme.button("Delete wire", func(): board.delete_wire(board.selected_wire); _refresh_actions(), 160))
		actions.add_child(UITheme.button("Keep", func(): board.selected_wire = -1; _refresh_actions(), 100))
		return
	actions.add_child(UITheme.button("Undo", func(): board.undo(), 100))
	actions.add_child(UITheme.button("Clear", func(): board.clear_all(), 100))
	diagram_btn = UITheme.button("Diagram: %s" % ("ON" if board.show_diagram else "OFF"), func():
		board.show_diagram = not board.show_diagram
		_refresh_actions(), 160)
	actions.add_child(diagram_btn)
	if not board.guided:
		var mode := "OFF" if not board.meter_mode else ("AMPS" if board.meter_amps else "VOLTS")
		meter_btn = UITheme.button("Multimeter: %s" % mode, func():
			# Cycle OFF -> VOLTS -> AMPS -> OFF.
			if not board.meter_mode:
				board.meter_mode = true
				board.meter_amps = false
			elif not board.meter_amps:
				board.meter_amps = true
			else:
				board.meter_mode = false
				board.meter_amps = false
			board.probes = []
			reading_label.visible = board.meter_mode
			reading_label.text = "" if not board.meter_mode else ("AMMETER  Tap a part to read the current through it." if board.meter_amps else "MULTIMETER  Tap two pins to measure voltage.")
			_refresh_actions(), 210)
		meter_btn.disabled = current_bp.supply_pos == ""
		actions.add_child(meter_btn)

## Info box height: its text, capped to a share of the screen height. Side
## columns narrow a little on small screens to leave the board room.
func _fit_info() -> void:
	if not is_instance_valid(info_scroll) or not is_inside_tree():
		return
	var vh := get_viewport_rect().size.y
	var need := (info_scroll.get_child(0) as Control).get_combined_minimum_size().y
	info_scroll.custom_minimum_size.y = minf(need, vh * (0.12 if vh < 640.0 else 0.26))
	var narrow := get_viewport_rect().size.x < 1150.0
	left_col.custom_minimum_size.x = 210.0 if narrow else 250.0
	right_col.custom_minimum_size.x = 200.0 if narrow else 230.0

func _run_test() -> void:
	if current_bp == null:
		return
	if not ResourceManager.circuit_on("bench"):
		_show_result(false, ["The bench has no power."], ["Restore power and enable the BENCH circuit at the power station."])
		AudioManager.play_sfx("beep_err")
		return
	test_btn.disabled = true
	step_label.text = "Testing... bench supply ramping up."
	AudioManager.play_sfx("power_on", -6.0)
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree():
		return
	test_btn.disabled = false
	var res := CircuitBuilder.evaluate(current_bp, board.placements, board.wires)
	if res["ok"]:
		var built_name := current_bp.display_name
		board.powered = true
		if WorkshopManager.complete_build(current_bp, _parts_needed()):
			AudioManager.play_sfx("beep_ok")
			AudioManager.play_sfx("quest_complete", -6.0)
			var lines := CircuitBuilder.test_report(current_bp, board.placements, board.wires)
			lines.append("Added to inventory: %s" % Data.item_name(current_bp.output_item))
			_show_result(true, lines, current_bp.learning_notes)
			_refresh_blueprints()
			_refresh_parts()
			step_label.text = "%s built. The board is cleared for the next build." % built_name
			board.placements.clear()
			board.wires.clear()
			_refresh_tray()
		else:
			board.powered = false
	else:
		var shorted := false
		var lines: Array = []
		var hints: Array = []
		for f in res["faults"].slice(0, 4):
			lines.append(f["text"])
			hints.append(f["hint"])
			if f["kind"] == "short":
				shorted = true
		if res["faults"].size() > 4:
			lines.append("...and %d more issues." % (res["faults"].size() - 4))
		for s in res["symptoms"].slice(0, 2):
			hints.push_front("Symptom: " + s)
		AudioManager.play_sfx("spark" if shorted else "beep_err")
		if shorted:
			EventBus.toast.emit("Bench fuse tripped. No damage done.", "warning")
		_show_result(false, lines, hints)
		_refresh_step()

func _parts_needed() -> Dictionary:
	return CircuitBuilder.parts_used(current_bp)

func _clear_result() -> void:
	UITheme.clear(result_layer)
	result_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _show_result(ok: bool, lines: Array, hints: Array) -> void:
	_clear_result()
	result_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(center)
	var card := UITheme.card(Color(0.03, 0.06, 0.1, 0.97), UITheme.GOOD if ok else UITheme.BAD, 18)
	card.custom_minimum_size = Vector2(minf(640.0, result_layer.size.x - 20.0), 0)
	center.add_child(card)
	var outer := UITheme.vbox(8)
	card.add_child(outer)
	outer.add_child(UITheme.label("TEST PASSED" if ok else "TEST FAILED: DIAGNOSIS", 26, UITheme.GOOD if ok else UITheme.BAD))
	var v := UITheme.vbox(6)
	var sc := UITheme.scroll(v)
	sc.custom_minimum_size = Vector2(0, maxf(result_layer.size.y - 150.0, 120.0))
	outer.add_child(sc)
	for l in lines:
		v.add_child(UITheme.label("· " + l, 17, UITheme.TEXT, true))
	if not hints.is_empty():
		v.add_child(UITheme.label("WHAT IT MEANS" if not ok else "ENGINEERING NOTES", 14, UITheme.DIM))
		for h in hints:
			v.add_child(UITheme.label("· " + h, 16, UITheme.CYAN, true))
	outer.add_child(UITheme.button("OK", _clear_result, 0, true))

func close_panel() -> void:
	_save_assembly()
	super.close_panel()
