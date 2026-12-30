## Root of the in-game UI: HUD, modal panels, dialogue, fades and cards.
class_name GameUI
extends CanvasLayer

signal pause_action(name: String)
signal return_to_workshop
signal travel_requested(id: String)

const PANELS := {
	"inventory": "res://scripts/ui/inventory_panel.gd",
	"crew": "res://scripts/ui/crew_panel.gd",
	"transmission": "res://scripts/ui/transmission_panel.gd",
	"missions": "res://scripts/ui/inventory_panel.gd",
	"bench": "res://scripts/ui/bench_panel.gd",
	"radio": "res://scripts/ui/radio_panel.gd",
	"network": "res://scripts/ui/network_panel.gd",
	"power": "res://scripts/ui/power_panel.gd",
	"research": "res://scripts/ui/research_panel.gd",
	"storage": "res://scripts/ui/storage_panel.gd",
	"container": "res://scripts/ui/container_panel.gd",
	"trade": "res://scripts/ui/trade_panel.gd",
	"travel": "res://scripts/ui/travel_panel.gd",
	"wardrobe": "res://scripts/ui/wardrobe_panel.gd",
	"settings": "res://scripts/ui/settings_panel.gd",
	"save_slots": "res://scripts/ui/save_slots_panel.gd",
	"pause": "res://scripts/ui/pause_panel.gd",
	"workshop_menu": "res://scripts/ui/workshop_menu_panel.gd",
	"labs": "res://scripts/ui/lab_panel.gd",
	"contracts": "res://scripts/ui/contract_panel.gd",
	"scanner": "res://scripts/ui/scanner_panel.gd",
	"netops": "res://scripts/ui/net_panel.gd",
	"restore": "res://scripts/ui/restoration_panel.gd",
	"lantern": "res://scripts/ui/lantern_panel.gd",
	"dish": "res://scripts/ui/dish_panel.gd",
	"hf": "res://scripts/ui/hf_panel.gd",
	"bus": "res://scripts/ui/bus_panel.gd",
	"evidence": "res://scripts/ui/evidence_panel.gd",
}

var root: Control
var hud: HUD
var panel_layer: Control
var dialogue: DialogueBox
var fade: ColorRect
var current_panel: Control

## Key that toggles the open panel closed again (I/Tab for the bag, M for the map).
const TOGGLE_ACTIONS := {"inventory": "inventory", "missions": "inventory", "network": "map"}

func _ready() -> void:
	layer = 10
	# The UI keeps running while the game is paused (pause menu, settings, saves).
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	hud.menu_requested.connect(func(p): open_panel(p, {"tab": p} if p == "missions" else {}))
	UIManager.register(self)

func _exit_tree() -> void:
	UIManager.unregister(self)
	_set_paused(false)

## Only the pause menu (and the screens opened from it) freeze the world:
## survival stats, the clock, weather and autosave all stop while it is open.
func _set_paused(on: bool) -> void:
	if not is_inside_tree():
		return
	if get_tree().paused != on:
		get_tree().paused = on
		AudioManager.set_ducked(on)

func is_blocking() -> bool:
	if is_instance_valid(current_panel) or panel_layer.get_child_count() > 0:
		return true
	# A chapter card covers the screen: no walking or interacting behind it.
	for c in root.get_children():
		if c is ChapterCard:
			return true
	return false

func open_panel(name: String, args: Dictionary = {}) -> void:
	var from_pause: bool = is_instance_valid(current_panel) and current_panel.get_meta("panel_name", "") == "pause" \
		and name in ["save_slots", "settings"]
	close_panels()
	if name == "epilogue":
		show_epilogue()
		return
	var path: String = PANELS.get(name, "")
	if path == "":
		return
	var p: GamePanel = load(path).new()
	p.args = args
	if name == "missions":
		p.args["tab"] = "missions"
	if name == "workshop_menu":
		p.args["outside"] = hud.player != null and hud.player.is_outside()
	p.toggle_action = TOGGLE_ACTIONS.get(name, "")
	p.set_meta("panel_name", name)
	panel_layer.add_child(p)
	current_panel = p
	p.closed.connect(func():
		if current_panel == p:
			current_panel = null
			_set_paused(false)
			# Settings / saves opened from the pause menu go back to it.
			if from_pause:
				open_panel.call_deferred("pause"))
	_set_paused(name == "pause" or from_pause)
	if p.has_signal("action"):
		p.action.connect(_on_pause_action)
	if p.has_signal("station_requested"):
		p.station_requested.connect(func(n, a): open_panel(n, a))
		p.return_requested.connect(func(): return_to_workshop.emit())
	if p.has_signal("travel_requested"):
		p.travel_requested.connect(func(id): travel_requested.emit(id))
	if p.has_signal("slot_chosen"):
		p.slot_chosen.connect(func(slot, _n): pause_action.emit("load:" + slot))
	if hud.player:
		hud.player.joystick_vector = Vector2.ZERO
	# The panel swallows the finger-up event, so let go of the stick now or it
	# stays "held" and ignores the next touch.
	if hud.joystick:
		hud.joystick._release()

func close_panels() -> void:
	for c in panel_layer.get_children():
		c.queue_free()
		panel_layer.remove_child(c)
	current_panel = null
	_set_paused(false)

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

func show_epilogue() -> EpilogueCard:
	var c := EpilogueCard.new()
	root.add_child(c)
	c.play(Saga.epilogue())
	return c

func show_chapter_card(title: String, subtitle: String, body: String) -> ChapterCard:
	var c := ChapterCard.new()
	root.add_child(c)
	c.show_card(title, subtitle, body)
	return c
