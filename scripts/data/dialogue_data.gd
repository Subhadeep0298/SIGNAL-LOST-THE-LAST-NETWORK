## A conversation. Each line: {speaker, text, choices?: [{text, trust?, flag?}], flag?, sfx?}
class_name DialogueData
extends Resource

@export var id: String
@export var lines: Array = []
## Whether this conversation plays over the radio (static overlay, callsign UI).
@export var over_radio: bool = false
