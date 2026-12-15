## A survivor built from the same primitives as the player, with its own
## colours, height and a role accessory so each one reads at a glance.
## look: {jacket, pants, skin, scarf: Color; hat: "beanie"|"cap"|"wide"|"headphones"|"none";
##        height: float; extra: "coat"|"armband"|"goggles"|"satchel"|"vest"|"cane"}
class_name NpcModel
extends PlayerModel

var look: Dictionary = {}

func _init(look_in: Dictionary = {}) -> void:
	look = look_in
	gear = false
	skin_color = look.get("skin", Color(0.7, 0.52, 0.4))
	pants_color = look.get("pants", Color(0.22, 0.22, 0.24))

func _ready() -> void:
	super._ready()
	var h := float(look.get("height", 1.0))
	scale = Vector3(h, h, h)
	var hat := String(look.get("hat", "none"))
	beanie.visible = hat == "beanie"
	match hat:
		"cap":
			var c := CylinderMesh.new()
			c.top_radius = 0.17
			c.bottom_radius = 0.18
			c.height = 0.1
			add_part(c, look.get("hat_color", Color(0.15, 0.25, 0.45)), Vector3(0, 1.95, 0))
			var brim := BoxMesh.new()
			brim.size = Vector3(0.26, 0.02, 0.16)
			add_part(brim, look.get("hat_color", Color(0.15, 0.25, 0.45)), Vector3(0, 1.91, -0.2))
		"wide":
			var c := CylinderMesh.new()
			c.top_radius = 0.34
			c.bottom_radius = 0.34
			c.height = 0.03
			add_part(c, look.get("hat_color", Color(0.35, 0.27, 0.18)), Vector3(0, 1.93, 0))
			var crown := CylinderMesh.new()
			crown.top_radius = 0.14
			crown.bottom_radius = 0.17
			crown.height = 0.16
			add_part(crown, look.get("hat_color", Color(0.35, 0.27, 0.18)), Vector3(0, 2.02, 0))
		"headphones":
			var band := TorusMesh.new()
			band.inner_radius = 0.17
			band.outer_radius = 0.2
			add_part(band, Color(0.1, 0.1, 0.12), Vector3(0, 1.86, 0), Vector3(0, 0, PI / 2))
			for sx in [-0.19, 0.19]:
				var cup := CylinderMesh.new()
				cup.top_radius = 0.07
				cup.bottom_radius = 0.07
				cup.height = 0.06
				add_part(cup, Color(0.12, 0.12, 0.14), Vector3(sx, 1.82, 0), Vector3(0, 0, PI / 2))
	match String(look.get("extra", "")):
		"coat":
			var coat := CylinderMesh.new()
			coat.top_radius = 0.29
			coat.bottom_radius = 0.33
			coat.height = 0.6
			add_part(coat, look.get("jacket", Color(0.9, 0.9, 0.9)), Vector3(0, 0.95, 0))
		"armband":
			var band := CylinderMesh.new()
			band.top_radius = 0.08
			band.bottom_radius = 0.08
			band.height = 0.08
			add_part(band, Color(0.85, 0.1, 0.1), Vector3(0, -0.15, 0)).reparent(arm_l, false)
		"goggles":
			var g := BoxMesh.new()
			g.size = Vector3(0.26, 0.07, 0.05)
			add_part(g, Color(0.2, 0.6, 0.7), Vector3(0, 1.86, -0.15), Vector3.ZERO, true)
		"satchel":
			var s := BoxMesh.new()
			s.size = Vector3(0.3, 0.3, 0.12)
			add_part(s, Color(0.4, 0.28, 0.16), Vector3(0.28, 1.0, -0.05))
		"vest":
			var v := CapsuleMesh.new()
			v.radius = 0.285
			v.height = 0.55
			add_part(v, Color(0.9, 0.75, 0.1), Vector3(0, 1.3, 0))
		"cane":
			var c := CylinderMesh.new()
			c.top_radius = 0.02
			c.bottom_radius = 0.02
			c.height = 0.95
			add_part(c, Color(0.3, 0.2, 0.12), Vector3(0.3, 0.48, -0.1))

func apply_cosmetics() -> void:
	jacket_mat.albedo_color = look.get("jacket", Color(0.4, 0.4, 0.45))
	jacket_mat.roughness = 0.8
	scarf_mat.albedo_color = look.get("scarf", Color(0.3, 0.3, 0.3))
