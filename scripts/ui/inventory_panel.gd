## Backpack, missions, journal and character sheet in one tabbed screen.
extends GamePanel

var tabs: TabContainer
var bag_list: VBoxContainer
var detail: VBoxContainer
var cap_label: Label
var selected_id := ""
var _confirm_discard := ""

func _ready() -> void:
	setup("Field Kit", "Backpack, missions, journal and character")
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	_build_bag()
	_build_missions()
	_build_journal()
	_build_character()
	_build_people()
	var start_tab := {"inventory": 0, "missions": 1, "journal": 2, "character": 3, "people": 4}
	tabs.current_tab = start_tab.get(args.get("tab", "inventory"), 0)
	EventBus.inventory_changed.connect(_refresh_bag)

func _build_bag() -> void:
	var h := UITheme.hbox(14)
	h.name = "Backpack"
	tabs.add_child(h)
	var left := UITheme.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	h.add_child(left)
	cap_label = UITheme.label("", 16, UITheme.DIM)
	left.add_child(cap_label)
	bag_list = UITheme.vbox(6)
	left.add_child(UITheme.scroll(bag_list))
	var right := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	detail = UITheme.vbox(8)
	right.add_child(detail)
	_refresh_bag()

func _refresh_bag() -> void:
	if not is_instance_valid(bag_list):
		return
	UITheme.clear(bag_list)
	cap_label.text = "Backpack slots: %d / %d   (stash surplus at the workshop component storage)" % [InventoryManager.slots_used(), InventoryManager.capacity()]
	var ids := InventoryManager.bag.keys()
	ids.sort_custom(func(a, b): return Data.item(a).category < Data.item(b).category if Data.item(a).category != Data.item(b).category else a < b)
	if ids.is_empty():
		bag_list.add_child(UITheme.label("Your backpack is empty. Search containers in the world.", 18, UITheme.DIM, true))
	for id in ids:
		bag_list.add_child(_item_row(id, InventoryManager.count(id)))
	if selected_id == "" or InventoryManager.count(selected_id) == 0:
		selected_id = ids[0] if not ids.is_empty() else ""
	_show_detail()

func _item_row(id: String, n: int) -> Control:
	var it := Data.item(id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	b.toggle_mode = true
	b.button_pressed = id == selected_id
	var row := UITheme.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	b.add_child(row)
	var icon := SchematicDraw.ItemIcon.new(it, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var name_l := UITheme.label(it.display_name, 19)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_l)
	var rar := UITheme.label(it.rarity_name(), 14, it.rarity_color())
	rar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rar)
	var cnt := UITheme.label("x%d" % n, 20, UITheme.YELLOW)
	cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cnt)
	b.pressed.connect(func():
		selected_id = id
		_confirm_discard = ""
		AudioManager.play_sfx("ui_click", -8.0)
		_refresh_bag())
	return b

func _show_detail() -> void:
	UITheme.clear(detail)
	if selected_id == "":
		detail.add_child(UITheme.label("Select an item.", 18, UITheme.DIM))
		return
	var it := Data.item(selected_id)
	var top := UITheme.hbox(12)
	top.add_child(SchematicDraw.ItemIcon.new(it, 72))
	var tv := UITheme.vbox(2)
	tv.add_child(UITheme.label(it.display_name, 24))
	tv.add_child(UITheme.label("%s  ·  %s" % [it.category_name(), it.rarity_name()], 16, it.rarity_color()))
	top.add_child(tv)
	detail.add_child(top)
	detail.add_child(UITheme.label(it.description, 18, UITheme.TEXT, true))
	for k in it.specs.keys():
		detail.add_child(UITheme.label("%s: %s" % [k, it.specs[k]], 16, UITheme.CYAN))
	detail.add_child(UITheme.spacer(false))
	var actions := UITheme.hbox(10)
	detail.add_child(actions)
	if it.category == ItemData.Category.CONSUMABLE:
		actions.add_child(UITheme.button("Use", func(): InventoryManager.use_consumable(selected_id), 120, true))
	var needed := InventoryManager.needed_for(selected_id)
	var confirming := _confirm_discard == selected_id
	var drop := UITheme.button("Discard anyway?" if confirming else "Discard 1", func():
		if needed != "" and _confirm_discard != selected_id:
			_confirm_discard = selected_id
			_show_detail()
			return
		_confirm_discard = ""
		InventoryManager.remove(selected_id, 1)
		EventBus.toast.emit("Discarded %s" % it.display_name, "info"), 170)
	drop.disabled = it.category == ItemData.Category.DEVICE
	drop.tooltip_text = "Devices can't be discarded." if drop.disabled else ""
	actions.add_child(drop)
	if needed != "" and not drop.disabled:
		detail.add_child(UITheme.label("Needed for %s. Store spare parts at the workshop instead of discarding them." % needed, 15, UITheme.WARN if confirming else UITheme.DIM, true))

func _build_missions() -> void:
	var v := UITheme.vbox(10)
	v.name = "Missions"
	tabs.add_child(UITheme.scroll(v))
	tabs.get_child(tabs.get_child_count() - 1).name = "Missions"
	for id in QuestManager.active:
		v.add_child(_mission_card(id, false))
	if QuestManager.active.is_empty():
		v.add_child(UITheme.label("No active missions.", 18, UITheme.DIM))
	if not QuestManager.completed.is_empty():
		v.add_child(UITheme.label("COMPLETED", 16, UITheme.DIM))
		for id in QuestManager.completed:
			v.add_child(_mission_card(id, true))

func _mission_card(id: String, done: bool) -> Control:
	var m := Data.mission(id)
	var c := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.ORANGE if not done and not m.is_side else UITheme.BORDER, 14)
	var v := UITheme.vbox(4)
	c.add_child(v)
	var kind := "SIDE" if m.is_side else "CHAPTER %d" % m.chapter
	v.add_child(UITheme.label("%s  ·  %s%s" % [kind, m.title.to_upper(), "  (done)" if done else ""], 20, UITheme.GOOD if done else UITheme.ORANGE))
	v.add_child(UITheme.label(m.description, 16, UITheme.DIM, true))
	if not done:
		var idx: int = QuestManager.progress.get(id, 0)
		for i in m.objectives.size():
			var o: Dictionary = m.objectives[i]
			var mark := "[x]" if i < idx else ("[>]" if i == idx else "[ ]")
			var col := UITheme.GOOD if i < idx else (UITheme.TEXT if i == idx else UITheme.DIM)
			v.add_child(UITheme.label("%s %s" % [mark, o["text"]], 17, col, true))
	return c

func _build_journal() -> void:
	var v := UITheme.vbox(10)
	var sc := UITheme.scroll(v)
	sc.name = "Journal"
	tabs.add_child(sc)
	if GameState.journal.is_empty():
		v.add_child(UITheme.label("Nothing recorded yet. Notes, recordings and clues will appear here.", 18, UITheme.DIM, true))
	var entries := GameState.journal.duplicate()
	entries.reverse()
	for e in entries:
		var colors := {"recording": UITheme.CYAN, "clue": UITheme.BAD, "note": UITheme.YELLOW}
		var c := UITheme.card(Color(0.07, 0.1, 0.16), Color(0, 0, 0, 0), 14)
		var ev := UITheme.vbox(4)
		c.add_child(ev)
		ev.add_child(UITheme.label("%s  ·  %s" % [String(e.get("kind", "note")).to_upper(), e.get("time", "")], 14, colors.get(e.get("kind", "note"), UITheme.DIM)))
		ev.add_child(UITheme.label(e.get("title", ""), 20))
		ev.add_child(UITheme.label(e.get("body", ""), 17, UITheme.DIM, true))
		v.add_child(c)

func _build_character() -> void:
	var v := UITheme.vbox(10)
	var sc := UITheme.scroll(v)
	sc.name = "Character"
	tabs.add_child(sc)
	v.add_child(UITheme.label("%s  ·  Electronics engineer  ·  %s" % [GameState.player_name, GameState.clock_string()], 22, UITheme.ORANGE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for s in [["Health", GameState.health, UITheme.BAD], ["Energy", GameState.energy, UITheme.YELLOW], ["Food", GameState.food, UITheme.ORANGE], ["Water", GameState.water, UITheme.CYAN]]:
		var l := UITheme.label("%s  %d" % [s[0], int(s[1])], 18)
		l.custom_minimum_size = Vector2(160, 0)
		grid.add_child(l)
		var b := UITheme.bar(s[2], s[1], 16)
		b.custom_minimum_size = Vector2(360, 16)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(b)
	v.add_child(UITheme.label("SKILLS", 16, UITheme.DIM))
	var skill_info := {
		"engineering": "Builds and research. Gained by assembling devices.",
		"exploration": "+2 backpack slots per level. Gained by searching the city.",
		"communication": "-0.5 dB receiver noise per level. Gained by making contact.",
	}
	for sk in ["engineering", "exploration", "communication"]:
		var row := UITheme.hbox(12)
		var l := UITheme.label("%s  Lv %d" % [sk.capitalize(), GameState.skill_level(sk)], 18, UITheme.TEXT)
		l.custom_minimum_size = Vector2(240, 0)
		row.add_child(l)
		var b := UITheme.bar(UITheme.CYAN, GameState.skill_progress(sk) * 100.0, 14)
		b.custom_minimum_size = Vector2(240, 14)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		row.add_child(UITheme.label(skill_info[sk], 15, UITheme.DIM))
		v.add_child(row)
	v.add_child(UITheme.label("Inventory capacity: %d slots   ·   Devices built: %d   ·   Technologies: %d" % [InventoryManager.capacity(), _total_built(), ResearchManager.researched.size()], 17, UITheme.DIM))
	if GameState.trust.has("mara") and GameState.has_flag("dlg_harbor_contact"):
		v.add_child(UITheme.label("RELATIONSHIPS", 16, UITheme.DIM))
		v.add_child(UITheme.label("Mara Okafor (Harbor)  ·  Trust %d" % int(GameState.trust["mara"]), 18, UITheme.CYAN))

var people_list: VBoxContainer

## Survivors you've met: who they are, how they feel about you, what it takes
## to recruit them, and gifts (one per survivor per day).
func _build_people() -> void:
	people_list = UITheme.vbox(10)
	var sc := UITheme.scroll(people_list)
	sc.name = "People"
	tabs.add_child(sc)
	EventBus.npcs_changed.connect(_refresh_people)
	_refresh_people()

func _refresh_people() -> void:
	if not is_instance_valid(people_list):
		return
	UITheme.clear(people_list)
	var shown := 0
	for id in NpcManager.survivors():
		if not NpcManager.is_met(id):
			continue
		shown += 1
		people_list.add_child(_person_card(id))
	if shown == 0:
		people_list.add_child(UITheme.label("You haven't met any survivors yet. Look for people on the street.", 18, UITheme.DIM, true))

func _person_card(id: String) -> Control:
	var c: CharacterData = Data.character(id)
	var card := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 12)
	var v := UITheme.vbox(4)
	card.add_child(v)
	var rel := NpcManager.relation(id)
	var head := UITheme.hbox(10)
	head.add_child(UITheme.label(c.display_name, 21, c.color))
	head.add_child(UITheme.label("%s  ·  %s" % [c.category_name(), c.role], 16, UITheme.DIM))
	head.add_child(UITheme.spacer())
	head.add_child(UITheme.label("%s (%d)" % [NpcManager.relation_label(rel), rel], 17, UITheme.CYAN))
	v.add_child(head)
	v.add_child(UITheme.label(c.personality, 16, UITheme.TEXT, true))
	v.add_child(UITheme.label(c.background, 15, UITheme.DIM, true))
	if not c.skills.is_empty():
		var sk: Array = []
		for k in c.skills.keys():
			sk.append("%s %d" % [k, int(c.skills[k])])
		v.add_child(UITheme.label("Skills: " + ", ".join(sk), 15, UITheme.TEXT, true))
	if NpcManager.is_recruited(id):
		v.add_child(UITheme.label("Working at your workshop. " + String(NpcManager.PERKS.get(c.perk, "")), 16, UITheme.GOOD, true))
	elif c.recruitable:
		var why := Cond.describe(c.recruit_if)
		var txt := "Ready to join you. Ask them." if why == "" else "Could join you: needs " + why + "."
		v.add_child(UITheme.label(txt + "  Specialist: " + String(NpcManager.PERKS.get(c.perk, "")), 15, UITheme.YELLOW, true))
	if not c.likes.is_empty():
		var row := UITheme.hbox(8)
		var liked: Array = []
		for item_id in c.likes:
			liked.append(Data.item_name(item_id))
		var gift_l := UITheme.label("Likes: %s.  %s" % [", ".join(liked), "Give one:" if NpcManager.can_gift(id) else "Gift given today."], 15, UITheme.DIM, true)
		gift_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gift_l)
		if NpcManager.can_gift(id):
			for item_id in c.likes:
				if InventoryManager.total_count(item_id) > 0:
					var iid: String = item_id
					row.add_child(UITheme.button(Data.item_name(iid), func():
						NpcManager.gift(id, iid)
						_refresh_bag(), 0))
		v.add_child(row)
	return card

func _total_built() -> int:
	var n := 0
	for k in WorkshopManager.devices_built.keys():
		n += int(WorkshopManager.devices_built[k])
	return n
