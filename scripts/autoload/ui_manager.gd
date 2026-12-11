## Thin registry between gameplay and the in-game UI layer.
extends Node

var game_ui: Node = null   # GameUI instance while in-game

func register(ui: Node) -> void:
	game_ui = ui

func unregister(ui: Node) -> void:
	if game_ui == ui:
		game_ui = null

func open(panel: String, args: Dictionary = {}) -> void:
	if game_ui:
		game_ui.open_panel(panel, args)

func close_all() -> void:
	if game_ui:
		game_ui.close_panels()

func is_blocking() -> bool:
	return game_ui != null and game_ui.is_blocking()

func toast(text: String, kind := "info") -> void:
	EventBus.toast.emit(text, kind)
