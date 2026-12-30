## Workshop shortcut: jump to any station's screen while inside, or
## head back to the workshop from the street.
extends GamePanel

signal station_requested(panel: String, args: Dictionary)
signal return_requested

func _ready() -> void:
	setup("Workshop", "Quick access to your stations")
	var outside: bool = args.get("outside", false)
	var v := UITheme.vbox(10)
	content.add_child(v)
	if outside:
		v.add_child(UITheme.label("You're out on the street. Stations can only be used inside.", 19, UITheme.DIM, true))
		var row := UITheme.hbox(10)
		v.add_child(row)
		row.add_child(UITheme.button("Return to the workshop", func():
			return_requested.emit()
			close_panel(), 0, true))
		row.add_child(UITheme.button("City travel map", func():
			close_panel()
			station_requested.emit("travel", {}), 0))
	var extra := GridContainer.new()
	extra.columns = 2
	extra.add_theme_constant_override("h_separation", 10)
	extra.add_theme_constant_override("v_separation", 10)
	if RfManager.has_scanner():
		var fs := UITheme.button("Field scanner and direction finder", func():
			close_panel()
			station_requested.emit("scanner", {}), 0, true)
		fs.custom_minimum_size.y = 64
		fs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.add_child(fs)
	if NetworkManager.tower_repaired():
		var nb := UITheme.button("Network operations", func():
			close_panel()
			station_requested.emit("netops", {}), 0, true)
		nb.custom_minimum_size.y = 64
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.add_child(nb)
	if GameState.has_flag("power_line_repaired") or Restoration.done_count() > 0:
		var rb := UITheme.button("City restoration", func():
			close_panel()
			station_requested.emit("restore", {}), 0, true)
		rb.custom_minimum_size.y = 64
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.add_child(rb)
	if GameState.has_flag("chapter1_complete"):
		var tb := UITheme.button("The 104.3 transmission" if not Story.available() else "The 104.3 transmission (Chapter 2)", func():
			close_panel()
			station_requested.emit("transmission", {}), 0, Story.available() or Story.current_mission() != "")
		tb.custom_minimum_size.y = 64
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.add_child(tb)
	if Story.complete():
		var n := Saga.available()
		var lb := UITheme.button("The Lantern file" + (" (Chapter %d)" % n if n > 0 else ""), func():
			close_panel()
			station_requested.emit("lantern", {}), 0, n > 0 or Saga.current() > 0)
		lb.custom_minimum_size.y = 64
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.add_child(lb)
	if Saga.has_hf():
		var hb := UITheme.button("Short wave set", func():
			close_panel()
			station_requested.emit("hf", {}), 0)
		hb.custom_minimum_size.y = 64
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extra.add_child(hb)
	if extra.get_child_count() > 0:
		v.add_child(extra)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var stations := [
		["Electronics bench", "bench", {}], ["Communication lab", "radio", {}], ["Network console", "network", {"console": true}],
		["Power station", "power", {}], ["Research station", "research", {}], ["Component storage", "storage", {}],
	]
	if WorkshopManager.labs_unlocked():
		stations.append(["Lab annex", "labs", {}])
	if ContractManager.board_unlocked():
		stations.append(["Contract board", "contracts", {}])
	stations.append(["Crew and skills", "crew", {}])
	for s in stations:
		var b := UITheme.button(s[0], func():
			close_panel()
			station_requested.emit(s[1], s[2]), 300)
		b.custom_minimum_size.y = 80
		b.disabled = outside
		grid.add_child(b)
