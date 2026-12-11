## Locker: cosmetic customisation (jacket, scarf, beanie). Purely visual.
extends GamePanel

var body: VBoxContainer

func _ready() -> void:
	setup("Locker", "Cosmetic only. No gameplay advantage")
	body = UITheme.vbox(12)
	content.add_child(body)
	_refresh()

func _refresh() -> void:
	UITheme.clear(body)
	body.add_child(UITheme.label("JACKET", 15, UITheme.DIM))
	var jr := UITheme.hbox(8)
	body.add_child(jr)
	for i in PlayerModel.JACKET_COLORS.size():
		var b := UITheme.button(PlayerModel.JACKET_NAMES[i], func(): _set_cosmetic("jacket", i), 150)
		b.toggle_mode = true
		b.button_pressed = int(GameState.cosmetics.get("jacket", 0)) == i
		b.add_theme_color_override("font_color", PlayerModel.JACKET_COLORS[i].lightened(0.3))
		jr.add_child(b)
	body.add_child(UITheme.label("SCARF", 15, UITheme.DIM))
	var sr := UITheme.hbox(8)
	body.add_child(sr)
	for i in PlayerModel.SCARF_COLORS.size():
		var b := UITheme.button(["Wool", "Cyan knit", "Mustard"][i], func(): _set_cosmetic("scarf", i), 150)
		b.toggle_mode = true
		b.button_pressed = int(GameState.cosmetics.get("scarf", 0)) == i
		sr.add_child(b)
	body.add_child(UITheme.label("HEADWEAR", 15, UITheme.DIM))
	var bb := UITheme.button("Beanie: %s" % ("ON" if GameState.cosmetics.get("beanie", true) else "OFF"), func(): _set_cosmetic("beanie", not bool(GameState.cosmetics.get("beanie", true))), 200)
	body.add_child(bb)

func _set_cosmetic(key: String, v: Variant) -> void:
	GameState.cosmetics[key] = v
	EventBus.cosmetics_changed.emit()
	_refresh()
