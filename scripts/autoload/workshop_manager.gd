## Devices built at the bench, installed equipment and workshop upgrades.
extends Node

var devices_built: Dictionary = {}   # blueprint_id -> count
var installed: Dictionary = {}       # slot -> item id, e.g. {"receiver": "fm_receiver"}
## In-progress assembly per blueprint so the player can leave the bench.
var assemblies: Dictionary = {}

func reset_new_game() -> void:
	devices_built = {}
	installed = {}
	assemblies = {}

func built_count(bp_id: String) -> int:
	return int(devices_built.get(bp_id, 0))

func has_installed(slot: String) -> bool:
	return installed.has(slot)

## Called by the bench after a successful test.
func complete_build(bp: BlueprintData, used: Dictionary) -> bool:
	# Verify and consume components plus extra materials (bag first, then storage).
	# Both are checked together: the Yagi's mechanical parts used to be skipped
	# silently when missing, so the antenna could be built for free.
	var cost := used.duplicate()
	for k in bp.extra_cost.keys():
		cost[k] = int(cost.get(k, 0)) + int(bp.extra_cost[k])
	if not InventoryManager.has_all(cost):
		var missing: Array = []
		for k in cost.keys():
			if InventoryManager.total_count(k) < int(cost[k]):
				missing.append("%s (%d/%d)" % [Data.item_name(k), InventoryManager.total_count(k), int(cost[k])])
		EventBus.toast.emit("Missing materials to finish the build: " + ", ".join(missing), "warning")
		return false
	InventoryManager.consume_all(cost)
	devices_built[bp.id] = built_count(bp.id) + 1
	assemblies.erase(bp.id)
	var added := InventoryManager.add(bp.output_item, 1, false)
	if added == 0:
		InventoryManager.add_to_storage(bp.output_item, 1)
		EventBus.toast.emit("%s placed in workshop storage (backpack full)." % Data.item_name(bp.output_item), "item")
	GameState.add_xp("engineering", int(round(bp.xp_reward * NpcManager.build_xp_mult())))
	GameState.set_flag("built_" + bp.id)
	EventBus.device_built.emit(bp.id)
	return true

func install(slot: String, item_id: String) -> bool:
	if not InventoryManager.consume(item_id, 1):
		return false
	installed[slot] = item_id
	AudioManager.play_sfx("relay_click")
	GameState.set_flag("installed_" + slot)
	return true

func get_save_data() -> Dictionary:
	return {"built": devices_built, "installed": installed, "assemblies": assemblies}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	for k in d.get("built", {}).keys():
		devices_built[String(k)] = int(d["built"][k])
	installed = d.get("installed", {})
	assemblies = d.get("assemblies", {})
