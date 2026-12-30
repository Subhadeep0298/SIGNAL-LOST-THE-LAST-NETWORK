## Player attributes, story flags, world state and the in-game clock.
extends Node

const MAP_ORIGIN := Vector2(420, 1520)  # Workshop position on the city map (m)

var player_name: String = "Kai"
var chapter: int = 1
var flags: Dictionary = {}
## Persistent world state: opened containers, collected pickups, repaired things.
var world: Dictionary = {}
## Journal: notes and recordings the player discovered.
var journal: Array = []
## Relationship values with characters (-100..100).
var trust: Dictionary = {}

# Attributes
var health: float = 100.0
var energy: float = 100.0
var food: float = 80.0
var water: float = 70.0
## XP per skill (0.10: six categories, see Skills).
var skills: Dictionary = {"electronics": 0, "rf": 0, "power": 0, "networking": 0, "exploration": 0, "repair": 0}
var cosmetics: Dictionary = {"jacket": 0, "beanie": true, "scarf": 1}

var player_position: Vector3 = Vector3(0, 0, 2)
var player_rotation: float = 0.0
var play_time: float = 0.0
## In-game minutes since start of Day 9, 06:00
var game_minutes: float = 0.0

var in_game: bool = false

func reset_new_game(player_name_in := "Kai") -> void:
	player_name = player_name_in if player_name_in.strip_edges() != "" else "Kai"
	chapter = 1
	flags = {}
	world = {}
	journal = []
	trust = {"mara": 0}
	health = 100.0
	energy = 85.0
	food = 60.0
	water = 55.0
	skills = {"electronics": 0, "rf": 0, "power": 0, "networking": 0, "exploration": 0, "repair": 0}
	cosmetics = {"jacket": 0, "beanie": true, "scarf": 1}
	player_position = Vector3(5.2, 0, 3.6)
	player_rotation = 0.0  # back to the camera, facing the workshop
	play_time = 0.0
	game_minutes = 0.0

func _process(delta: float) -> void:
	if in_game and not get_tree().paused:
		play_time += delta
		game_minutes += delta  # 1 real second = 1 in-game minute

func set_flag(flag: String, value: Variant = true) -> void:
	if flags.get(flag) == value:
		return
	flags[flag] = value
	EventBus.flag_set.emit(flag)

func has_flag(flag: String) -> bool:
	return flag != "" and bool(flags.get(flag, false))

func add_xp(skill: String, amount: int) -> void:
	skill = String(Skills.ALIAS.get(skill, skill))
	if not skills.has(skill):
		return
	var before := skill_level(skill)
	var unlocked_before: Array = _abilities_at(skill, before)
	skills[skill] += amount
	var after := skill_level(skill)
	if after > before:
		EventBus.toast.emit("%s skill increased to level %d" % [Skills.name_of(skill), after], "levelup")
		AudioManager.play_sfx("research_complete", -4.0)
		for a in _abilities_at(skill, after):
			if not unlocked_before.has(a):
				var ab := Skills.ability(String(a))
				EventBus.toast.emit("New ability: %s. %s" % [ab["name"], ab["text"]], "levelup")
		EventBus.skills_changed.emit()
	EventBus.stats_changed.emit()

func _abilities_at(skill: String, level: int) -> Array:
	var out: Array = []
	var ab: Dictionary = Skills.CATS[skill]["abilities"]
	for lv in ab.keys():
		if level >= int(lv):
			out.append(String(ab[lv]["id"]))
	return out

## XP in a skill. The pre-0.10 names add up their parts.
func skill_xp(skill: String) -> int:
	if Skills.LEGACY.has(skill):
		var t := 0
		for part in Skills.LEGACY[skill]:
			t += int(skills.get(part, 0))
		return t
	return int(skills.get(skill, 0))

## 100 xp per level, starting at level 1.
func skill_level(skill: String) -> int:
	return Skills.level_for(skill_xp(skill))

func skill_progress(skill: String) -> float:
	return fmod(float(skill_xp(skill)), 100.0) / 100.0

func change_trust(character: String, amount: int) -> void:
	trust[character] = clampi(int(trust.get(character, 0)) + amount, -100, 100)

func add_journal(entry_id: String, title: String, body: String, kind := "note") -> void:
	for e in journal:
		if e["id"] == entry_id:
			return
	journal.append({"id": entry_id, "title": title, "body": body, "kind": kind, "time": clock_string()})
	EventBus.journal_added.emit(entry_id)
	EventBus.toast.emit("Journal updated: %s" % title, "journal")

func day() -> int:
	return 9 + int((game_minutes + 360.0) / 1440.0)

func clock_string() -> String:
	var m := int(game_minutes + 360.0) % 1440
	return "Day %d  %02d:%02d" % [day(), m / 60, m % 60]

func get_save_data() -> Dictionary:
	return {
		"player_name": player_name, "chapter": chapter, "flags": flags, "world": world,
		"journal": journal, "trust": trust, "health": health, "energy": energy,
		"food": food, "water": water, "skills": skills, "cosmetics": cosmetics,
		"pos": [player_position.x, player_position.y, player_position.z],
		"rot": player_rotation, "play_time": play_time, "game_minutes": game_minutes,
	}

func load_save_data(d: Dictionary) -> void:
	reset_new_game(d.get("player_name", "Kai"))
	chapter = int(d.get("chapter", 1))
	flags = d.get("flags", {})
	world = d.get("world", {})
	journal = d.get("journal", [])
	trust = d.get("trust", {"mara": 0})
	health = float(d.get("health", 100))
	energy = float(d.get("energy", 100))
	food = float(d.get("food", 80))
	water = float(d.get("water", 70))
	var sk: Dictionary = d.get("skills", {})
	if not sk.has("electronics") and (sk.has("engineering") or sk.has("communication")):
		# Saves from before 0.10 had three skills: split them, keeping totals.
		sk = Skills.migrate(sk)
	for k in skills.keys():
		skills[k] = int(sk.get(k, 0))
	var cos: Dictionary = d.get("cosmetics", {})
	for k in cos.keys():
		cosmetics[k] = cos[k]
	var p: Array = d.get("pos", [5.2, 0, 3.6])
	if p.size() == 3:
		player_position = Vector3(p[0], p[1], p[2])
	player_rotation = float(d.get("rot", 0.0))
	play_time = float(d.get("play_time", 0.0))
	game_minutes = float(d.get("game_minutes", 0.0))
