## A workshop lab project: a real circuit that the player either designs
## (picks part values until every test passes) or repairs (finds the
## hidden fault by measuring). CircuitSolver decides whether it works.
class_name LabProjectData
extends Resource

@export var id := ""
@export var title := ""
## electronics, rf or battery: the lab whose bench runs it.
@export var lab := "electronics"
## design or repair.
@export var kind := "design"
@export var level := 1
@export_multiline var brief := ""
## Shown after success: what the circuit teaches.
@export_multiline var lesson := ""
## CircuitSolver netlist. Elements may add "label", "item" (part used to
## replace it), "rating" (max watts) and "hide": true (internal parts).
@export var netlist: Array = []
## {"nodes": {name: Vector2 grid position}, "parts": {id: Vector2}} for
## three- and four-pin parts and anything that needs its own spot.
@export var layout: Dictionary = {}
## Design choices: {"id", "label", "field", "options", "labels", "start"}.
## field "_present" adds or removes the part.
@export var choices: Array = []
## Tests: {"label", "set": {id: {field: value}}, "tran": [t_end, dt],
## "checks": [{"what", "node"/"id", "min", "max", "label"}]}.
@export var tests: Array = []
## Repair candidates: {"id", "kind", "pin"/"pins"/"factor"}.
@export var faults: Array = []
## Equipment the lab must have (see WorkshopManager.EQUIPMENT).
@export var needs: Array = []
@export var unlock_if: Dictionary = {}
## Parts used up the first time the project is finished.
@export var parts: Dictionary = {}
## Module produced on success when the lab has PCB assembly (design) or
## always (repair).
@export var reward_item := ""
@export var xp := 40
@export var skill := "engineering"
