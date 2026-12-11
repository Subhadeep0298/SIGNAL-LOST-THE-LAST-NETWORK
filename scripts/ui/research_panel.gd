## Technology tree with five branches. Research needs resources, earlier
## research and story progress.
extends GamePanel

const BRANCHES := ["Electronics", "RF Engineering", "Energy", "Networking", "Infrastructure"]
const BRANCH_COLORS := [Color(1.0, 0.62, 0.22), Color(0.35, 0.9, 1.0), Color(1.0, 0.85, 0.3), Color(0.45, 0.95, 0.55), Color(0.8, 0.6, 1.0)]

var grid: HBoxContainer
var detail: VBoxContainer
var selected := ""

func _ready() -> void:
	panel_margin = 16
	setup("Research Station", "Technology tree · blueprints · signal analysis notes")
	grid = UITheme.hbox(10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
	var dcard := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 14)
	dcard.custom_minimum_size = Vector2(0, 150)
	content.add_child(dcard)
	detail = UITheme.vbox(6)
	dcard.add_child(detail)
	EventBus.tech_researched.connect(func(_t): _refresh())
	# Default selection: first researchable tech
	for id in Data.techs.keys():
		if ResearchManager.check(id)["ok"]:
			selected = id
			break
	if selected == "":
		selected = "basic_circuits"
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(grid):
		return
	UITheme.clear(grid)
	for bi in BRANCHES.size():
		var col := UITheme.vbox(6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(col)
		col.add_child(UITheme.label(BRANCHES[bi].to_upper(), 15, BRANCH_COLORS[bi]))
		var techs: Array = []
		for id in Data.techs.keys():
			if Data.tech(id).branch == BRANCHES[bi]:
				techs.append(Data.tech(id))
		techs.sort_custom(func(a, b): return a.tier < b.tier)
		var inner := UITheme.vbox(6)
		col.add_child(UITheme.scroll(inner))
		for t in techs:
			inner.add_child(_tech_button(t, BRANCH_COLORS[bi]))
	_refresh_detail()

func _tech_button(t: TechData, branch_col: Color) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 66)
	b.clip_text = true
	var done := ResearchManager.is_researched(t.id)
	var chk := ResearchManager.check(t.id)
	var state := "DONE" if done else ("READY" if chk["ok"] else ("CH.%d" % t.chapter_lock if t.chapter_lock > GameState.chapter else "LOCKED"))
	if not done and not chk["ok"] and t.chapter_lock <= GameState.chapter:
		var only_parts := true
		for r in chk["reasons"]:
			if not String(r).begins_with("Need "):
				only_parts = false
		if only_parts:
			state = "NEEDS PARTS"
	b.text = "T%d  %s\n%s" % [t.tier, t.display_name, state]
	b.add_theme_font_size_override("font_size", 15)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var bg := Color(0.08, 0.12, 0.18)
	var border := Color(0.3, 0.4, 0.5, 0.4)
	if done:
		bg = Color(0.1, 0.22, 0.16)
		border = UITheme.GOOD
	elif chk["ok"]:
		bg = Color(0.25, 0.17, 0.07)
		border = UITheme.ORANGE
	if t.id == selected:
		border = Color.WHITE
	b.add_theme_stylebox_override("normal", UITheme.sb(bg, border, 8, 2, 10))
	b.add_theme_stylebox_override("hover", UITheme.sb(bg.lightened(0.1), border, 8, 2, 10))
	b.add_theme_stylebox_override("pressed", UITheme.sb(bg.lightened(0.15), border, 8, 2, 10))
	b.add_theme_color_override("font_color", UITheme.TEXT if (done or chk["ok"]) else UITheme.DIM)
	b.pressed.connect(func():
		selected = t.id
		AudioManager.play_sfx("ui_click", -8.0)
		_refresh())
	return b

func _refresh_detail() -> void:
	UITheme.clear(detail)
	var t: TechData = Data.tech(selected)
	if t == null:
		return
	var top := UITheme.hbox(14)
	detail.add_child(top)
	var v := UITheme.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(v)
	v.add_child(UITheme.label("%s  ·  %s tier %d" % [t.display_name, t.branch, t.tier], 22, UITheme.ORANGE))
	v.add_child(UITheme.label(t.description, 17, UITheme.TEXT, true))
	var cost_txt: Array = []
	for k in t.cost.keys():
		cost_txt.append("%s %d/%d" % [Data.item_name(k), min(InventoryManager.total_count(k), int(t.cost[k])), int(t.cost[k])])
	v.add_child(UITheme.label("Cost: " + (", ".join(cost_txt) if not cost_txt.is_empty() else "none (notes only)"), 16, UITheme.CYAN, true))
	if not t.unlocks_blueprints.is_empty():
		var names: Array = []
		for bpid in t.unlocks_blueprints:
			names.append(Data.blueprint(bpid).display_name if Data.blueprint(bpid) else bpid)
		v.add_child(UITheme.label("Unlocks blueprint: " + ", ".join(names), 16, UITheme.GOOD, true))
	var chk := ResearchManager.check(selected)
	if not chk["ok"] and not chk.get("done", false):
		v.add_child(UITheme.label("Requirements: " + "; ".join(chk["reasons"]), 15, UITheme.WARN, true))
	var btn := UITheme.button("RESEARCHED" if chk.get("done", false) else "RESEARCH", func():
		if ResearchManager.research(selected):
			_refresh(), 220, true)
	btn.disabled = not chk["ok"]
	btn.custom_minimum_size.y = 70
	top.add_child(btn)
