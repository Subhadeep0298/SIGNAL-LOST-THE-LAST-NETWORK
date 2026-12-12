## A mission with ordered objectives. Objective types:
##  flag     - completes when GameState flag `target` is set
##  item     - player owns `count` of item `target` (inventory + storage)
##  build    - device blueprint `target` built `count` times
##  research - technology `target` researched
##  link     - network link `target` is established
class_name MissionData
extends Resource

@export var id: String
@export var chapter: int = 1
@export var title: String = ""
@export_multiline var description: String = ""
@export var objectives: Array = []
## {"items": {id: n}, "xp": {"engineering": n, ...}}
@export var rewards: Dictionary = {}
@export var next_missions: Array[String] = []
@export var start_dialogue: String
@export var complete_dialogue: String
## Interactable ids to highlight with a world marker, per objective id.
@export var markers: Dictionary = {}
@export var is_side: bool = false
## Survivor who offers this mission (empty for story missions).
@export var giver: String = ""
