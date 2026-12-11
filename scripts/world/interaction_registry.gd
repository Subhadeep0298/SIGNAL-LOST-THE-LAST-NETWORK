## Data-driven interactions: what happens when the player uses something in
## the world comes from data/interactions/interactions.json (and loot
## containers from LootTables), not from a hard-coded match in Game.
##
## Definition fields:
##   action     "panel" | "handler" | "container"
##   panel      GameUI panel name; args: Dictionary passed to it
##   note       journal note id read the first time (LootTables.NOTES)
##   first_use  {until_flag, dialogue, sfx}: runs instead of the action until
##              the flag is set (the dialogue sets it)
##   handler    name of a Game handler for multi-step logic (rest, car, tower)
##   prompts    [{if_flag | unless_flag, text}], first match wins
class_name InteractionRegistry
extends RefCounted

const PATH := "res://data/interactions/interactions.json"
const ACTIONS := ["panel", "handler", "container"]

static var _defs: Dictionary = {}

static func definitions() -> Dictionary:
	if _defs.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_defs = parsed.get("interactions", {})
	return _defs

## The definition for an interactable id ({} if nothing is defined).
static func definition(id: String) -> Dictionary:
	var d: Dictionary = definitions().get(id, {})
	if d.is_empty() and LootTables.CONTAINERS.has(id):
		return {"action": "container"}
	return d

## Prompt from the definition's rules, or `fallback`.
static func prompt(id: String, fallback: String) -> String:
	for rule in definition(id).get("prompts", []):
		if rule.has("if_flag") and not GameState.has_flag(rule["if_flag"]):
			continue
		if rule.has("unless_flag") and GameState.has_flag(rule["unless_flag"]):
			continue
		return rule["text"]
	return fallback

static func has_prompts(id: String) -> bool:
	return not (definition(id).get("prompts", []) as Array).is_empty()

## Problems with the data, checked against the world's interactables, the
## UI's panels and the game's handlers. Empty when everything resolves.
static func validate(world_ids: Array, panels: Dictionary, handlers: Array) -> Array:
	var out: Array = []
	for id in world_ids:
		if definition(id).is_empty():
			out.append("%s: placed in the world but has no interaction" % id)
	for id in definitions().keys():
		var d: Dictionary = definitions()[id]
		if not world_ids.has(id):
			out.append("%s: defined but not placed in the world" % id)
		var action: String = d.get("action", "")
		if not ACTIONS.has(action):
			out.append("%s: unknown action '%s'" % [id, action])
		if action == "panel" and not panels.has(d.get("panel", "")):
			out.append("%s: unknown panel '%s'" % [id, d.get("panel", "")])
		if action == "handler" and not handlers.has(d.get("handler", "")):
			out.append("%s: unknown handler '%s'" % [id, d.get("handler", "")])
		if d.has("note") and not LootTables.NOTES.has(d["note"]):
			out.append("%s: unknown note '%s'" % [id, d["note"]])
		var fu: Dictionary = d.get("first_use", {})
		if fu.has("dialogue") and Data.dialogue(fu["dialogue"]) == null:
			out.append("%s: unknown dialogue '%s'" % [id, fu["dialogue"]])
		for rule in d.get("prompts", []):
			if not rule.has("text"):
				out.append("%s: prompt rule without text" % id)
	return out
