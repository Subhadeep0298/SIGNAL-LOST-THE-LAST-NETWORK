## Plays conversations (DialogueData). The UI listens and calls advance()/choose().
##
## Line keys (all optional except text):
##   speaker, text, flag, sfx, journal          (original keys, unchanged)
##   label: "name"          jump target
##   goto: "name"           after this line, continue at that label
##   end: true              the conversation ends after this line
##   if: {condition}        the line is skipped unless the condition holds (see Cond)
##   actions: ["verb:arg"]  run when the line is shown (see _run_action)
##   choices: [{text, reply?, reply_speaker?, trust?, who?, flag?,
##              if?, show_locked?, actions?, goto?, end?}]
## A line with only label/goto/if/actions and no words is not shown.
extends Node

signal line_shown(line: Dictionary, dialogue: DialogueData)
signal finished(dialogue_id: String)
## The conversation was dropped without finishing (a new game or a load).
signal cleared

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
	start_data(d)

## Starts a dialogue built at runtime (notes read in the world). If another
## conversation is running, it is dropped rather than queued.
func start_data(d: DialogueData) -> void:
	var id := String(d.id)
	if current != null:
		if current.id != id and not _queue.has(id) and Data.dialogue(id) != null:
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

func _label_index(label: String) -> int:
	for i in current.lines.size():
		if String(current.lines[i].get("label", "")) == label:
			return i
	push_warning("Dialogue %s has no label %s" % [current.id, label])
	return current.lines.size()

## Control lines are never shown. A line with no words and no choices is
## one too, so it can never appear as an empty box.
func _is_hidden(l: Dictionary) -> bool:
	if l.has("choices"):
		return false
	return String(l.get("text", "")).strip_edges() == ""

func advance() -> void:
	if current == null:
		return
	var line := current_line()
	if line.has("choices") and not line.get("_chosen", false):
		return  # waiting on a choice
	if index >= 0 and line.get("end", false):
		_finish()
		return
	if index >= 0 and line.has("goto"):
		index = _label_index(String(line["goto"]))
	else:
		index += 1
	# Skip lines whose condition fails and invisible control lines.
	var guard := 0
	while index < current.lines.size() and guard < 256:
		guard += 1
		var l: Dictionary = current.lines[index]
		if l.has("if") and not Cond.check(l["if"]):
			index += 1
			continue
		if _is_hidden(l):
			_apply_line_effects(l)
			if l.get("end", false):
				_finish()
				return
			index = _label_index(String(l["goto"])) if l.has("goto") else index + 1
			continue
		if l.has("choices") and not _has_open_choice(l):
			index += 1
			continue
		break
	if index >= current.lines.size():
		_finish()
		return
	var next: Dictionary = current.lines[index]
	# Coming back to a hub of choices: ask again.
	if next.has("_chosen"):
		next.erase("_chosen")
	_apply_line_effects(next)
	line_shown.emit(next, current)

## Choices the player can see on a line: [{index, choice, locked, why}].
## A choice whose condition fails is hidden, or shown locked with the reason
## when it has show_locked.
func visible_choices(line: Dictionary = {}) -> Array:
	if line.is_empty():
		line = current_line()
	var out: Array = []
	var choices: Array = line.get("choices", [])
	for i in choices.size():
		var c: Dictionary = choices[i]
		var ok := Cond.check(c.get("if"))
		if ok or c.get("show_locked", false):
			out.append({"index": i, "choice": c, "locked": not ok, "why": "" if ok else Cond.describe(c.get("if"))})
	return out

func _has_open_choice(line: Dictionary) -> bool:
	for v in visible_choices(line):
		if not v["locked"]:
			return true
	return false

## Picks the n-th visible choice. Locked choices do nothing.
func choose(choice_index: int) -> void:
	var line := current_line()
	var vis := visible_choices(line)
	if choice_index < 0 or choice_index >= vis.size() or vis[choice_index]["locked"]:
		return
	var c: Dictionary = vis[choice_index]["choice"]
	if c.has("trust"):
		GameState.change_trust(c.get("who", line.get("speaker", "mara")), int(c["trust"]))
	if c.has("flag"):
		GameState.set_flag(c["flag"])
	for a in c.get("actions", []):
		_run_action(String(a))
	# Insert the player's chosen reply and an optional response.
	var inserts: Array = []
	inserts.append({"speaker": "player", "text": c["text"]})
	if c.has("reply"):
		inserts.append({"speaker": c.get("reply_speaker", line.get("speaker", "")), "text": c["reply"]})
	if c.has("goto"):
		inserts[-1]["goto"] = c["goto"]
	if c.get("end", false):
		inserts[-1]["end"] = true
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
	for a in line.get("actions", []):
		_run_action(String(a))

## Small effect language used by dialogue lines and choices:
##   give:item:n  take:item:n  trust:who:n  flag:name  unflag:name
##   xp:skill:n   start_mission:id  recruit:id  decision:key:value
##   open:panel:arg (opens a panel when the conversation ends)
func _run_action(a: String) -> void:
	var p := a.split(":")
	match p[0]:
		"give":
			var n := int(p[2]) if p.size() > 2 else 1
			var got := InventoryManager.add(p[1], n)
			if got < n:
				InventoryManager.add_to_storage(p[1], n - got)
			EventBus.toast.emit("Received %d x %s" % [n, Data.item_name(p[1])], "item")
		"take":
			var n := int(p[2]) if p.size() > 2 else 1
			InventoryManager.consume_all({p[1]: n})
		"trust":
			GameState.change_trust(p[1], int(p[2]))
		"flag":
			GameState.set_flag(p[1])
		"unflag":
			GameState.set_flag(p[1], false)
		"xp":
			GameState.add_xp(p[1], int(p[2]))
		"start_mission":
			QuestManager.start(p[1])
		"recruit":
			NpcManager.recruit(p[1])
		"decision":
			NpcManager.set_decision(p[1], p[2] if p.size() > 2 else "yes")
		"open":
			NpcManager.request_panel(p[1], p[2] if p.size() > 2 else "")
		_:
			if not NpcManager.run_action(p):
				push_warning("Unknown dialogue action %s" % a)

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
			var vis := visible_choices(line)
			var pick := -1
			for i in vis.size():
				if not vis[i]["locked"]:
					pick = i
					break
			if pick < 0:
				_finish()
			else:
				choose(pick)
		else:
			advance()

func reset() -> void:
	current = null
	_queue.clear()
	cleared.emit()
