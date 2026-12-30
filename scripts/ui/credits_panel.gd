## Credits.
extends GamePanel

func _ready() -> void:
	setup("Credits", "Signal Lost: The Last Network · version %s" % ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var v := UITheme.vbox(10)
	content.add_child(UITheme.scroll(v))
	for line in [
		["GAME DESIGN, CODE, ART & AUDIO", "Built in Godot 4 with GDScript. Every model, sound and piece of music is generated procedurally at build time, so the install stays tiny."],
		["STORY", "Six chapters, four endings, and a city full of people talking to each other."],
		["TYPE", "Rajdhani by the Indian Type Foundry, used under the SIL Open Font License 1.1 (see assets/fonts)."],
		["SIGNAL PROPAGATION", "Log-distance path loss with height-aware obstacle (knife-edge style) losses, antenna patterns, interference zones and weather. Simplified for gameplay, grounded in real link-budget maths."],
		["MONETISATION PROMISE", "No ads during story moments. No pay-to-win. Future purchases are cosmetic or optional story expansions only."],
		["THANK YOU", "To every radio amateur who ever kept a net alive when everything else went quiet."],
	]:
		v.add_child(UITheme.label(line[0], 16, UITheme.ORANGE))
		v.add_child(UITheme.label(line[1], 18, UITheme.TEXT, true))
