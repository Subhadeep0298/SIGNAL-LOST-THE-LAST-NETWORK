## Root of the in-game UI: HUD, modal panels, dialogue, fades and cards.
class_name GameUI
extends CanvasLayer

signal pause_action(name: String)
signal return_to_workshop

const PANELS := {
	"inventory": "res://scripts/ui/inventory_panel.gd",
	"missions": "res://scripts/ui/inventory_panel.gd",
	"bench": "res://scripts/ui/bench_panel.gd",
	"radio": "res://scripts/ui/radio_panel.gd",
	"network": "res://scripts/ui/network_panel.gd",
	"power": "res://scripts/ui/power_panel.gd",
	"research": "res://scripts/ui/research_panel.gd",
	"storage": "res://scripts/ui/storage_panel.gd",
	"container": "res://scripts/ui/container_panel.gd",
	"wardrobe": "res://scripts/ui/wardrobe_panel.gd",
	"settings": "res://scripts/ui/settings_panel.gd",
	"save_slots": "res://scripts/ui/save_slots_panel.gd",
	"pause": "res://scripts/ui/pause_panel.gd",
	"workshop_menu": "res://scripts/ui/workshop_menu_panel.gd",
}

var root: Control
var hud: HUD
var panel_layer: Control
var dialogue: DialogueBox
var fade: ColorRect
var current_panel: Control
var perf_overlay: PerfOverlay

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	add_child(root)
	hud = HUD.new()
	root.add_child(hud)
	panel_layer = Control.new()
	panel_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel_layer)
	dialogue = DialogueBox.new()
	root.add_child(dialogue)
	# Inside the HUD so it respects the safe area; left side under the vitals.
	perf_overlay = PerfOverlay.new()
	hud.add_child(perf_overlay)
	HUD.place(perf_overlay, Vector2(0, 0), Vector2(2, 182))
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	hud.menu_requested.connect(func(p): open_panel(p, {"tab": p} if p == "missions" else {}))
	UIManager.register(self)

func _exit_tree() -> void:
	UIManager.unregister(self)

func is_blocking() -> bool:
	return is_instance_valid(current_panel) or panel_layer.get_child_count() > 0

func open_panel(name: String, args: Dictionary = {}) -> void:
	close_panels()
	var path: String = PANELS.get(name, "")
	if path == "":
		return
	var p: GamePanel = load(path).new()
	p.args = args
	if name == "missions":
		p.args["tab"] = "missions"
	if name == "workshop_menu":
		p.args["outside"] = hud.player != null and hud.player.is_outside()
	panel_layer.add_child(p)
	current_panel = p
	if p.has_signal("action"):
		p.action.connect(_on_pause_action)
	if p.has_signal("station_requested"):
		p.station_requested.connect(func(n, a): open_panel(n, a))
		p.return_requested.connect(func(): return_to_workshop.emit())
	if p.has_signal("slot_chosen"):
		p.slot_chosen.connect(func(slot, _n): pause_action.emit("load:" + slot))
	if hud.player:
		hud.player.joystick_vector = Vector2.ZERO

func close_panels() -> void:
	for c in panel_layer.get_children():
		c.queue_free()
		panel_layer.remove_child(c)
	current_panel = null

func _on_pause_action(a: String) -> void:
	match a:
		"resume":
			close_panels()
		"save":
			open_panel("save_slots", {"mode": "save"})
		"load":
			open_panel("save_slots", {"mode": "load"})
		"settings":
			open_panel("settings")
		_:
			pause_action.emit(a)

func fade_to(alpha: float, t := 0.4) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, t)
	return tw

func show_chapter_card(title: String, subtitle: String, body: String) -> ChapterCard:
	var c := ChapterCard.new()
	root.add_child(c)
	c.show_card(title, subtitle, body)
	return c
