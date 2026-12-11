## Technology tree: research requirements, unlocking blueprints, applying effects.
extends Node

var researched: Array = []   # tech ids (String)

func reset_new_game() -> void:
	researched = []

func is_researched(id: String) -> bool:
	return researched.has(id)

## Returns {"ok": bool, "reasons": [String]} describing why a tech can or cannot be researched.
func check(id: String) -> Dictionary:
	var t: TechData = Data.tech(id)
	var reasons: Array = []
	if t == null:
		return {"ok": false, "reasons": ["Unknown technology"]}
	if is_researched(id):
		return {"ok": false, "reasons": ["Already researched"], "done": true}
	if t.chapter_lock > GameState.chapter:
		reasons.append("Story: unlocks in Chapter %d" % t.chapter_lock)
	for p in t.prerequisites:
		if not is_researched(p):
			var pt: TechData = Data.tech(p)
			reasons.append("Requires research: %s" % (pt.display_name if pt else p))
	if t.requires_flag != "" and not GameState.has_flag(t.requires_flag):
		reasons.append(t.requires_text if t.requires_text != "" else "Story requirement not met")
	for item_id in t.cost.keys():
		var have := InventoryManager.total_count(item_id)
		var need := int(t.cost[item_id])
		if have < need:
			reasons.append("Need %s: %d/%d" % [Data.item_name(item_id), have, need])
	return {"ok": reasons.is_empty(), "reasons": reasons}

func research(id: String) -> bool:
	var c := check(id)
	if not c["ok"]:
		return false
	var t: TechData = Data.tech(id)
	if not InventoryManager.consume_all(t.cost):
		return false
	researched.append(id)
	_apply_effects(t)
	GameState.add_xp("engineering", 15)
	AudioManager.play_sfx("research_complete")
	EventBus.toast.emit("Research complete: %s" % t.display_name, "research")
	EventBus.tech_researched.emit(id)
	return true

func _apply_effects(t: TechData) -> void:
	var e := t.effects
	if e.has("battery_capacity_mult"):
		ResourceManager.battery_capacity_mult *= float(e["battery_capacity_mult"])
	if e.has("solar_mult"):
		ResourceManager.solar_mult *= float(e["solar_mult"])
	EventBus.power_changed.emit()

func unlocked_blueprints() -> Array:
	var out: Array = []
	for id in researched:
		var t: TechData = Data.tech(id)
		if t:
			for b in t.unlocks_blueprints:
				if not out.has(String(b)):
					out.append(String(b))
	return out

func is_blueprint_unlocked(bp_id: String) -> bool:
	return unlocked_blueprints().has(bp_id)

func get_save_data() -> Dictionary:
	return {"researched": researched}

func load_save_data(d: Dictionary) -> void:
	researched = []
	for id in d.get("researched", []):
		if Data.tech(id):
			researched.append(String(id))
	# Re-derive multipliers from researched techs (never trust saved multipliers twice).
	ResourceManager.battery_capacity_mult = 1.0
	ResourceManager.solar_mult = 1.0
	for id in researched:
		_apply_effects(Data.tech(id))
