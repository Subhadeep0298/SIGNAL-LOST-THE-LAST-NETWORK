## Plays conversations (DialogueData). The UI listens and calls advance()/choose().
extends Node

signal line_shown(line: Dictionary, dialogue: DialogueData)
signal finished(dialogue_id: String)

var current: DialogueData
var index: int = 0
var _queue: Array = []

func is_active() -> bool:
	return current != null

func start(id: String) -> void:
	var d: DialogueData = Data.dialogue(id)
	if d == null:
		push_warning("Unknown dialogue %s" % id)
		return
	if current != null:
		if current.id != id and not _queue.has(id):
			_queue.append(id)
		return
	current = d
	index = -1
	EventBus.dialogue_started.emit(id)
	advance()

func current_line() -> Dictionary:
	if current == null or index < 0 or index >= current.lines.size():
		return {}
	return current.lines[index]

func advance() -> void:
	if current == null:
		return
	var line := current_line()
	if line.has("choices") and not line.get("_chosen", false):
		return  # waiting on a choice
	index += 1
	if index >= current.lines.size():
		_finish()
		return
	var next: Dictionary = current.lines[index]
	_apply_line_effects(next)
	line_shown.emit(next, current)

func choose(choice_index: int) -> void:
	var line := current_line()
	var choices: Array = line.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return
	var c: Dictionary = choices[choice_index]
	if c.has("trust"):
		GameState.change_trust(c.get("who", "mara"), int(c["trust"]))
	if c.has("flag"):
		GameState.set_flag(c["flag"])
	# Insert the player's chosen reply and an optional response.
	var inserts: Array = []
	inserts.append({"speaker": "player", "text": c["text"]})
	if c.has("reply"):
		inserts.append({"speaker": c.get("reply_speaker", line.get("speaker", "")), "text": c["reply"]})
	var lines := current.lines.duplicate(true)
	lines[index]["_chosen"] = true
	for i in inserts.size():
		lines.insert(index + 1 + i, inserts[i])
	var copy := current.duplicate()
	copy.lines = lines
	current = copy
	advance()

func _apply_line_effects(line: Dictionary) -> void:
	if line.has("flag"):
		GameState.set_flag(line["flag"])
	if line.has("journal"):
		var j: Dictionary = line["journal"]
		GameState.add_journal(j["id"], j["title"], j["body"], j.get("kind", "note"))
	if line.has("sfx"):
		AudioManager.play_sfx(line["sfx"])

func _finish() -> void:
	var id := String(current.id)
	current = null
	index = 0
	finished.emit(id)
	EventBus.dialogue_finished.emit(id)
	GameState.set_flag("dlg_" + id)
	if not _queue.is_empty():
		start(_queue.pop_front())

func skip_all() -> void:
	# Fast-forward: apply effects of remaining lines (used by tests).
	while current != null:
		var line := current_line()
		if line.has("choices") and not line.get("_chosen", false):
			choose(0)
		else:
			advance()

func reset() -> void:
	current = null
	_queue.clear()
