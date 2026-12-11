## Network console: city map with coverage, node inspector, tower
## configuration and link establishment.
extends GamePanel

var map: MapView
var inspector: VBoxContainer
var selected := "tower"
var can_configure := false
var _cov_dirty := true
var _cov_timer := 0.0

func _ready() -> void:
	panel_margin = 14
	can_configure = args.get("console", false) and ResourceManager.circuit_on("comms")
	setup("Network Console" if args.get("console", false) else "City Map", "Coverage = a survivor's handheld radio indoors · tap nodes to inspect")
	var h := UITheme.hbox(12)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)
	var left := UITheme.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.25
	h.add_child(left)
	map = MapView.new()
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.selected = selected
	map.node_selected.connect(func(id):
		selected = id
		_refresh_inspector())
	left.add_child(map)
	# Flow container: the legend wraps to a second row on narrow screens.
	var layers := HFlowContainer.new()
	layers.add_theme_constant_override("h_separation", 8)
	layers.add_theme_constant_override("v_separation", 4)
	left.add_child(layers)
	var cov_btn := CheckButton.new()
	cov_btn.text = "Coverage"
	cov_btn.button_pressed = true
	cov_btn.focus_mode = Control.FOCUS_NONE
	cov_btn.custom_minimum_size.y = UITheme.MIN_TOUCH
	cov_btn.toggled.connect(func(on): map.show_coverage = on)
	layers.add_child(cov_btn)
	var int_btn := CheckButton.new()
	int_btn.text = "Interference"
	int_btn.button_pressed = true
	int_btn.focus_mode = Control.FOCUS_NONE
	int_btn.custom_minimum_size.y = UITheme.MIN_TOUCH
	int_btn.toggled.connect(func(on): map.show_interference = on)
	layers.add_child(int_btn)
	for q in [["Excellent", 20.0], ["Good", 12.0], ["Weak", 6.0], ["Garbled", 0.0]]:
		var sw := ColorRect.new()
		sw.color = SignalSimulator.quality_color(q[1])
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		layers.add_child(sw)
		layers.add_child(UITheme.label(q[0], 15, SignalSimulator.quality_color(q[1])))
	var right := UITheme.card(Color(0.07, 0.1, 0.16), UITheme.BORDER, 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	inspector = UITheme.vbox(8)
	right.add_child(UITheme.scroll(inspector))
	EventBus.network_changed.connect(_on_network_changed)
	_refresh_inspector()

func _process(delta: float) -> void:
	_cov_timer -= delta
	if _cov_dirty and _cov_timer <= 0.0:
		_cov_dirty = false
		_cov_timer = 0.25
		_update_coverage()

func _update_coverage() -> void:
	if not NetworkManager.tower_online():
		# Coverage of the rooftop whip if the tower is down.
		var tx := {"pos": NetworkManager.workshop_pos(), "height": 5.0, "power_w": 0.5, "antenna": {"gain_dbi": 0.0}, "freq_mhz": 98.6}
		map.coverage_tex = ImageTexture.create_from_image(SignalSimulator.coverage_image(tx, 56))
	else:
		map.coverage_tex = ImageTexture.create_from_image(SignalSimulator.coverage_image(NetworkManager.tower_tx(), 56))

var link_box: VBoxContainer
var _cfg_sig := ""

func _config_signature() -> String:
	var c := NetworkManager.tower_config
	return "%s|%s|%s|%s|%s|%s" % [selected, c["antenna"], c["height"], c.get("polarization", "vertical"), NetworkManager.tower_online(), NetworkManager.yagi_mounted()]

func _on_network_changed() -> void:
	_cov_dirty = true
	# Slider drags only refresh the live link numbers, not the controls.
	if _config_signature() == _cfg_sig and is_instance_valid(link_box):
		_refresh_links()
	else:
		_refresh_inspector()

func _refresh_links() -> void:
	UITheme.clear(link_box)
	if NetworkManager.tower_online():
		link_box.add_child(UITheme.label("LINKS", 14, UITheme.DIM))
		if map._known("harbor"):
			_link_block("harbor", link_box)
		else:
			link_box.add_child(UITheme.label("No known settlements yet. Listen on the radio first.", 16, UITheme.DIM, true))

func _refresh_inspector() -> void:
	if not is_instance_valid(inspector):
		return
	_cfg_sig = _config_signature()
	UITheme.clear(inspector)
	link_box = null
	match selected:
		"tower":
			_tower_inspector()
		"workshop":
			_title("WORKSHOP", UITheme.ORANGE)
			_line("Receiver: %s" % ("Homebuilt FM (installed)" if WorkshopManager.has_installed("receiver") else "none installed"))
			_line("Rooftop whip antenna, 5 m, 0 dBi")
			_line("Battery %d%%  ·  solar %d W  ·  load %d W" % [int(ResourceManager.battery_percent()), int(ResourceManager.solar_watts()), int(ResourceManager.load_watts())])
			_line("Feed line to tower: %s" % ("connected" if NetworkManager.tower_repaired() else "tower offline"), UITheme.GOOD if NetworkManager.tower_repaired() else UITheme.DIM)
		_:
			var l: LocationData = Data.location(selected)
			if l == null:
				return
			if not map._known(selected):
				_title("UNKNOWN SIGNAL SOURCE", UITheme.DIM)
				_line("No contact yet. Something may be out here.", UITheme.DIM)
				return
			_title(l.display_name.to_upper(), UITheme.CYAN)
			_line(l.description, UITheme.DIM)
			if l.kind == "settlement" and l.tx_power_w > 0.0:
				_line("Transmits %.1f MHz · %d W · antenna %d m" % [l.frequency_mhz, int(l.tx_power_w), int(l.antenna_height)])
				_link_block(selected)
			elif l.kind == "beacon":
				_line("Automated broadcast %.1f MHz. Receive only." % l.frequency_mhz)

func _title(t: String, c: Color) -> void:
	inspector.add_child(UITheme.label(t, 22, c))

func _line(t: String, c := UITheme.TEXT) -> void:
	inspector.add_child(UITheme.label(t, 16, c, true))

func _tower_inspector() -> void:
	_title("CELL TOWER  (map node)", UITheme.CYAN)
	if not NetworkManager.tower_repaired():
		_line("Status: OFFLINE. The junction box at the base needs repair.", UITheme.BAD)
		return
	var online := NetworkManager.tower_online()
	_line("Status: %s" % ("ONLINE" if online else "REPAIRED, NO POWER (enable TOWER at the power station)"), UITheme.GOOD if online else UITheme.WARN)
	var cfg := NetworkManager.tower_config
	_line("Antenna: %s · %.0f dBi · height %d m · TX %.1f W (draws %d W)" % [NetworkManager.ANTENNAS[cfg["antenna"]]["name"], NetworkManager.ANTENNAS[cfg["antenna"]]["gain_dbi"], int(cfg["height"]), float(cfg["power_w"]), int(15 + float(cfg["power_w"]) * 2.0)])
	if not can_configure:
		_line("Configure the tower from the network console in the workshop (needs COMMS power).", UITheme.DIM)
	else:
		_config_controls()
	link_box = UITheme.vbox(6)
	inspector.add_child(link_box)
	_refresh_links()

func _config_controls() -> void:
	var cfg := NetworkManager.tower_config
	inspector.add_child(UITheme.label("ANTENNA", 14, UITheme.DIM))
	var ant_row := UITheme.hbox(8)
	inspector.add_child(ant_row)
	for a in ["omni", "yagi"]:
		var b := UITheme.button(("Omni 3 dBi" if a == "omni" else "Yagi 9 dBi"), func(): NetworkManager.set_tower_config("antenna", a); _refresh_inspector(), 150)
		b.toggle_mode = true
		b.button_pressed = cfg["antenna"] == a
		if a == "yagi" and not NetworkManager.yagi_mounted():
			b.disabled = true
			b.text = "Yagi (not mounted)"
		ant_row.add_child(b)
	if cfg["antenna"] == "yagi":
		var bl := UITheme.label("BEARING  %d°  (0 = north, 90 = east)" % int(cfg["bearing_deg"]), 14, UITheme.DIM)
		inspector.add_child(bl)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 355
		s.step = 5
		s.value = cfg["bearing_deg"]
		s.custom_minimum_size = Vector2(0, 40)
		s.value_changed.connect(func(v):
			bl.text = "BEARING  %d°  (0 = north, 90 = east)" % int(v)
			NetworkManager.set_tower_config("bearing_deg", v))
		inspector.add_child(s)
	inspector.add_child(UITheme.label("POLARISATION (element orientation; settlements use vertical)", 14, UITheme.DIM, true))
	var pol_row := UITheme.hbox(8)
	inspector.add_child(pol_row)
	for pol in ["vertical", "horizontal"]:
		var pb := UITheme.button(pol.capitalize(), func(): NetworkManager.set_tower_config("polarization", pol); _refresh_inspector(), 140)
		pb.toggle_mode = true
		pb.button_pressed = cfg.get("polarization", "vertical") == pol
		pol_row.add_child(pb)
	inspector.add_child(UITheme.label("MAST HEIGHT (antenna mount)", 14, UITheme.DIM))
	var h_row := UITheme.hbox(8)
	inspector.add_child(h_row)
	for hgt in NetworkManager.MAST_HEIGHTS:
		var hb := UITheme.button("%d m" % int(hgt), func(): NetworkManager.set_tower_config("height", hgt); _refresh_inspector(), 90)
		hb.toggle_mode = true
		hb.button_pressed = is_equal_approx(float(cfg["height"]), hgt)
		h_row.add_child(hb)
	var pl := UITheme.label("TRANSMIT POWER  %.1f W  (+%d W load on the battery)" % [float(cfg["power_w"]), int(float(cfg["power_w"]) * 2.0)], 14, UITheme.DIM)
	inspector.add_child(pl)
	var ps := HSlider.new()
	ps.min_value = 0.5
	ps.max_value = NetworkManager.MAX_TX_W
	ps.step = 0.5
	ps.value = cfg["power_w"]
	ps.custom_minimum_size = Vector2(0, 40)
	ps.value_changed.connect(func(v):
		pl.text = "TRANSMIT POWER  %.1f W  (+%d W load on the battery)" % [v, int(v * 2.0)]
		NetworkManager.set_tower_config("power_w", v))
	inspector.add_child(ps)

func _link_block(loc_id: String, into: Control = null) -> void:
	if into == null:
		into = inspector
	var a := NetworkManager.analyze_link(loc_id)
	if a.is_empty():
		return
	var card := UITheme.card(Color(0.04, 0.06, 0.1), Color(0, 0, 0, 0), 10)
	var v := UITheme.vbox(3)
	card.add_child(v)
	var loc: LocationData = Data.location(loc_id)
	v.add_child(UITheme.label("Tower <-> %s" % loc.display_name, 18, UITheme.CYAN))
	if not NetworkManager.tower_online():
		v.add_child(UITheme.label("Tower offline.", 16, UITheme.BAD))
		into.add_child(card)
		return
	var down: Dictionary = a["down"]
	var up: Dictionary = a["up"]
	v.add_child(UITheme.label("Distance %.2f km  ·  path loss %.0f dB  (obstacles %.0f dB, weather %.1f dB)" % [down["distance"] / 1000.0, down["pl"], down["obstacle_db"], down["weather_db"]], 14, UITheme.DIM, true))
	if not down["blocked_by"].is_empty():
		v.add_child(UITheme.label("Path crosses: %s" % ", ".join(down["blocked_by"]), 14, UITheme.DIM, true))
	v.add_child(UITheme.label("Downlink (they -> you): %.1f dBm, SNR %.1f dB" % [down["pr_dbm"], down["snr"]], 15, SignalSimulator.quality_color(down["snr"])))
	v.add_child(UITheme.label("Uplink (you -> them): %.1f dBm, SNR %.1f dB" % [up["pr_dbm"], up["snr"]], 15, SignalSimulator.quality_color(up["snr"])))
	v.add_child(UITheme.label("Your antenna gain toward them: %.1f dBi" % up["gt"], 14, UITheme.DIM))
	if up["pol_db"] > 0.05:
		v.add_child(UITheme.label("Polarisation mismatch: -%.1f dB (their antenna is vertical)" % up["pol_db"], 14, UITheme.WARN, true))
	var weak: Dictionary = down if down["snr"] <= up["snr"] else up
	v.add_child(UITheme.label("Multipath: %s · below %.0f dB about %.1f%% of the time" % [weak["fading"], NetworkManager.LINK_SNR_THRESHOLD, a["outage"] * 100.0], 14, UITheme.DIM, true))
	if weak["interference_db"] > 0.5:
		v.add_child(UITheme.label("Local interference at the receiver: +%.1f dB noise" % weak["interference_db"], 14, UITheme.DIM, true))
	var snr: float = a["snr"]
	var status := "LINK ESTABLISHED" if a["established"] else ("Link viable. Ready to connect." if a["viable"] else "Link margin too low: need %.0f dB on both directions." % NetworkManager.LINK_SNR_THRESHOLD)
	v.add_child(UITheme.label(status, 17, UITheme.GOOD if a["viable"] or a["established"] else UITheme.WARN, true))
	if not a["established"] and can_configure:
		var btn := UITheme.button("ESTABLISH LINK", func():
			var r := NetworkManager.establish_link(loc_id)
			if r["ok"]:
				EventBus.toast.emit("Link established with %s!" % loc.display_name, "mission")
			else:
				EventBus.toast.emit(r["reason"], "warning")
				AudioManager.play_sfx("beep_err")
			_refresh_inspector(), 0, true)
		v.add_child(btn)
		if not a["viable"]:
			v.add_child(UITheme.label(_advice(a), 14, UITheme.YELLOW, true))
	into.add_child(card)

func _advice(a: Dictionary) -> String:
	var cfg := NetworkManager.tower_config
	var tips: Array = []
	if cfg["antenna"] == "omni":
		tips.append("An omni antenna wastes power in every direction; a directional antenna adds gain toward the target.")
	elif absf(float(a["up"]["gt"]) - 9.0) > 2.0:
		tips.append("The Yagi isn't pointed at the target (gain toward them is only %.1f dBi)." % a["up"]["gt"])
	if float(cfg["height"]) < 25.0:
		tips.append("Raising the antenna clears more buildings and the ridge.")
	if float(cfg["power_w"]) < NetworkManager.MAX_TX_W and a["up"]["snr"] < a["down"]["snr"]:
		tips.append("The uplink is the weak side: more transmit power helps (costs battery).")
	if cfg.get("polarization", "vertical") != "vertical":
		tips.append("Harbor's antenna is vertical: a horizontal element loses up to 20 dB.")
	if ResourceManager.weather == "storm":
		tips.append("The storm adds loss and noise; it will pass.")
	return "Tip: " + " ".join(tips)
