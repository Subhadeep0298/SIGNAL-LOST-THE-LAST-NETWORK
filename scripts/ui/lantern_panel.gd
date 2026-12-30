## The Lantern file: the hub screen for Chapters 3 to 6. Shows the chapter
## and its current step, and everything that is done from the workshop rather
## than out in the city: the council, the channel plan, the charter, the
## boat, and at node one the roll call, the release key and the last choice.
extends GamePanel

signal station_requested(panel: String, args: Dictionary)
signal return_requested

var body: VBoxContainer
var _hint_open := false

func _ready() -> void:
	panel_margin = 16
	setup("The Lantern file", _subtitle())
	body = UITheme.vbox(12)
	var sc := UITheme.scroll(body)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sc)
	EventBus.objective_changed.connect(_rebuild)
	NetGrid.changed.connect(_rebuild)
	Saga.refresh()
	_rebuild()

func _subtitle() -> String:
	var n := Saga.current()
	if n == 0:
		n = Saga.available()
	if n == 0:
		return "The story so far"
	return "Chapter %d: %s" % [n, String(Saga.CHAPTERS[n]["title"])]

func _rebuild() -> void:
	if not is_instance_valid(body) or _closing:
		return
	UITheme.clear(body)
	subtitle_label.text = _subtitle()
	_status()
	if Saga.at_uplink():
		_uplink()
	if Saga.started(4):
		_council()
	if Saga.has_hf() or QuestManager.is_active("c4_03_far"):
		_nodes()
	if QuestManager.is_active("c5_04_archive") and GameState.has_flag("c5_archive"):
		_talk_card("Who should know?", "You've heard the last recording. Decide who hears it next.", "Open the common channel", "c5_tell")
	if QuestManager.is_active("c6_01_passage"):
		_boat()
	if Saga.started(3):
		_tapes()
	if Story.complete():
		_rivermouth()

# ------------------------------------------------------------ helpers

func _card(title: String, color := UITheme.CYAN) -> VBoxContainer:
	var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.BORDER, 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var v := UITheme.vbox(8)
	card.add_child(v)
	v.add_child(UITheme.label(title, 21, color))
	return v

func _big(text: String, cb: Callable, accent := false, w := 0) -> Button:
	var b := UITheme.button(text, cb, w, accent)
	b.custom_minimum_size.y = 64
	return b

func _start(dialogue: String) -> Callable:
	return func():
		close_panel()
		DialogueManager.start(dialogue)

func _open(panel: String) -> Callable:
	return func():
		close_panel()
		station_requested.emit(panel, {})

func _talk_card(title: String, text: String, button: String, dialogue: String) -> void:
	var v := _card(title, UITheme.ORANGE)
	v.add_child(UITheme.label(text, 17, UITheme.TEXT, true))
	v.add_child(_big(button, _start(dialogue), true))

# ------------------------------------------------------------ status

func _status() -> void:
	var v := _card("Where things stand", UITheme.ORANGE)
	var n := Saga.available()
	if n > 0:
		v.add_child(UITheme.label(String(Saga.CHAPTERS[n]["pitch"]), 18, UITheme.TEXT, true))
		v.add_child(_big("Begin Chapter %d: %s" % [n, String(Saga.CHAPTERS[n]["title"])], func():
			close_panel()
			Saga.begin(n), true))
		return
	var again := Saga.unfinished_dialogue()
	if again != "":
		v.add_child(UITheme.label("You were in the middle of something.", 18, UITheme.TEXT, true))
		v.add_child(_big("Continue", _start(again), true))
		return
	var mid := Saga.current_mission()
	if mid != "":
		var m: MissionData = Data.mission(mid)
		var idx: int = int(QuestManager.progress.get(mid, 0))
		v.add_child(UITheme.label(m.title, 19, UITheme.TEXT))
		v.add_child(UITheme.label(m.description, 16, UITheme.DIM, true))
		for i in m.objectives.size():
			var o: Dictionary = m.objectives[i]
			var done: bool = i < idx or QuestManager.objective_done(o)
			v.add_child(UITheme.label(("Done: " if done else ("Next: " if i == idx else "Then: ")) + String(o["text"]), 17,
				UITheme.GOOD if done else (UITheme.YELLOW if i == idx else UITheme.DIM), true))
		if mid in ["c3_01_ghosts", "c3_02_crossing"] and RfManager.has_scanner():
			v.add_child(_big("Open the field scanner", _open("scanner"), true))
		return
	var e := Saga.ending()
	if e != "":
		v.add_child(UITheme.label("Ending: %s" % String(Saga.ENDINGS[e]["name"]), 20, UITheme.GOOD))
		v.add_child(UITheme.label(String(Saga.ENDINGS[e]["text"]), 17, UITheme.TEXT, true))
		v.add_child(UITheme.label(Saga.effect_text(), 16, UITheme.YELLOW, true))
		v.add_child(_big("Read the epilogue again", _open("epilogue")))
		return
	v.add_child(UITheme.label("Finish Chapter 2 first: The 104.3 transmission (Workshop menu).", 18, UITheme.DIM, true))

# ------------------------------------------------------------ Chapter 4

func _council() -> void:
	if QuestManager.is_active("c4_01_table"):
		var v := _card("The first council", UITheme.ORANGE)
		var got := NetGrid.connected_settlements()
		var names: Array = []
		for id in got:
			names.append(String(NetSites.site(String(id))["name"]))
		v.add_child(UITheme.label("Connected settlements: %d of %d%s" % [mini(got.size(), Saga.TABLE_NEEDS), Saga.TABLE_NEEDS, "" if names.is_empty() else "  ·  " + ", ".join(names)], 17, UITheme.TEXT, true))
		var row := UITheme.hbox(10)
		v.add_child(row)
		var b := _big("Hold the council", _start("c4_council"), true, 260)
		b.disabled = not GameState.has_flag("c4_three")
		row.add_child(b)
		if b.disabled:
			row.add_child(_big("Network operations", _open("netops")))
		return
	if QuestManager.is_active("c4_02_shares") and not GameState.has_flag("c4_fuel_settled"):
		_talk_card("The diesel", "The Railyard has a tanker of diesel. St. Agnes needs it for the theatre, Elena for a food train. Three fuel cans of your own would cover both.", "Hear them out", "c4_fuel")
	if QuestManager.is_active("c4_04_charter") and not GameState.has_flag("c4_charter"):
		_talk_card("The charter", "A rumour has emptied two houses at Harbor. The council has to agree who may speak on the network.", "Call the council", "c4_charter_vote")
	_shares()

func _shares() -> void:
	var locked := Saga.shares_locked()
	var v := _card("Council: twelve channels" + ("  ·  agreed" if locked else ""), UITheme.GOOD if locked else UITheme.CYAN)
	if not locked:
		v.add_child(UITheme.label("The backbone carries %d voices at once. Nobody may go below what they can live with. Anyone who gets everything they ask for sends supplies and remembers it." % Saga.CHANNELS, 16, UITheme.DIM, true))
	var s := Saga.shares()
	for g in Saga.SHARE_ORDER:
		var gid: String = g
		var d: Dictionary = Saga.SHARES[gid]
		var n := int(s[gid])
		var row := UITheme.hbox(10)
		v.add_child(row)
		var info := UITheme.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UITheme.label(String(d["name"]), 18, UITheme.TEXT))
		info.add_child(UITheme.label("%s Needs %d, asks for %d." % [String(d["why"]), int(d["min"]), int(d["want"])], 15, UITheme.DIM, true))
		var col := UITheme.GOOD if n >= int(d["want"]) else (UITheme.TEXT if n >= int(d["min"]) else UITheme.WARN)
		if not locked:
			var minus := _big("−", func(): _turn_share(gid, -1), false, 72)
			minus.disabled = n <= 0
			row.add_child(minus)
		var lab := UITheme.label(str(n), 30, col)
		lab.custom_minimum_size.x = 44
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(lab)
		if not locked:
			var plus := _big("+", func(): _turn_share(gid, 1), false, 72)
			plus.disabled = n >= int(d["want"]) or Saga.shares_used() >= Saga.CHANNELS
			row.add_child(plus)
	if locked:
		return
	var why := Saga.shares_blocker()
	v.add_child(UITheme.label("Shared out: %d of %d. %s" % [Saga.shares_used(), Saga.CHANNELS, why], 17, UITheme.WARN if why != "" else UITheme.GOOD, true))
	var adopt := _big("Adopt this plan", func():
		if Saga.adopt_shares():
			close_panel(), true, 260)
	adopt.disabled = why != ""
	v.add_child(adopt)

func _turn_share(g: String, by: int) -> void:
	Saga.set_share(g, int(Saga.shares()[g]) + by)
	AudioManager.play_sfx("tool_use", -10.0)
	_rebuild()

func _nodes() -> void:
	var v := _card("The nine nodes  ·  %d answer" % Saga.nodes_answered())
	var lines: Array = ["Four: your city", "Five: Rivermouth"]
	for id in Saga.NODE_ORDER:
		var d: Dictionary = Saga.NODES[id]
		lines.append("%s: %s" % [String(id).capitalize(), String(d["city"]) if Saga.contacted(id) else "no contact yet"])
	lines.append("One: %s" % ("Ruth Halden" if GameState.has_flag("c6_node_one") else ("a lamp out at sea" if GameState.has_flag("chapter5_complete") else "unknown")))
	v.add_child(UITheme.label("  ·  ".join(lines), 16, UITheme.TEXT, true))
	if not GameState.has_flag("c4_all_distant"):
		var b := _big("Open the short wave set", _open("hf"), QuestManager.is_active("c4_03_far"))
		b.disabled = not Saga.has_hf()
		v.add_child(b)

# ------------------------------------------------------------ side stories

func _tapes() -> void:
	var n := Saga.tape_count()
	var v := _card("Night tapes  ·  %d of %d" % [n, Saga.TAPES.size()], UITheme.GOOD if n == Saga.TAPES.size() else UITheme.CYAN)
	for id in Saga.TAPES:
		var s: Dictionary = Saga.SITES[id]
		if Saga.has_tape(id):
			v.add_child(UITheme.label(String(s["title"]), 17, UITheme.GOOD, true))
			v.add_child(UITheme.label(String(s["body"]), 15, UITheme.DIM, true))
		else:
			v.add_child(UITheme.label("Still out there: %s" % Saga.tape_hint(id), 16, UITheme.DIM, true))

func _rivermouth() -> void:
	var asking: bool = QuestManager.is_active("s12_the_other_varga") and not GameState.has_flag("s12_asked_ines")
	var v := _card("Rivermouth", UITheme.ORANGE if asking else UITheme.CYAN)
	v.add_child(UITheme.label("Tomas wants to know if she has ever stripped a diesel with a butter knife." if asking else "Ines keeps the link east open.", 17, UITheme.TEXT, true))
	v.add_child(_big("Call Rivermouth", _start("s12_ines" if asking else "c3_rivermouth_chat"), asking))

# ------------------------------------------------------------ Chapter 6

func _boat() -> void:
	var v := _card("The Margaret-Ann", UITheme.ORANGE)
	if GameState.has_flag("c6_passage"):
		v.add_child(UITheme.label("Mara will take you across whenever you like: node one is on the travel map.", 17, UITheme.GOOD, true))
		return
	v.add_child(UITheme.label("Mara's boat can reach node one on two cans of fuel. You have %d." % InventoryManager.total_count("fuel_can"), 17, UITheme.TEXT, true))
	v.add_child(_big("Call Mara about the boat", _start("c6_boat"), true))

func _uplink() -> void:
	if not GameState.has_flag("c6_rollcall"):
		if QuestManager.is_active("c6_03_rollcall"):
			_talk_card("Uplink  ·  roll call", "%d of nine nodes will answer you. Lantern needs %d to believe it's a quorum." % [Saga.nodes_answered(), Saga.QUORUM], "Call the roll", "c6_roll")
		return
	_release()
	if GameState.has_flag("c6_key"):
		_choice()

func _release() -> void:
	var done := Saga.released()
	var v := _card("Release key" + ("  ·  accepted" if done else ""), UITheme.GOOD if done else UITheme.ORANGE)
	if done:
		v.add_child(UITheme.label(Saga.RELEASE_TEXT, 17, UITheme.GOOD, true))
		return
	v.add_child(UITheme.label("Lantern answers in the same cipher as the first bursts. Turn the wheels until its reply reads as words.", 16, UITheme.DIM, true))
	v.add_child(UITheme.label(Saga.release_cipher(), 17, UITheme.DIM, true))
	var row := UITheme.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var w := Saga.release_wheels()
	for i in 4:
		var k: int = i
		var col := UITheme.vbox(4)
		row.add_child(col)
		col.add_child(_big("+", func(): _turn(k, 1), false, 72))
		var lab := UITheme.label(str(int(w[i])), 34, UITheme.ORANGE)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(lab)
		col.add_child(_big("−", func(): _turn(k, -1), false, 72))
	v.add_child(UITheme.label(Saga.release_preview(), 18, UITheme.TEXT, true))
	v.add_child(_big("Hide hint" if _hint_open else "Hint", func():
		_hint_open = not _hint_open
		_rebuild()))
	if _hint_open:
		v.add_child(UITheme.label("7 3 1 2 locked it. Dr. Halden made the way out so simple that nobody would guess it. How do you undo something, step by step?", 16, UITheme.YELLOW, true))

func _turn(i: int, by: int) -> void:
	AudioManager.play_sfx("tool_use", -10.0)
	if Saga.turn_release(i, int(Saga.release_wheels()[i]) + by):
		_hint_open = false
		close_panel()
		return
	_rebuild()

func _choice() -> void:
	if not QuestManager.is_active("c6_04_last"):
		return
	var v := _card("The last transmission", UITheme.ORANGE)
	v.add_child(UITheme.label("Lantern will do what the nodes ask, once. %d of nine nodes stand with you. You can change your mind until it's sent." % Saga.nodes_answered(), 17, UITheme.TEXT, true))
	for id in Saga.ENDING_ORDER:
		var eid: String = id
		var d: Dictionary = Saga.ENDINGS[eid]
		var row := UITheme.hbox(10)
		v.add_child(row)
		var info := UITheme.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var mine := Saga.choice() == eid
		info.add_child(UITheme.label(String(d["short"]) + ("  ·  chosen" if mine else ""), 19, UITheme.GOOD if mine else UITheme.TEXT))
		info.add_child(UITheme.label(String(d["text"]), 16, UITheme.DIM, true))
		if not Saga.can_pick(eid):
			info.add_child(UITheme.label("Needs %d nodes. Call the missing cities on short wave from the workshop." % int(d["nodes"]), 15, UITheme.WARN, true))
		var b := _big("Chosen" if mine else "Choose", func():
			if Saga.pick(eid):
				_rebuild(), not mine, 150)
		b.disabled = mine or not Saga.can_pick(eid)
		row.add_child(b)
	if Saga.choice() != "":
		v.add_child(_big("Send it on the next pass", _open("dish"), true))
