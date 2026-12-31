## Shared condition checks for dialogue lines, choices, survivors and contracts.
## A condition is a Dictionary; every key present must hold. Unknown keys fail
## closed so a typo never unlocks content.
##   flag / not_flag        GameState flag set / not set (String or Array)
##   trust: [who, min]      relationship at least `min`
##   trust_below: [who, n]  relationship below `n`
##   item: [id, n]          owns n (bag + storage)
##   items: {id: n, ...}    owns all of them
##   mission_active / mission_done / mission_not_started
##   recruited / not_recruited (survivor id)
##   researched (tech id) / built (blueprint id) / chapter (min)
##   decided / undecided (story decision key)
class_name Cond
extends RefCounted

static func check(c: Variant) -> bool:
	if c == null:
		return true
	if typeof(c) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = c
	for key in d.keys():
		if not _one(String(key), d[key]):
			return false
	return true

static func _list(v: Variant) -> Array:
	return v if typeof(v) == TYPE_ARRAY else [v]

static func _one(key: String, v: Variant) -> bool:
	match key:
		"flag":
			for f in _list(v):
				if not GameState.has_flag(String(f)):
					return false
			return true
		"not_flag":
			for f in _list(v):
				if GameState.has_flag(String(f)):
					return false
			return true
		"trust":
			return int(GameState.trust.get(String(v[0]), 0)) >= int(v[1])
		"trust_below":
			return int(GameState.trust.get(String(v[0]), 0)) < int(v[1])
		"item":
			return InventoryManager.total_count(String(v[0])) >= int(v[1])
		"items":
			for k in (v as Dictionary).keys():
				if InventoryManager.total_count(String(k)) < int(v[k]):
					return false
			return true
		"mission_active":
			return QuestManager.is_active(String(v))
		"mission_done":
			return QuestManager.is_completed(String(v))
		"mission_not_started":
			return not QuestManager.is_active(String(v)) and not QuestManager.is_completed(String(v))
		"recruited":
			return NpcManager.is_recruited(String(v))
		"not_recruited":
			return not NpcManager.is_recruited(String(v))
		"researched":
			return ResearchManager.is_researched(String(v))
		"built":
			return WorkshopManager.built_count(String(v)) > 0
		"chapter":
			return GameState.chapter >= int(v)
		"decided":
			return NpcManager.decisions.has(String(v))
		"undecided":
			return not NpcManager.decisions.has(String(v))
		"any":
			for sub in _list(v):
				if check(sub):
					return true
			return false
	push_warning("Unknown condition key %s" % key)
	return false

## A short reason a condition fails, for locked dialogue choices and the
## survivor screen ("Needs 2 x Copper Wire").
static func describe(c: Variant) -> String:
	if typeof(c) != TYPE_DICTIONARY:
		return ""
	var parts: Array = []
	var d: Dictionary = c
	for key in d.keys():
		if _one(String(key), d[key]):
			continue
		var v = d[key]
		match String(key):
			"item":
				parts.append("%d x %s" % [int(v[1]), Data.item_name(String(v[0]))])
			"items":
				for k in (v as Dictionary).keys():
					if InventoryManager.total_count(String(k)) < int(v[k]):
						parts.append("%d x %s" % [int(v[k]), Data.item_name(String(k))])
			"trust":
				var ch: CharacterData = Data.character(String(v[0]))
				parts.append("%s trusts you (%d)" % [ch.display_name if ch else String(v[0]), int(v[1])])
			"researched":
				var t: TechData = Data.tech(String(v))
				parts.append("research %s" % (t.display_name if t else String(v)))
			"built":
				var b: BlueprintData = Data.blueprint(String(v))
				parts.append("build %s" % (b.display_name if b else String(v)))
			"mission_done":
				var m: MissionData = Data.mission(String(v))
				parts.append("finish %s" % (m.title if m else String(v)))
			"chapter":
				parts.append("reach chapter %d" % int(v))
			_:
				parts.append("more progress")
	return ", ".join(parts)
