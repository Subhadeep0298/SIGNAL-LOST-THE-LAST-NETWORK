## Battery & power station: solar input, main breaker, circuit loads.
extends GamePanel

var bat_bar: ProgressBar
var bat_label: Label
var solar_label: Label
var load_label: Label
var net_label: Label
var controls: VBoxContainer
var _t := 0.0

func _ready() -> void:
	setup("Power Station", "Battery bank · solar charge controller · DC distribution")
	var h := UITheme.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	var left := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 18)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	var lv := UITheme.vbox(10)
	left.add_child(lv)
	lv.add_child(UITheme.label("BATTERY BANK", 14, UITheme.DIM))
	bat_label = UITheme.label("", 40, UITheme.GOOD)
	lv.add_child(bat_label)
	bat_bar = UITheme.bar(UITheme.GOOD, 0, 28)
	lv.add_child(bat_bar)
	solar_label = UITheme.label("", 19, UITheme.YELLOW, true)
	lv.add_child(solar_label)
	load_label = UITheme.label("", 19, UITheme.ORANGE, true)
	lv.add_child(load_label)
	net_label = UITheme.label("", 19, UITheme.TEXT, true)
	lv.add_child(net_label)
	lv.add_child(UITheme.label("Solar output depends on daylight and weather. Every watt you switch off makes the battery last longer.", 15, UITheme.DIM, true))
	var right := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 18)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	controls = UITheme.vbox(10)
	right.add_child(UITheme.scroll(controls))
	EventBus.power_changed.connect(_refresh_controls)
	EventBus.power_tick.connect(_refresh_readouts)
	_refresh_controls()
	_refresh_readouts()

func _switch_row(title: String, desc: String, on: bool, cb: Callable, enabled := true) -> void:
	var row := UITheme.hbox(12)
	var v := UITheme.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UITheme.label(title, 20, UITheme.TEXT))
	v.add_child(UITheme.label(desc, 14, UITheme.DIM, true))
	row.add_child(v)
	var b := UITheme.button("ON" if on else "OFF", cb, 110, on)
	b.disabled = not enabled
	row.add_child(b)
	controls.add_child(row)

func _refresh_controls() -> void:
	if not is_instance_valid(controls):
		return
	UITheme.clear(controls)
	controls.add_child(UITheme.label("SWITCHGEAR", 14, UITheme.DIM))
	_switch_row("Solar array input", "Connect the roof panels to the charge controller.", ResourceManager.solar_connected, func(): ResourceManager.set_solar(not ResourceManager.solar_connected))
	_switch_row("MAIN BREAKER", "Energises the workshop DC bus.", ResourceManager.main_breaker, func(): ResourceManager.set_breaker(not ResourceManager.main_breaker))
	controls.add_child(UITheme.label("CIRCUITS", 14, UITheme.DIM))
	var descs := {
		"lights": "Ceiling lamps (%d W)." % int(ResourceManager.LOADS["lights"]),
		"bench": "Electronics bench: soldering, scope, supply (%d W)." % int(ResourceManager.LOADS["bench"]),
		"comms": "Radio receiver and network console (%d W)." % int(ResourceManager.LOADS["comms"]),
		"tower": "Feed to the cell tower electronics (15 W + 2x TX power).",
		"labs": "Lab annex instruments (%d W)." % int(WorkshopManager.lab_load_watts()),
	}
	var shown := ["lights", "bench", "comms", "tower"]
	if not WorkshopManager.labs.is_empty():
		shown.append("labs")
	for c in shown:
		var enabled: bool = c != "tower" or NetworkManager.tower_repaired()
		var d: String = descs[c] if enabled else "Repair the tower first."
		_switch_row(c.to_upper(), d, bool(ResourceManager.circuits[c]), func(): ResourceManager.set_circuit(c, not ResourceManager.circuits[c]), enabled)
	var bm := ResourceManager.battery_capacity_mult * WorkshopManager.battery_mult()
	var sm := ResourceManager.solar_mult * WorkshopManager.solar_mult()
	if bm > 1.0 or sm > 1.0:
		controls.add_child(UITheme.label("Upgrades: battery x%.2f, solar x%.1f" % [bm, sm], 15, UITheme.CYAN))
	if WorkshopManager.has_equipment("energy_monitor"):
		controls.add_child(UITheme.label("Energy monitor: %s" % ("loads shed until the battery reaches 25%" if WorkshopManager.shed else "watching, sheds loads below 12%"), 15, UITheme.WARN if WorkshopManager.shed else UITheme.GOOD))
	_refresh_readouts()

func _refresh_readouts() -> void:
	var pct := ResourceManager.battery_percent()
	bat_label.text = "%d%%  ·  %d / %d Wh" % [int(pct), int(ResourceManager.battery_wh), int(ResourceManager.battery_capacity())]
	bat_bar.value = pct
	var col := UITheme.GOOD if pct > 40 else (UITheme.WARN if pct > 15 else UITheme.BAD)
	bat_label.add_theme_color_override("font_color", col)
	bat_bar.add_theme_stylebox_override("fill", UITheme.sb(col, Color(0, 0, 0, 0), 6, 0, 0))
	solar_label.text = "Solar input: %d W  (%s, daylight %d%%)" % [int(ResourceManager.solar_watts()), ResourceManager.weather_params()["label"], int(ResourceManager.daylight() * 100)] if ResourceManager.solar_connected else "Solar input: DISCONNECTED"
	load_label.text = "Load: %d W" % int(ResourceManager.load_watts()) if ResourceManager.main_breaker else "Load: 0 W (breaker open)"
	var feed := NpcManager.street_feed_watts()
	if feed > 0.0:
		solar_label.text += "   ·   Street feed: %d W" % int(feed)
	var net := ResourceManager.solar_watts() + feed - ResourceManager.load_watts()
	net_label.text = ("Charging +%d W" % int(net)) if net >= 0 else ("Draining %d W  ·  about %d min left" % [int(-net), int(ResourceManager.battery_wh / maxf(-net, 1.0) * 60.0 * 2.0 / 60.0)])
	net_label.add_theme_color_override("font_color", UITheme.GOOD if net >= 0 else UITheme.WARN)

func _process(delta: float) -> void:
	_t += delta
	if _t > 0.5:
		_t = 0.0
		_refresh_readouts()
