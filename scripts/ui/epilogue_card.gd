## The epilogue: one page at a time, built from what the player did.
class_name EpilogueCard
extends ChapterCard

var pages: Array = []
var page := 0
var _t: Label
var _b: Label
var _n: Label
var _btn: Button

func play(list: Array) -> void:
	pages = list
	show_card("", "LAST TRANSMISSION", "")
	# Reuse the card's own labels: subtitle, title, body.
	var labels := find_children("*", "Label", true, false)
	_n = labels[0]
	_t = labels[1]
	_t.add_theme_font_size_override("font_size", 42)
	_b = labels[2]
	_btn = find_children("*", "Button", true, false)[0]
	_show()

func _show() -> void:
	if pages.is_empty():
		return
	_n.text = "EPILOGUE  ·  %d of %d" % [page + 1, pages.size()]
	_t.text = String(pages[page]["title"])
	_b.text = String(pages[page]["body"])
	_btn.text = "The end" if page == pages.size() - 1 else "Continue"

## Continue turns the page; the last page closes the card.
func _finish() -> void:
	if page < pages.size() - 1:
		page += 1
		AudioManager.play_sfx("ui_click", -8.0)
		_show()
		return
	super._finish()
