## Definition of anything that can sit in an inventory: components, materials,
## consumables, finished devices and readable notes.
class_name ItemData
extends Resource

enum Category { PASSIVE, ACTIVE, OTHER_COMPONENT, MATERIAL, CONSUMABLE, DEVICE, NOTE }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC }

@export var id: String
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.PASSIVE
@export var rarity: Rarity = Rarity.COMMON
@export var max_stack: int = 10
## Symbol key used by the schematic renderer and inventory icons.
@export var symbol: String = "box"
@export var color: Color = Color(0.6, 0.8, 1.0)
## Free-form technical specs shown in the UI (e.g. {"Resistance": "220 Ω"}).
@export var specs: Dictionary = {}
## Consumable effects, e.g. {"food": 35, "water": 10}.
@export var effects: Dictionary = {}
## Device stats used by the signal simulator / network (e.g. gain_dbi).
@export var device_stats: Dictionary = {}

const CATEGORY_NAMES := ["Passive", "Active", "Component", "Material", "Consumable", "Device", "Note"]
const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic"]
const RARITY_COLORS := [Color(0.75, 0.8, 0.85), Color(0.35, 0.9, 0.55), Color(0.35, 0.7, 1.0), Color(1.0, 0.62, 0.25)]

func category_name() -> String:
	return CATEGORY_NAMES[category]

func rarity_name() -> String:
	return RARITY_NAMES[rarity]

func rarity_color() -> Color:
	return RARITY_COLORS[rarity]

func is_component() -> bool:
	return category in [Category.PASSIVE, Category.ACTIVE, Category.OTHER_COMPONENT]
