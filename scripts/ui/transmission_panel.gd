## Chapter 2: the 104.3 transmission. Where the bursts were logged, the
## decryption wheels, what the survivor groups think, and the decision.
extends GamePanel

signal station_requested(panel: String, args: Dictionary)
signal return_requested

var body: VBoxContainer
var _hint_open := false

func _ready() -> void:
	panel_margin = 16
	setup("The 104.3 transmission", "Chapter 2: FIRST CONNECTION")
	body = UITheme.vbox(12)
	var sc := UITheme.scroll(body)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sc)
	EventBus.objective_changed.connect(_rebuild)
	EventBus.rf_changed.connect(_rebuild)
	NetGrid.changed.connect(_rebuild)
	_rebuild()

func _rebuild() -> void:
	if not is_instance_valid(body) or _closing:
		return
	UITheme.clear(body)
	_status()
	if not Story.started():
		return
	_bursts()
	if QuestManager.is_completed(Story.MISSIONS[0]):
		_cipher()
	if Story.decrypted() and (QuestManager.is_active(Story.MISSIONS[2]) or QuestManager.is_completed(Story.MISSIONS[2])):
		_groups()
	if QuestManager.is_active(Story.MISSIONS[3]) or Story.decision() != "":
		_decision()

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

# ------------------------------------------------------------ status

func _status() -> void:
	var v := _card("Where things stand", UITheme.ORANGE)
	if not GameState.has_flag("chapter1_complete"):
		v.add_child(UITheme.label("Finish Chapter 1 first: reach Harbor.", 18, UITheme.DIM, true))
		return
	if Story.available():
		v.add_child(UITheme.label("Since your link to Harbor went up, something new rides on the 104.3 carrier: short data bursts between the numbers. This is an optional storyline. Chapter 1 stays exactly as you left it.", 18, UITheme.TEXT, true))
		v.add_child(_big("Listen to the carrier (begin Chapter 2)", func():
			close_panel()
			Story.begin(), true))
		return
	var mid := Story.current_mission()
	if mid != "":
		var m: MissionData = Data.mission(mid)
		var idx: int = int(QuestManager.progress.get(mid, 0))
		v.add_child(UITheme.label(m.title, 19, UITheme.TEXT))
		if idx < m.objectives.size():
			v.add_child(UITheme.label(String(m.objectives[idx]["text"]), 17, UITheme.YELLOW, true))
	elif Story.complete():
		v.add_child(UITheme.label("Chapter 2 complete. %s" % ("You answered the sync and relinked the city." if Story.relinked() else "You sent HOLD and kept the districts islanded."), 18, UITheme.GOOD, true))
	else:
		v.add_child(UITheme.label("The decision is made.", 18, UITheme.GOOD, true))

# ------------------------------------------------------------ bursts

func _bursts() -> void:
	var entries := Story.burst_log()
	var n := entries.size()
	var v := _card("Burst log  ·  %d of %d districts" % [mini(n, Story.BURSTS_NEEDED), Story.BURSTS_NEEDED])
	if n == 0:
		v.add_child(UITheme.label("No copies yet.", 17, UITheme.DIM))
	for e in entries:
		var how := "recorded with the field scanner"
		if String(e["how"]) == "network":
			how = "logged by %s" % String(NetSites.site(String(e["node"]))["name"])
		var place := RfManager.area_name(String(e["area"]))
		v.add_child(UITheme.label("%s: %s" % [place.substr(0, 1).to_upper() + place.substr(1), how], 17, UITheme.GOOD, true))
	if QuestManager.is_active(Story.MISSIONS[0]):
		v.add_child(UITheme.label("Record 104.3 with the field scanner in any district, or connect a settlement node to your network and its operators log the bursts for you.", 16, UITheme.DIM, true))
		if RfManager.has_scanner():
			v.add_child(_big("Open the field scanner", func():
				close_panel()
				station_requested.emit("scanner", {})))

# ------------------------------------------------------------ cipher

func _cipher() -> void:
	var done := Story.decrypted()
	var v := _card("Decryption" + ("  ·  solved" if done else ""), UITheme.GOOD if done else UITheme.CYAN)
	if done:
		v.add_child(UITheme.label("Key 7 3 1 2", 17, UITheme.DIM))
		v.add_child(UITheme.label(Story.PLAINTEXT, 18, UITheme.GOOD, true))
		return
	v.add_child(UITheme.label("Each wheel shifts every fourth letter back by its number. Turn the wheels until the bursts read as words.", 16, UITheme.DIM, true))
	v.add_child(UITheme.label(Story.ciphertext(), 17, UITheme.DIM, true))
	var row := UITheme.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var w := Story.wheels()
	for i in 4:
		var col := UITheme.vbox(4)
		row.add_child(col)
		var up := _big("+", func(): _turn(i, 1), false, 72)
		col.add_child(up)
		var lab := UITheme.label(str(int(w[i])), 34, UITheme.ORANGE)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(lab)
		col.add_child(_big("−", func(): _turn(i, -1), false, 72))
	v.add_child(UITheme.label(Story.preview(), 18, UITheme.TEXT, true))
	var hrow := UITheme.hbox(10)
	v.add_child(hrow)
	hrow.add_child(_big("Hide hint" if _hint_open else "Hint", func():
		_hint_open = not _hint_open
		_rebuild()))
	if _hint_open:
		var hl := UITheme.label(Story.hint(), 16, UITheme.YELLOW, true)
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(hl)

func _turn(i: int, d: int) -> void:
	var was := Story.decrypted()
	AudioManager.play_sfx("tool_use", -10.0)
	Story.set_wheel(i, int(Story.wheels()[i]) + d)
	if Story.decrypted() and not was:
		close_panel()
		return
	_rebuild()

# ------------------------------------------------------------ groups

func _groups() -> void:
	var v := _card("What the survivors think")
	v.add_child(UITheme.label("Hear at least one group on each side before you decide.", 16, UITheme.DIM, true))
	for g in Story.GROUP_ORDER:
		var d: Dictionary = Story.GROUPS[g]
		var row := UITheme.hbox(10)
		v.add_child(row)
		var info := UITheme.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UITheme.label("%s  ·  %s" % [String(d["name"]), String(d["who"])], 18, UITheme.TEXT))
		var side := String(d["side"])
		info.add_child(UITheme.label(String(Story.SIDE_TEXT[side]), 15, UITheme.GOOD if side == "relink" else UITheme.WARN))
		var r := Story.reach(g)
		info.add_child(UITheme.label(("Heard. " if Story.heard(g) else "") + String(r["how"]), 15, UITheme.DIM, true))
		var b := _big("Listen again" if Story.heard(g) else "Talk", func():
			close_panel()
			Story.talk(g), not Story.heard(g), 180)
		b.disabled = not Story.can_talk(g)
		row.add_child(b)

# ------------------------------------------------------------ decision

func _decision() -> void:
	if Story.decision() != "":
		var v := _card("The decision", UITheme.GOOD)
		if Story.relinked():
			v.add_child(UITheme.label("You answered the sync. The city feeders are live: the workshop draws %d W more from the city line, Harbor's pump runs and the Railyard has power. The surge cost each network node %d%% condition." % [int(Story.RELINK_FEED_W), int(Story.SURGE_DAMAGE_PREPARED if GameState.has_flag("restored_substation") else Story.SURGE_DAMAGE)], 17, UITheme.TEXT, true))
		else:
			v.add_child(UITheme.label("You sent HOLD. The districts stay islanded and the bursts are quiet. Network nodes wear %d%% more slowly, and St. Agnes and the civil defence desk sent supplies to your storage." % int(round((1.0 - Story.ISLAND_WEAR) * 100.0)), 17, UITheme.TEXT, true))
		return
	var v := _card("Quorum", UITheme.ORANGE)
	var dmg := Story.SURGE_DAMAGE_PREPARED if GameState.has_flag("restored_substation") else Story.SURGE_DAMAGE
	v.add_child(UITheme.label("Answer the sync: every feeder switches on at once. The workshop gains %d W from the city line. Every network node loses %d%% condition in the surge%s. Harbor and the Railyard trust you more, St. Agnes less." % [int(Story.RELINK_FEED_W), int(dmg), " (the restored substation absorbs most of it)" if dmg < Story.SURGE_DAMAGE else "; restoring the substation first would absorb most of it"], 17, UITheme.TEXT, true))
	v.add_child(UITheme.label("Send HOLD: the districts stay islanded. The guard stops polling, so network nodes wear more slowly, and St. Agnes and the civil defence desk send supplies. Harbor and the Railyard stay without city power.", 17, UITheme.TEXT, true))
	v.add_child(UITheme.label("You can only choose once.", 16, UITheme.WARN))
	var b := _big("Decide what to send", func():
		close_panel()
		DialogueManager.start("c2_decision"), true)
	b.disabled = not Story.can_decide()
	v.add_child(b)
