## Crew and skills: the six skill categories with what each level unlocks,
## and the workshop routines recruited specialists can be put on.
extends GamePanel

var body: VBoxContainer
var tab := "crew"
var tab_row: HBoxContainer

func _ready() -> void:
	panel_margin = 16
	setup("Crew and Skills", "What you can do, and who keeps the workshop running")
	tab = String(args.get("tab", "crew"))
	tab_row = UITheme.hbox(8)
	content.add_child(tab_row)
	body = UITheme.vbox(10)
	var sc := UITheme.scroll(body)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sc)
	EventBus.crew_changed.connect(_rebuild)
	EventBus.skills_changed.connect(_rebuild)
	EventBus.npcs_changed.connect(_rebuild)
	_rebuild()

func _rebuild() -> void:
	if not is_instance_valid(body):
		return
	UITheme.clear(tab_row)
	for t in [["crew", "Workshop routines"], ["skills", "Skills"]]:
		var b := UITheme.button(t[1], func():
			tab = t[0]
			_rebuild(), 220, tab == t[0])
		b.custom_minimum_size.y = 52
		tab_row.add_child(b)
	UITheme.clear(body)
	if tab == "skills":
		_skills()
	else:
		_crew()

# ------------------------------------------------------------ skills

func _skills() -> void:
	body.add_child(UITheme.label("Each skill grows as you do that kind of work. Levels 2 and 3 unlock something new to do.", 16, UITheme.DIM, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for sk in Skills.ORDER:
		grid.add_child(_skill_card(String(sk)))

func _skill_card(sk: String) -> Control:
	var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.BORDER, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UITheme.vbox(4)
	card.add_child(v)
	var lv := GameState.skill_level(sk)
	var h := UITheme.hbox(8)
	v.add_child(h)
	h.add_child(UITheme.label(Skills.name_of(sk), 19, UITheme.TEXT))
	h.add_child(UITheme.spacer())
	h.add_child(UITheme.label("Lv %d" % lv, 19, UITheme.CYAN))
	v.add_child(UITheme.bar(UITheme.CYAN, GameState.skill_progress(sk) * 100.0, 10))
	v.add_child(UITheme.label(String(Skills.CATS[sk]["about"]), 14, UITheme.DIM, true))
	var ab: Dictionary = Skills.CATS[sk]["abilities"]
	for need in [2, 3]:
		var a: Dictionary = ab[need]
		var got: bool = lv >= int(need)
		v.add_child(UITheme.label("%s %s" % ["Unlocked:" if got else "Level %d:" % need, String(a["name"])], 15, UITheme.GOOD if got else UITheme.YELLOW))
		v.add_child(UITheme.label(String(a["text"]), 14, UITheme.TEXT if got else UITheme.DIM, true))
	return card

# ------------------------------------------------------------ crew routines

func _crew() -> void:
	var running := 0
	for id in Automation.ORDER:
		if Automation.active(id):
			running += 1
	body.add_child(UITheme.label("Routines unlocked: %d of %d  ·  running: %d" % [Automation.unlocked_count(), Automation.ORDER.size(), running], 17, UITheme.ORANGE))
	if NpcManager.recruited.is_empty():
		body.add_child(UITheme.label("Nobody has joined you yet. Recruited survivors can be put on these routines once you've learned the skill behind them.", 16, UITheme.DIM, true))
	for id in Automation.ORDER:
		body.add_child(_task_card(String(id)))
	if not WorkshopManager.auto_log.is_empty():
		body.add_child(UITheme.label("RECENT", 16, UITheme.DIM))
		var entries: Array = WorkshopManager.auto_log.duplicate()
		entries.reverse()
		for e in entries.slice(0, 6):
			body.add_child(UITheme.label("%s  %s" % [String(e["time"]), String(e["text"])], 14, UITheme.TEXT, true))

func _task_card(id: String) -> Control:
	var t := Automation.task(id)
	var on := Automation.active(id)
	var block := Automation.blocker(id)
	var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.GOOD if on else UITheme.BORDER, 12)
	var v := UITheme.vbox(5)
	card.add_child(v)
	var h := UITheme.hbox(8)
	v.add_child(h)
	h.add_child(UITheme.label(String(t["name"]), 19, UITheme.TEXT))
	h.add_child(UITheme.spacer())
	var state := "Locked"
	var col := UITheme.DIM
	if on:
		state = "Running: " + Automation._name(Automation.assigned(id))
		col = UITheme.GOOD
	elif block == "":
		state = "Ready, nobody on it"
		col = UITheme.YELLOW
	h.add_child(UITheme.label(state, 15, col))
	v.add_child(UITheme.label(String(t["about"]), 15, UITheme.DIM, true))
	if block != "":
		v.add_child(UITheme.label(block, 15, UITheme.WARN, true))
	var who: Array = []
	for npc in t["crew"]:
		who.append(Automation._name(String(npc)))
	v.add_child(UITheme.label("Who can do it: " + ", ".join(who), 14, UITheme.CYAN, true))
	var extra := _status_line(id)
	if extra != "" and block == "":
		v.add_child(UITheme.label(extra, 15, UITheme.TEXT, true))
	if block != "":
		return card
	var row := UITheme.hbox(8)
	v.add_child(row)
	var cands := Automation.candidates(id)
	if cands.is_empty():
		row.add_child(UITheme.label("None of them has joined you yet.", 15, UITheme.DIM))
	for npc in cands:
		var is_on := Automation.assigned(id) == String(npc)
		var other := Automation.task_of(String(npc))
		var label := Automation._name(String(npc))
		if other != "" and other != id:
			label += " (move)"
		var b := UITheme.button(label, func():
			if is_on:
				Automation.unassign(id)
			else:
				var err := Automation.assign(id, String(npc))
				if err != "":
					EventBus.toast.emit(err, "warning")
			AudioManager.play_sfx("beep_ok", -8.0), 150, is_on)
		b.custom_minimum_size.y = 52
		b.tooltip_text = "Tap again to take them off." if is_on else ""
		row.add_child(b)
	if Automation.assigned(id) != "":
		var stop := UITheme.button("Stop", func(): Automation.unassign(id), 100)
		stop.custom_minimum_size.y = 52
		row.add_child(stop)
	return card

func _status_line(id: String) -> String:
	match id:
		"charging":
			return "Flat 9 V batteries: %d  ·  charged so far: %d" % [InventoryManager.total_count("battery_9v_flat"), int(WorkshopManager.auto_stats.get(id, 0))]
		"sorting":
			return "Scrap boards: %d  ·  batches sorted: %d" % [InventoryManager.total_count("circuit_board_scrap"), int(WorkshopManager.auto_stats.get(id, 0))]
		"power_watch":
			return Automation.forecast_text()
		"net_watch":
			var broken := 0
			for nid in NetGrid.nodes.keys():
				if NetGrid.fault(String(nid)) != "":
					broken += 1
			return "Nodes with a fault right now: %d" % broken
		"maintenance":
			var w := Automation.most_worn()
			var due := "Next: %s (%d%%)" % [NetSites.site(w)["name"], int(NetGrid.condition(w))] if w != "" else "Nothing needs a service."
			return "%s  ·  services done: %d" % [due, int(WorkshopManager.auto_stats.get(id, 0))]
	return ""
