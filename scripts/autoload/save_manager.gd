## Persistent saves: 3 manual slots + autosave, versioned, checksummed,
## written atomically with a backup copy for corruption recovery.
extends Node

signal saved(slot: String)

const SAVE_VERSION := 3
const DIR := "user://saves"
const SLOTS := ["auto", "1", "2", "3"]

var current_slot: String = "1"
var _autosave_timer: float = 0.0
var _autosave_requested := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR)

func _managers() -> Dictionary:
	# Order matters on load: research re-derives power multipliers.
	return {
		"game": GameState, "inventory": InventoryManager, "resources": ResourceManager,
		"research": ResearchManager, "workshop": WorkshopManager, "network": NetworkManager,
		"quests": QuestManager, "npcs": NpcManager, "contracts": ContractManager, "rf": RfManager, "net": NetGrid,
	}

func slot_path(slot: String) -> String:
	return "%s/slot_%s.json" % [DIR, slot]

func _process(delta: float) -> void:
	if not GameState.in_game or get_tree().paused:
		return
	_autosave_timer += delta
	if _autosave_requested or _autosave_timer >= Settings.autosave_minutes * 60.0:
		if not DialogueManager.is_active():
			_autosave_requested = false
			_autosave_timer = 0.0
			save_game("auto")

func request_autosave() -> void:
	_autosave_requested = true

func build_payload() -> Dictionary:
	var data := {}
	var m := _managers()
	for key in m.keys():
		data[key] = m[key].get_save_data()
	return data

func _meta() -> Dictionary:
	var obj := QuestManager.current_objective()
	return {
		"player_name": GameState.player_name,
		"chapter": GameState.chapter,
		"mission": obj["mission"].title if not obj.is_empty() else "Free roam",
		"play_time": GameState.play_time,
		"clock": GameState.clock_string(),
		"timestamp": Time.get_unix_time_from_system(),
		"date": Time.get_datetime_string_from_system(false, true),
	}

func save_game(slot: String = "") -> bool:
	if slot == "":
		slot = current_slot
	if slot != "auto":
		current_slot = slot
	var payload := JSON.stringify(build_payload())
	var doc := {
		"version": SAVE_VERSION,
		"game": "signal_lost",
		"meta": _meta(),
		"payload": payload,
		"checksum": payload.sha256_text(),
	}
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: %s" % FileAccess.get_open_error())
		EventBus.toast.emit("Save failed (storage error).", "warning")
		return false
	f.store_string(JSON.stringify(doc))
	f.close()
	# Validate what we just wrote before replacing the old save.
	if _read_doc(tmp).is_empty():
		EventBus.toast.emit("Save failed validation. Previous save kept.", "warning")
		return false
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	DirAccess.rename_absolute(tmp, path)
	saved.emit(slot)
	EventBus.toast.emit("Game saved" + (" (auto)" if slot == "auto" else " to slot %s" % slot), "save")
	return true

## Returns the parsed, verified document or {} if missing/corrupt.
func _read_doc(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var doc: Dictionary = parsed
	if doc.get("game") != "signal_lost" or not doc.has("payload") or not doc.has("checksum"):
		return {}
	if String(doc["payload"]).sha256_text() != doc["checksum"]:
		return {}
	var data = JSON.parse_string(doc["payload"])
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	doc["data"] = _migrate(int(doc.get("version", 1)), data)
	return doc

## Upgrades older save payloads to the current format.
func _migrate(version: int, data: Dictionary) -> Dictionary:
	if version < 2:
		# v1 stored the tower config at the root of "network".
		var net: Dictionary = data.get("network", {})
		if not net.has("tower") and net.has("antenna"):
			data["network"] = {"tower": net, "links": {}}
	if version < 3:
		# v3 (0.4) adds survivors. Older saves start with nobody met yet.
		if not data.has("npcs"):
			data["npcs"] = {}
	return data

## Loads with fallback to the backup copy. Returns true on success.
func load_game(slot: String) -> bool:
	var doc := _read_doc(slot_path(slot))
	var used_backup := false
	if doc.is_empty():
		doc = _read_doc(slot_path(slot) + ".bak")
		used_backup = not doc.is_empty()
	if doc.is_empty():
		EventBus.toast.emit("Save slot %s is empty or damaged." % slot, "warning")
		return false
	var data: Dictionary = doc["data"]
	# Clear quests/dialogue first so intermediate signals can't complete stale missions.
	QuestManager.reset_new_game()
	NpcManager.reset_new_game()
	ContractManager.reset_new_game()
	RfManager.reset_new_game()
	NetGrid.reset_new_game()
	DialogueManager.reset()
	var m := _managers()
	for key in m.keys():
		m[key].load_save_data(data.get(key, {}))
	if slot != "auto":
		current_slot = slot
	Story.migrate()
	DialogueManager.reset()
	EventBus.game_loaded.emit()
	if used_backup:
		EventBus.toast.emit("Main save was damaged. Restored from backup.", "warning")
	return true

func slot_info(slot: String) -> Dictionary:
	var doc := _read_doc(slot_path(slot))
	if doc.is_empty():
		if FileAccess.file_exists(slot_path(slot)):
			var bak := _read_doc(slot_path(slot) + ".bak")
			if not bak.is_empty():
				var mb: Dictionary = bak["meta"].duplicate()
				mb["recovered"] = true
				return mb
			return {"corrupt": true}
		return {}
	return doc.get("meta", {})

func latest_slot() -> String:
	var best := ""
	var best_t := -1.0
	for s in SLOTS:
		var info := slot_info(s)
		if info.has("timestamp") and float(info["timestamp"]) > best_t:
			best_t = float(info["timestamp"])
			best = s
	return best

func delete_slot(slot: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(slot_path(slot) + suffix):
			DirAccess.remove_absolute(slot_path(slot) + suffix)

func reset_all_for_new_game(player_name: String) -> void:
	GameState.reset_new_game(player_name)
	InventoryManager.reset_new_game()
	ResourceManager.reset_new_game()
	ResearchManager.reset_new_game()
	WorkshopManager.reset_new_game()
	NetworkManager.reset_new_game()
	QuestManager.reset_new_game()
	NpcManager.reset_new_game()
	ContractManager.reset_new_game()
	RfManager.reset_new_game()
	NetGrid.reset_new_game()
	DialogueManager.reset()
