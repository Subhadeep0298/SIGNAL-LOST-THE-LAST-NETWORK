## Entry point: switches between the main menu and the game.
extends Node

var current: Node

func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	show_menu()

## Tests set this false to observe the back button without quitting.
var allow_quit := true
signal quit_requested

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if GameState.in_game:
			SaveManager.save_game("auto")
		_quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not (current is Game):
		# Android back on the main menu: close an open panel, else leave.
		# (In game, Game handles back: pause menu / close panel.)
		var menu := current.get_child(0) if current and current.get_child_count() > 0 else null
		if menu and menu.has_method("handle_back") and menu.handle_back():
			return
		_quit()

func _quit() -> void:
	quit_requested.emit()
	if allow_quit:
		get_tree().quit()

func _swap(n: Node) -> void:
	get_tree().paused = false
	AudioManager.set_ducked(false)
	if current:
		# Remove now, not at the end of the frame: the old Game's _exit_tree
		# clears GameState.in_game and must run before the new Game's _ready
		# (loading from the pause menu used to leave in_game false, which
		# stopped the clock and autosaves).
		remove_child(current)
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
