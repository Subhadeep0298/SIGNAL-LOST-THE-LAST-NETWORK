## A buildable device: slots on the assembly board and the nets (connections)
## that must exist for the device to work.
class_name BlueprintData
extends Resource

@export var id: String
@export var display_name: String = ""
@export var level: int = 1
@export_multiline var description: String = ""
## Item id produced when the device passes its test.
@export var output_item: String
## Device family used for test reporting: "dc", "receiver", "antenna".
@export var test_kind: String = "dc"
## Slots: [{id, label, accepts, pos: Vector2, pins: {pin_name: Vector2 offset}, polarized: bool}]
@export var slots: Array = []
## Nets: [{name, pins: ["SLOT.pin", ...], volts: float}]
@export var nets: Array = []
## Supply pins (used for short-circuit detection and multimeter).
@export var supply_pos: String = ""
@export var supply_neg: String = ""
## Extra raw materials consumed (beyond components in slots), {item_id: count}
@export var extra_cost: Dictionary = {}
## Ordered hint per slot id for guided mode.
@export var slot_hints: Dictionary = {}
## Human-friendly explanation of what each net does (for fault messages).
@export var learning_notes: Array = []
@export var xp_reward: int = 20

func get_slot(slot_id: String) -> Dictionary:
	for s in slots:
		if s["id"] == slot_id:
			return s
	return {}

func wire_count() -> int:
	var n := 0
	for net in nets:
		n += max(0, net["pins"].size() - 1)
	return n
