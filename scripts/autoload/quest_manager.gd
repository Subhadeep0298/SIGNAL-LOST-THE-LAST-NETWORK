## Missions and objectives. Objectives inside a mission complete in order.
extends Node

var active: Array = []        # mission ids in start order
var completed: Array = []
var progress: Dictionary = {} # mission_id -> index of current objective

func _ready() -> void:
	EventBus.flag_set.connect(func(_f): evaluate())
	EventBus.inventory_changed.connect(evaluate)
	EventBus.storage_changed.connect(evaluate)
	EventBus.device_built.connect(func(_b): evaluate())
	EventBus.tech_researched.connect(func(_t): evaluate())
	EventBus.link_established.connect(func(_l): evaluate())

func reset_new_game() -> void:
	active = []
	completed = []
	progress = {}

func start(id: String, play_dialogue := true) -> void:
	if active.has(id) or completed.has(id):
		return
	var m: MissionData = Data.mission(id)
	if m == null:
		push_warning("Unknown mission %s" % id)
		return
	active.append(id)
	progress[id] = 0
	EventBus.mission_started.emit(id)
	EventBus.objective_changed.emit()
	if play_dialogue and m.start_dialogue != "":
		DialogueManager.start(m.start_dialogue)
	evaluate()

func is_active(id: String) -> bool:
	return active.has(id)

func is_completed(id: String) -> bool:
	return completed.has(id)

func objective_done(o: Dictionary) -> bool:
	var target := String(o.get("target", ""))
	var n := int(o.get("count", 1))
	match String(o.get("type", "flag")):
		"flag":
			return GameState.has_flag(target)
		"item":
			return InventoryManager.total_count(target) >= n
		"build":
			return WorkshopManager.built_count(target) >= n
		"research":
			return ResearchManager.is_researched(target)
		"link":
			return NetworkManager.link_established(target)
	return false

var _evaluating := false
func evaluate() -> void:
	if _evaluating:
		return
	_evaluating = true
	var changed := false
	# Repeat while missions keep completing: a mission started by a completion
	# may already have its first objectives done (e.g. an item already carried),
	# and it used to wait for an unrelated event before noticing.
	var guard := 0
	var again := true
	while again and guard < 16:
		again = false
		guard += 1
		for id in active.duplicate():
			var m: MissionData = Data.mission(id)
			if m == null:
				continue
			var idx: int = int(progress.get(id, 0))
			while idx < m.objectives.size() and objective_done(m.objectives[idx]):
				idx += 1
				changed = true
				if idx < m.objectives.size():
					AudioManager.play_sfx("beep_ok", -6.0)
					EventBus.toast.emit("Objective complete", "objective")
			progress[id] = idx
			if idx >= m.objectives.size():
				_complete(id)
				again = true
	_evaluating = false
	if changed:
		EventBus.objective_changed.emit()

func _complete(id: String) -> void:
	var m: MissionData = Data.mission(id)
	active.erase(id)
	completed.append(id)
	progress.erase(id)
	var items: Dictionary = m.rewards.get("items", {})
	for item_id in items.keys():
		if InventoryManager.add(item_id, int(items[item_id])) < int(items[item_id]):
			InventoryManager.add_to_storage(item_id, int(items[item_id]))
	var xp: Dictionary = m.rewards.get("xp", {})
	for skill in xp.keys():
		GameState.add_xp(skill, int(xp[skill]))
	AudioManager.play_sfx("quest_complete")
	EventBus.toast.emit("Mission complete: %s" % m.title, "mission")
	EventBus.mission_completed.emit(id)
	if m.complete_dialogue != "":
		DialogueManager.start(m.complete_dialogue)
	for next_id in m.next_missions:
		start(next_id)
	EventBus.objective_changed.emit()
	SaveManager.request_autosave()

## The objective shown in the HUD: first active main mission's current objective.
func current_objective() -> Dictionary:
	for id in active:
		var m: MissionData = Data.mission(id)
		if m and not m.is_side:
			var idx: int = progress.get(id, 0)
			if idx < m.objectives.size():
				return {"mission": m, "objective": m.objectives[idx], "index": idx}
	for id in active:
		var m: MissionData = Data.mission(id)
		var idx: int = progress.get(id, 0)
		if m and idx < m.objectives.size():
			return {"mission": m, "objective": m.objectives[idx], "index": idx}
	return {}

## Interactable ids that should show a marker right now.
func marker_targets() -> Array:
	var out: Array = []
	for id in active:
		var m: MissionData = Data.mission(id)
		var idx: int = progress.get(id, 0)
		if m and idx < m.objectives.size():
			var marks = m.objectives[idx].get("markers", [])
			for mk in marks:
				out.append(String(mk))
	return out

func get_save_data() -> Dictionary:
	return {"active": active, "completed": completed, "progress": progress}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	for id in d.get("active", []):
		if Data.mission(id):
			active.append(String(id))
	for id in d.get("completed", []):
		completed.append(String(id))
	var p: Dictionary = d.get("progress", {})
	for k in p.keys():
		progress[String(k)] = int(p[k])
