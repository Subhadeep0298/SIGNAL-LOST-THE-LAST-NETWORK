## City restoration: what you can put back into service, what it needs and
## what it changes, plus today's conditions (time of day and weather).
extends GamePanel

var list: VBoxContainer
var status_label: Label
var cond_label: Label

func _ready() -> void:
	panel_margin = 16
	setup("City Restoration", "Put the city back together, one piece at a time")
	cond_label = UITheme.label("", 16, UITheme.CYAN, true)
	content.add_child(cond_label)
	status_label = UITheme.label("", 16, UITheme.YELLOW, true)
	content.add_child(status_label)
	list = UITheme.vbox(10)
	var sc := UITheme.scroll(list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sc)
	EventBus.flag_set.connect(func(_f): _rebuild())
	EventBus.inventory_changed.connect(_rebuild)
	EventBus.weather_changed.connect(func(_w): _rebuild())
	_rebuild()

func _rebuild() -> void:
	if not is_instance_valid(list):
		return
	cond_label.text = conditions_text()
	UITheme.clear(list)
	list.add_child(UITheme.label("Restored: %d of %d" % [Restoration.done_count(), Restoration.ORDER.size()], 17, UITheme.ORANGE))
	var focus := String(args.get("project", ""))
	var order: Array = Restoration.ORDER.duplicate()
	if focus != "" and order.has(focus):
		order.erase(focus)
		order.push_front(focus)
	for id in order:
		list.add_child(_card(String(id)))

## Today's conditions and what they change, in plain words.
static func conditions_text() -> String:
	var h := ResourceManager.hour()
	var phase := World.phase_at(h)
	var phase_name: String = {"night": "Night", "sunrise": "Sunrise", "day": "Daytime", "sunset": "Sunset"}[phase]
	var lines: Array = ["%s, %s." % [phase_name, String(ResourceManager.weather_params()["label"]).to_lower()]]
	if ResourceManager.mast_work_blocker() != "":
		lines.append("Too windy for mast work: relays and repeaters can't be built or have their antennas or panels fitted.")
	if Travel.fog_mult() > 1.0:
		lines.append("Fog: walking between districts takes longer.")
	if Travel.night_mult() > 1.0:
		lines.append("Dark streets: walking at night costs more energy until your street lights work.")
	if float(ResourceManager.weather_params()["rain"]) > 0.0:
		lines.append("Rain wears outdoor radio equipment faster.")
	if float(ResourceManager.weather_params()["noise_db"]) >= 3.0:
		lines.append("The storm adds static to every radio band.")
	return "\n".join(lines)

func _card(id: String) -> Control:
	var p := Restoration.project(id)
	var done := Restoration.is_done(id)
	var card := UITheme.card(UITheme.PANEL_LIGHT, UITheme.GOOD if done else UITheme.BORDER, 12)
	var v := UITheme.vbox(5)
	card.add_child(v)
	var h := UITheme.hbox(8)
	v.add_child(h)
	h.add_child(UITheme.label(String(p["name"]), 19, UITheme.TEXT))
	h.add_child(UITheme.spacer())
	var state := "Done" if done else ("Ready to start" if Restoration.available(id) else "Not yet")
	h.add_child(UITheme.label(state, 15, UITheme.GOOD if done else (UITheme.YELLOW if Restoration.available(id) else UITheme.DIM)))
	v.add_child(UITheme.label("Where: " + Restoration.place_name(id), 15, UITheme.CYAN))
	if done:
		v.add_child(UITheme.label(String(p["benefit"]), 15, UITheme.GOOD, true))
		if id == "shelter" and Restoration.pantry_ready():
			v.add_child(UITheme.label("The pantry has today's share waiting at the shelter door.", 15, UITheme.YELLOW, true))
		return card
	v.add_child(UITheme.label(String(p["about"]), 15, UITheme.DIM, true))
	v.add_child(UITheme.label("Gives: " + String(p["benefit"]), 15, UITheme.TEXT, true))
	var cost: Dictionary = p["cost"]
	var parts: Array = []
	for item in cost.keys():
		var have := InventoryManager.total_count(String(item))
		parts.append("%s %d/%d" % [Data.item_name(String(item)), have, int(cost[item])])
	v.add_child(UITheme.label("Needs: " + ", ".join(parts), 15, UITheme.GOOD if InventoryManager.has_all(cost) else UITheme.BAD, true))
	var why := Restoration.blocker(id)
	if why != "":
		v.add_child(UITheme.label(why, 15, UITheme.YELLOW, true))
	var b := UITheme.button("Restore", func():
		var r := Restoration.restore(id)
		if not r["ok"]:
			status_label.text = String(r["reason"])
		else:
			status_label.text = String(p["done_text"])
		_rebuild(), 0, true)
	b.custom_minimum_size.y = 52
	b.disabled = why != ""
	v.add_child(b)
	return card
