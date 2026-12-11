## A research node in the technology tree.
class_name TechData
extends Resource

@export var id: String
@export var branch: String = "Electronics"
@export var tier: int = 1
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var cost: Dictionary = {}
@export var prerequisites: Array[String] = []
## Story gate: GameState flag that must be set.
@export var requires_flag: String
@export var requires_text: String = ""
@export var unlocks_blueprints: Array[String] = []
## Gameplay effects applied on research, e.g. {"battery_capacity_mult": 1.5}
@export var effects: Dictionary = {}
## If > current chapter, the node is visible but locked behind story progress.
@export var chapter_lock: int = 1
