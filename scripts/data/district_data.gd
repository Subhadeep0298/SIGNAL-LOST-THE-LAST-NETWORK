## A part of the city you can travel to. Each district is built in code when
## you arrive and freed when you leave, so only one is in memory at a time.
class_name DistrictData
extends Resource

@export var id: String
@export var display_name: String = ""
@export var theme: String = "residential"
@export var map_pos: Vector2
@export_multiline var description: String = ""
## Shown on the travel map while the district is locked.
@export var locked_hint: String = ""
## Condition (see Cond) that unlocks travel here.
@export var unlock_if: Dictionary = {}
## Extra hazard shown on the map and applied on arrival: "" / "electric" (live gear hurts up close) / "wind" (tiring) / "dark" (indoors, no rain).
@export var hazard: String = ""
@export var ground: Color = Color(0.2, 0.2, 0.22)
@export var accent: Color = Color(1.0, 0.7, 0.3)
@export var facade: Array = []
## Searchable containers: [{key, name, pos: Vector3, items: {id: n}, note: id, rare: bool}]
@export var containers: Array = []
## Notes found lying around: [{key, pos, title, body}]
@export var notes: Array = []
## The hidden cache: {pos, name, items, hint}. Found by walking up to it.
@export var cache: Dictionary = {}
## Side missions that start or end here (for the district log).
@export var missions: Array = []

func container_id(key: String) -> String:
	return "d_%s_%s" % [id, key]
