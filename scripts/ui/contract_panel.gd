## Engineering contract board: today's offers and the jobs you've taken on.
extends GamePanel

var body: HBoxContainer
var status_label: Label

func _ready() -> void:
	panel_margin = 16
	setup("Contract Board", "Engineering jobs from the survivors · up to %d at a time" % ContractManager.MAX_ACTIVE)
	status_label = UITheme.label("", 16, UITheme.DIM, true)
	content.add_child(status_label)
	body = UITheme.hbox(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	EventBus.contracts_changed.connect(_rebuild)
	_rebuild()

func _rebuild() -> void:
	if not is_instance_valid(body):
		return
	UITheme.clear(body)
	if not ContractManager.board_unlocked():
		var l := UITheme.label("Nobody has work for you yet. Get the workshop powered and meet a few survivors first.", 19, UITheme.DIM, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(l)
		return
	var left := _column("OFFERED TODAY", UITheme.ORANGE)
	var right := _column("YOUR CONTRACTS  %d / %d" % [ContractManager.active.size(), ContractManager.MAX_ACTIVE], UITheme.CYAN)
	var offers := ContractManager.current_offers()
	if offers.is_empty():
		left.add_child(UITheme.label("No new offers today. Check back tomorrow.", 16, UITheme.DIM, true))
	for o in offers:
		left.add_child(_offer_card(o))
	if ContractManager.active.is_empty():
		right.add_child(UITheme.label("You haven't taken any contracts.", 16, UITheme.DIM, true))
	for c in ContractManager.active:
		right.add_child(_active_card(c))
	if ContractManager.reward_mult() > 1.0:
		status_label.text = "Your organizer brings in harder jobs and %d%% better pay." % int(round((ContractManager.reward_mult() - 1.0) * 100.0))

func _column(title: String, col: Color) -> VBoxContainer:
	var outer := UITheme.vbox(8)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(outer)
	outer.add_child(UITheme.label(title, 16, col))
	var v := UITheme.vbox(10)
	var sc := UITheme.scroll(v)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(sc)
	return v

func _client_name(t: ContractData) -> String:
	var ch := Data.character(t.client)
	return ch.display_name if ch != null else t.client

func _header(v: VBoxContainer, t: ContractData, level: int) -> void:
	var h := UITheme.hbox(8)
	v.add_child(h)
	h.add_child(UITheme.label(t.title, 19, UITheme.TEXT))
	h.add_child(UITheme.spacer())
	h.add_child(UITheme.label(["Easy", "Standard", "Hard"][clampi(level, 0, 2)], 15, [UITheme.GOOD, UITheme.YELLOW, UITheme.BAD][clampi(level, 0, 2)]))
	v.add_child(UITheme.label("From " + _client_name(t), 15, UITheme.CYAN))

func _offer_card(o: Dictionary) -> Control:
	var t := ContractManager.template(String(o["id"]))
	var lv := ContractManager.level_def(o)
	var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.BORDER, 12)
	var v := UITheme.vbox(5)
	card.add_child(v)
	_header(v, t, int(o["level"]))
	v.add_child(UITheme.label(t.description, 15, UITheme.DIM, true))
	for ob in lv.get("objectives", []):
		v.add_child(UITheme.label("• " + ContractManager.describe_objective(ob), 15, UITheme.TEXT, true))
	v.add_child(UITheme.label("Pays: " + ContractManager.reward_text(lv.get("rewards", {})), 15, UITheme.GOOD, true))
	var ch: Dictionary = lv.get("challenge", {})
	if not ch.is_empty():
		v.add_child(UITheme.label("Optional: %s. Bonus: %s" % [String(ch.get("label", "")), ContractManager.reward_text(ch.get("bonus", {}))], 14, UITheme.YELLOW, true))
	var b := UITheme.button("Accept", func():
		if not ContractManager.accept(String(o["id"])):
			status_label.text = "You already have %d contracts. Finish or drop one first." % ContractManager.MAX_ACTIVE
		_rebuild(), 0, true)
	b.disabled = ContractManager.active.size() >= ContractManager.MAX_ACTIVE
	v.add_child(b)
	return card

func _active_card(c: Dictionary) -> Control:
	var t := ContractManager.template(String(c["id"]))
	var lv := ContractManager.level_def(c)
	var ready := ContractManager.ready_to_turn_in(c)
	var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.GOOD if ready else UITheme.BORDER, 12)
	var v := UITheme.vbox(5)
	card.add_child(v)
	_header(v, t, int(c["level"]))
	var objs: Array = lv.get("objectives", [])
	for i in objs.size():
		var done := ContractManager.objective_done(c, i)
		v.add_child(UITheme.label(("✓ " if done else "○ ") + ContractManager.objective_text(c, i), 15, UITheme.GOOD if done else UITheme.TEXT, true))
	var ch: Dictionary = lv.get("challenge", {})
	if not ch.is_empty():
		var cs := ContractManager.challenge_status(c)
		var txt := String(ch.get("label", ""))
		if String(ch.get("type", "")) == "deadline":
			var left := int(ch.get("days", 1)) - (GameState.day() - int(c["day"]))
			txt += " (%s)" % ("%d day%s left" % [left, "" if left == 1 else "s"] if left >= 0 else "missed")
		v.add_child(UITheme.label(("Bonus on track: " if cs == "ok" else "Bonus lost: ") + txt, 14, UITheme.YELLOW if cs == "ok" else UITheme.DIM, true))
	var row := UITheme.hbox(8)
	v.add_child(row)
	var tb := UITheme.button("Hand in", func():
		var got := ContractManager.turn_in(String(c["id"]))
		if got.is_empty():
			status_label.text = "Not finished yet."
		else:
			var names: Array = []
			for k in got["items"].keys():
				if k == "_credit":
					names.append("%d trade credit" % int(got["items"][k]))
				else:
					names.append("%d x %s" % [int(got["items"][k]), Data.item_name(String(k))])
			status_label.text = "Contract complete%s. You received %s." % [" with the bonus" if got["bonus"] else "", ", ".join(names) if not names.is_empty() else "their thanks"]
		_rebuild(), 0, ready)
	tb.disabled = not ready
	row.add_child(tb)
	row.add_child(UITheme.button("Drop", func():
		ContractManager.abandon(String(c["id"]))
		status_label.text = "Contract dropped."
		_rebuild(), 120))
	return card
