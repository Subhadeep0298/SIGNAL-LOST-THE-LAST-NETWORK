## Loads every data definition (.tres) at startup and offers typed lookups.
extends Node

var items: Dictionary = {}
var blueprints: Dictionary = {}
var missions: Dictionary = {}
var techs: Dictionary = {}
var characters: Dictionary = {}
var districts: Dictionary = {}
var dialogues: Dictionary = {}
var locations: Dictionary = {}
var lab_projects: Dictionary = {}
var contracts: Dictionary = {}

func _ready() -> void:
	_load_dir("res://data/items", items)
	_load_dir("res://data/blueprints", blueprints)
	_load_dir("res://data/missions", missions)
	_load_dir("res://data/techs", techs)
	_load_dir("res://data/characters", characters)
	_load_dir("res://data/dialogues", dialogues)
	_load_dir("res://data/locations", locations)
	_load_dir("res://data/districts", districts)
	_load_dir("res://data/lab_projects", lab_projects)
	_load_dir("res://data/contracts", contracts)

func _load_dir(path: String, into: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(path):
		push_warning("Data directory missing: %s" % path)
		return
	# list_directory understands exported (remapped/binary) resources.
	for file in ResourceLoader.list_directory(path):
		if file.ends_with("/"):
			continue
		var full := path.path_join(file)
		var res := ResourceLoader.load(full)
		if res == null or not ("id" in res):
			push_warning("Could not load data resource %s" % full)
			continue
		into[String(res.id)] = res

func item(id: String) -> ItemData:
	return items.get(id)

func item_name(id: String) -> String:
	var it: ItemData = items.get(id)
	return it.display_name if it else String(id)

func blueprint(id: String) -> BlueprintData:
	return blueprints.get(id)

func mission(id: String) -> MissionData:
	return missions.get(id)

func tech(id: String) -> TechData:
	return techs.get(id)

func character(id: String) -> CharacterData:
	return characters.get(id)

func dialogue(id: String) -> DialogueData:
	return dialogues.get(id)

func district(id: String) -> DistrictData:
	return districts.get(id)

func location(id: String) -> LocationData:
	return locations.get(id)
