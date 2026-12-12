## Entry point: switches between the main menu and the game.
extends Node

var current: Node

func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	show_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if GameState.in_game:
			SaveManager.save_game("auto")
		get_tree().quit()

func _swap(n: Node) -> void:
	get_tree().paused = false
	AudioManager.set_ducked(false)
	if current:
		current.queue_free()
	current = n
	add_child(n)

func show_menu() -> void:
	DialogueManager.reset()
	var m: Control = load("res://scripts/ui/main_menu.gd").new()
	m.new_game_requested.connect(start_new)
	m.load_requested.connect(load_slot)
	_swap(_wrap_ui(m))

func _wrap_ui(c: Control) -> CanvasLayer:
	var layer := CanvasLayer.new()
	c.theme = UITheme.get_theme()
	layer.add_child(c)
	return layer

func start_new(slot: String, player_name: String) -> void:
	SaveManager.reset_all_for_new_game(player_name)
	LootTables.init_world_state()
	SaveManager.current_slot = slot if slot != "auto" else "1"
	_start_game(true)

func load_slot(slot: String) -> void:
	SaveManager.reset_all_for_new_game("Kai")
	if SaveManager.load_game(slot):
		_start_game(false)
	else:
		show_menu()

func _start_game(is_new: bool) -> void:
	var g := Game.new()
	g.new_game = is_new
	g.exit_to_menu.connect(func(): call_deferred("show_menu"))
	g.reload_requested.connect(func(s): call_deferred("load_slot", s))
	_swap(g)
