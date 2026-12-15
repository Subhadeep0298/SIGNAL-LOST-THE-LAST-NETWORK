## Player backpack (limited slots) and the workshop component storage.
extends Node

const BASE_CAPACITY := 12

var bag: Dictionary = {}       # item_id -> count
var storage: Dictionary = {}   # item_id -> count (workshop component storage)

func reset_new_game() -> void:
	bag = {}
	storage = {}

func capacity() -> int:
	return BASE_CAPACITY + 2 * (GameState.skill_level("exploration") - 1)

func slots_used(container: Dictionary = bag) -> int:
	var used := 0
	for id in container.keys():
		var it: ItemData = Data.item(id)
		var stack := it.max_stack if it else 10
		used += int(ceil(float(container[id]) / float(max(stack, 1))))
	return used

func count(id: String) -> int:
	return int(bag.get(id, 0))

func storage_count(id: String) -> int:
	return int(storage.get(id, 0))

## Count available for building: backpack + workshop storage.
func total_count(id: String) -> int:
	return count(id) + storage_count(id)

## How many of `id` would fit in the bag right now.
func room_for(id: String) -> int:
	var it: ItemData = Data.item(id)
	var stack := it.max_stack if it else 10
	var have := count(id)
	var partial_room := 0
	if have % stack != 0:
		partial_room = stack - (have % stack)
	var free_slots := capacity() - slots_used()
	return partial_room + max(free_slots, 0) * stack

## Adds to the bag. Returns how many were actually added.
func add(id: String, n: int = 1, notify := true) -> int:
	if Data.item(id) == null:
		push_warning("Unknown item %s" % id)
		return 0
	var fit: int = min(n, room_for(id))
	if fit <= 0:
		if notify:
			EventBus.toast.emit("Backpack full. Store items at the workshop storage.", "warning")
		return 0
	bag[id] = count(id) + fit
	EventBus.inventory_changed.emit()
	EventBus.item_collected.emit(id, fit)
	if notify:
		var it := Data.item(id)
		EventBus.toast.emit("+%d %s" % [fit, it.display_name], "item")
	return fit

func add_to_storage(id: String, n: int = 1) -> void:
	if n <= 0:
		return
	storage[id] = storage_count(id) + n
	EventBus.storage_changed.emit()

func remove(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	bag[id] = count(id) - n
	if bag[id] <= 0:
		bag.erase(id)
	EventBus.inventory_changed.emit()
	return true

## Consume from bag first, then storage. Returns false (and changes nothing)
## if not enough in total.
func consume(id: String, n: int = 1) -> bool:
	if total_count(id) < n:
		return false
	var from_bag: int = min(count(id), n)
	if from_bag > 0:
		remove(id, from_bag)
	var rest := n - from_bag
	if rest > 0:
		storage[id] = storage_count(id) - rest
		if storage[id] <= 0:
			storage.erase(id)
		EventBus.storage_changed.emit()
	return true

func has_all(cost: Dictionary) -> bool:
	for id in cost.keys():
		if total_count(id) < int(cost[id]):
			return false
	return true

func consume_all(cost: Dictionary) -> bool:
	if not has_all(cost):
		return false
	for id in cost.keys():
		consume(id, int(cost[id]))
	return true

func store(id: String, n: int) -> void:
	n = min(n, count(id))
	if n <= 0:
		return
	remove(id, n)
	add_to_storage(id, n)

## Moves an item from storage back to the bag, limited by free space.
func retrieve(id: String, n: int) -> int:
	n = min(n, storage_count(id))
	var fit: int = min(n, room_for(id))
	if fit <= 0:
		EventBus.toast.emit("Backpack full.", "warning")
		return 0
	storage[id] = storage_count(id) - fit
	if storage[id] <= 0:
		storage.erase(id)
	bag[id] = count(id) + fit
	EventBus.storage_changed.emit()
	EventBus.inventory_changed.emit()
	return fit

func store_all_materials() -> int:
	var moved := 0
	for id in bag.keys().duplicate():
		var it: ItemData = Data.item(id)
		if it and it.category != ItemData.Category.CONSUMABLE and it.category != ItemData.Category.DEVICE:
			moved += count(id)
			store(id, count(id))
	return moved

func use_consumable(id: String) -> bool:
	var it: ItemData = Data.item(id)
	if it == null or it.category != ItemData.Category.CONSUMABLE or count(id) <= 0:
		return false
	remove(id, 1)
	var fx := it.effects.duplicate()
	if fx.has("health"):
		fx["health"] = float(fx["health"]) * NpcManager.first_aid_mult()
	ResourceManager.apply_effects(fx)
	AudioManager.play_sfx("pickup", -6.0, 0.1)
	EventBus.toast.emit("Used %s" % it.display_name, "item")
	return true

## Why an item is still important (empty string if it isn't): used to warn
## before discarding something the story needs, which could soft-lock Chapter 1.
func needed_for(id: String) -> String:
	for mid in QuestManager.active:
		var m: MissionData = Data.mission(mid)
		if m == null:
			continue
		for o in m.objectives:
			if String(o.get("type", "")) == "item" and String(o.get("target", "")) == id:
				return m.title
	for bp_id in Data.blueprints.keys():
		if WorkshopManager.built_count(bp_id) > 0:
			continue
		var bp: BlueprintData = Data.blueprint(bp_id)
		if CircuitBuilder.parts_used(bp).has(id) or bp.extra_cost.has(id):
			return bp.display_name
	if not GameState.has_flag("tower_repaired") and id in ["fuse_10a", "copper_wire"]:
		return "the cell tower repair"
	for tech_id in Data.techs.keys():
		var t: TechData = Data.tech(tech_id)
		if t.chapter_lock <= GameState.chapter and not ResearchManager.is_researched(tech_id) and t.cost.has(id):
			return "research: " + t.display_name
	return ""

func get_save_data() -> Dictionary:
	return {"bag": bag, "storage": storage}

func load_save_data(d: Dictionary) -> void:
	bag = {}
	storage = {}
	for k in d.get("bag", {}).keys():
		if Data.item(String(k)):
			bag[String(k)] = int(d["bag"][k])
	for k in d.get("storage", {}).keys():
		if Data.item(String(k)):
			storage[String(k)] = int(d["storage"][k])
	EventBus.inventory_changed.emit()
	EventBus.storage_changed.emit()
