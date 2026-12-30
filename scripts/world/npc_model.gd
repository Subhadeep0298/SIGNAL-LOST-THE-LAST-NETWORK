## A survivor on the shared rig. Named survivors are dressed to match their
## painted portraits (STYLES). Anyone else is built from their look data:
## {jacket, pants, skin, scarf: Color; hat: "beanie"|"cap"|"wide"|"headphones"|"none";
##  height: float; extra: "coat"|"goggles"|"satchel"|"vest"|"cane"}
class_name NpcModel
extends PlayerModel

const BLACK := Color(0.035, 0.03, 0.03)
const BROWN := Color(0.11, 0.065, 0.04)
const GREY := Color(0.42, 0.41, 0.40)
const SILVER := Color(0.66, 0.65, 0.63)
## wear: [part, colour] pairs; parts with painted detail take white.
const STYLES := {
	"mara": {"hair": ["hair_curly", BROWN], "jacket": Color(0.72, 0.52, 0.10), "skin": Color(0.72, 0.51, 0.38), "pants": Color(0.15, 0.17, 0.21), "wear": [["phones", Color.WHITE], ["mic", Color.WHITE]]},
	"bill": {"hair": ["hair_short", SILVER], "jacket": Color(0.27, 0.17, 0.11), "skin": Color(0.42, 0.27, 0.19), "pants": Color(0.22, 0.19, 0.17), "wear": [["flatcap", Color(0.24, 0.22, 0.20)], ["beard", SILVER], ["cane", Color.WHITE]]},
	"leila": {"hair": ["hair_bun", BLACK], "jacket": Color(0.10, 0.36, 0.38), "skin": Color(0.44, 0.27, 0.19), "pants": Color(0.10, 0.31, 0.33), "wear": [["stethoscope", Color.WHITE]]},
	"ravi": {"hair": ["hair_short", BLACK], "jacket": Color(0.62, 0.54, 0.43), "skin": Color(0.60, 0.39, 0.27), "pants": Color(0.20, 0.18, 0.17), "wear": [["moustache", BLACK], ["glasses", Color.WHITE], ["apron", Color.WHITE]]},
	"tomas": {"hair": ["hair_tousled", BROWN], "jacket": Color(0.38, 0.09, 0.07), "skin": Color(0.72, 0.51, 0.40), "pants": Color(0.17, 0.19, 0.23), "wear": [["beard", BROWN], ["goggles", Color.WHITE]]},
	"asha": {"hair": ["hair_braid", BLACK], "jacket": Color(0.15, 0.20, 0.28), "skin": Color(0.62, 0.42, 0.30), "pants": Color(0.19, 0.17, 0.17), "scarf": Color(0.62, 0.41, 0.08), "wear": [["glasses", Color.WHITE], ["satchel", Color.WHITE]]},
	"sam": {"hair": ["hair_short", BLACK], "jacket": Color(0.26, 0.27, 0.15), "skin": Color(0.36, 0.23, 0.16), "pants": Color(0.14, 0.14, 0.15), "wear": [["beard", BLACK], ["glasses", Color.WHITE], ["phones", Color.WHITE]]},
	"noor": {"hair": ["", BLACK], "jacket": Color(0.62, 0.26, 0.08), "skin": Color(0.74, 0.54, 0.41), "pants": Color(0.17, 0.18, 0.20), "wear": [["hijab", Color(0.07, 0.20, 0.23)], ["satchel", Color.WHITE]]},
	"elena": {"hair": ["hair_lowbun", GREY], "jacket": Color(0.13, 0.14, 0.17), "skin": Color(0.66, 0.46, 0.34), "pants": Color(0.16, 0.17, 0.20), "wear": [["vest", Color.WHITE]]},
	"warden": {"hair": ["hair_short", SILVER], "jacket": Color(0.075, 0.10, 0.17), "skin": Color(0.40, 0.25, 0.18), "pants": Color(0.07, 0.09, 0.15), "wear": []},
	"halden": {"hair": ["hair_bob", SILVER], "jacket": Color(0.36, 0.29, 0.22), "skin": Color(0.82, 0.64, 0.54), "pants": Color(0.18, 0.2, 0.24), "wear": [["glasses", Color.WHITE], ["coat", Color(0.36, 0.29, 0.22)]]},
	"arjun": {"hair": ["hair_short", BLACK], "jacket": Color(0.50, 0.24, 0.08), "skin": Color(0.55, 0.36, 0.25), "pants": Color(0.2, 0.2, 0.24), "scarf": Color(0.12, 0.28, 0.25), "wear": [["beanie", Color(0.30, 0.08, 0.07)], ["beard", BLACK]]},
}

var look: Dictionary = {}
var style_id := ""

func _init(look_in: Dictionary = {}, id := "") -> void:
	look = look_in
	style_id = id

func _dress() -> void:
	var h := float(look.get("height", 1.0))
	scale = Vector3(h, h, h)
	var st: Dictionary = STYLES.get(style_id, {})
	if st.is_empty():
		st = _style_from_look()
	skin_color = st["skin"]
	pants_color = st["pants"]
	var hair := _basics(st["hair"][1])
	if st["hair"][0] != "":
		rig.wear(st["hair"][0], hair)
	jacket_mat = rig.material(st["jacket"], 0.85, 0.12)
	rig.wear("jacket", jacket_mat)
	if st.has("scarf"):
		scarf_mat = rig.material(st["scarf"], 0.95, 0.18)
		rig.wear("scarf", scarf_mat)
	for w in st["wear"]:
		var hard: bool = w[0] in ["glasses", "phones", "mic", "goggles", "stethoscope"]
		rig.wear(w[0], rig.material(w[1], 0.35 if hard else 0.88, 0.0 if hard else 0.12), not hard)
		if w[0] == "cane":
			rig.still_right_arm = true

func _style_from_look() -> Dictionary:
	var wear := []
	var hat: String = {"beanie": "beanie", "cap": "flatcap", "wide": "widehat", "headphones": "phones"}.get(String(look.get("hat", "none")), "")
	if hat != "":
		wear.append([hat, Color.WHITE if hat == "phones" else look.get("hat_color", Color(0.2, 0.2, 0.24))])
	var extra := String(look.get("extra", ""))
	if extra in ["coat", "goggles", "satchel", "vest", "cane"]:
		wear.append([extra, _dye(look.get("jacket", Color.GRAY)) if extra == "coat" else Color.WHITE])
	return {"hair": ["hair_short", BLACK], "jacket": _dye(look.get("jacket", Color(0.4, 0.4, 0.45))), "skin": look.get("skin", Color(0.7, 0.52, 0.4)),
		"pants": look.get("pants", Color(0.22, 0.22, 0.24)), "scarf": _dye(look.get("scarf", Color(0.3, 0.3, 0.3))), "wear": wear}

func apply_cosmetics() -> void:
	pass
