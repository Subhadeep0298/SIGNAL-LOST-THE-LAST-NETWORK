## Pause menu.
extends GamePanel

signal action(name: String)

func _ready() -> void:
	setup("Paused", GameState.clock_string() + "  ·  autosave every %d min" % int(Settings.autosave_minutes))
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(center)
	var v := UITheme.vbox(12)
	v.custom_minimum_size = Vector2(380, 0)
	center.add_child(v)
	for a in [["Resume", "resume"], ["Save game", "save"], ["Load game", "load"], ["Settings", "settings"], ["Quit to main menu", "main_menu"]]:
		var b := UITheme.button(a[0], func(): action.emit(a[1]), 0, a[1] == "resume")
		b.custom_minimum_size.y = 64
		v.add_child(b)
