## A point of interest on the city map (settlements, landmarks).
class_name LocationData
extends Resource

@export var id: String
@export var display_name: String = ""
@export var kind: String = "settlement"
@export var map_pos: Vector2
@export var antenna_height: float = 12.0
@export var tx_power_w: float = 5.0
@export var gain_dbi: float = 3.0
@export var frequency_mhz: float = 98.6
@export var receiver_sensitivity_dbm: float = -105.0
@export var discovered_flag: String
@export_multiline var description: String = ""
