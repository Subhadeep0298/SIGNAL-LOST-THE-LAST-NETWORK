## A story character.
class_name CharacterData
extends Resource

@export var id: String
@export var display_name: String = ""
@export var role: String = ""
@export var color: Color = Color.WHITE
@export var callsign: String = ""
@export_multiline var bio: String = ""

# --- Survivors (v0.4). Story-only characters leave these empty. ---
## engineer, radio_operator, medic, mechanic, trader, explorer, leader, survivor
@export var category: String = ""
@export var personality: String = ""
@export_multiline var background: String = ""
## Skills shown on the survivor screen, 1-5: {"Electronics": 4}
@export var skills: Dictionary = {}
## Area where they live until recruited: "street", or a district id.
@export var home: String = ""
@export var spot: Vector3 = Vector3.ZERO
@export var facing: float = 0.0
## Condition (see Cond) for being present in the world at all.
@export var appear_if: Dictionary = {}
## Which conversation plays: first entry whose "if" holds. [{if, dialogue}]
@export var talks: Array = []
## Short lines said aloud when the player walks past: [{if, text}]
@export var barks: Array = []
@export var recruitable: bool = false
@export var recruit_if: Dictionary = {}
## Gameplay effect while recruited (see NpcManager.PERKS).
@export var perk: String = ""
## Where they stand in the workshop once recruited.
@export var work_spot: Vector3 = Vector3.ZERO
## Items they value as gifts.
@export var likes: Array = []
## Trader stock that refills every in-game day: {item_id: count}
@export var stock: Dictionary = {}
## Visual description for NpcModel.
@export var look: Dictionary = {}

const CATEGORY_NAMES := {
	"engineer": "Engineer", "radio_operator": "Radio operator", "medic": "Medical",
	"mechanic": "Mechanic", "trader": "Trader", "explorer": "Explorer",
	"leader": "Settlement leader", "survivor": "Survivor",
}

func category_name() -> String:
	return CATEGORY_NAMES.get(category, "")

func is_survivor() -> bool:
	return category != ""
