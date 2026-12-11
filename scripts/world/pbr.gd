## Physically based surface library: turns the generated texture sets in
## assets/textures (tools/gen_textures.py) into ORM materials with world-space
## triplanar mapping, so merged static geometry keeps a consistent texel
## density without hand-made UVs. Quality tiers strip maps for weak GPUs.
extends RefCounted

const TEX_DIR := "res://assets/textures/"

## set name -> [metres per tile, neutral albedo brightness of the texture]
## The neutral value lets callers pass the colour they want and get it back
## on average, with the texture only adding detail.
const SETS := {
	"concrete": [3.0, 0.6],
	"brick": [1.4, 0.0],
	"asphalt": [5.0, 0.0],
	"paving": [2.4, 0.48],
	"wood": [1.2, 0.0],
	"painted_metal": [1.6, 0.74],
	"steel": [1.5, 0.66],
	"facade": [4.0, 0.62],
	"corrugated": [1.6, 0.62],
	"fabric": [0.4, 0.78],
	"plastic": [1.0, 0.78],
	"rusty": [1.2, 0.0],
}

static var _tex_cache: Dictionary = {}
## every material made here, so quality changes can strip or restore maps
static var all: Array = []

static func tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		_tex_cache[name] = load(TEX_DIR + name + ".png")
	return _tex_cache[name]

## A textured material. `color` is the average colour wanted; sets whose
## neutral value is 0 carry their own colour and treat `color` as a tint.
static func make(set_name: String, color: Color, rough := 1.0, metal := 0.0, world := true, scale_mul := 1.0) -> ORMMaterial3D:
	var info: Array = SETS[set_name]
	var m := ORMMaterial3D.new()
	var neutral: float = info[1]
	if neutral > 0.0:
		m.albedo_color = Color(minf(color.r / neutral, 1.6), minf(color.g / neutral, 1.6), minf(color.b / neutral, 1.6), color.a)
	else:
		m.albedo_color = color
	m.albedo_texture = tex(set_name + "_albedo")
	m.normal_enabled = true
	m.normal_texture = tex(set_name + "_normal")
	m.orm_texture = tex(set_name + "_orm")
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_triplanar_sharpness = 4.0
	var s: float = 1.0 / (float(info[0]) * scale_mul)
	m.uv1_scale = Vector3(s, s, s)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set_meta("pbr_set", set_name)
	all.append(m)
	return m

## Chooses a surface for a legacy material key used by the world builder.
static func set_for_key(key: String) -> String:
	var rules := [
		["crate_cardboard", "plastic"], ["plastic", "plastic"], ["painted", "painted_metal"],
		["ws_floor", "concrete"], ["concrete", "concrete"], ["sidewalk", "paving"],
		["asphalt", "asphalt"], ["ws_brick", "brick"], ["facade", "facade"],
		["ws_wall", "facade"], ["store", "facade"], ["shutter", "corrugated"],
		["awning", "fabric"], ["blanket", "fabric"], ["pillow", "fabric"],
		["steel", "rusty"], ["barrel", "rusty"], ["dumpster", "painted_metal"],
		["wood", "wood"], ["peg", "wood"], ["cork", "wood"], ["crate", "wood"],
		["counter", "wood"], ["pole", "wood"], ["metal", "steel"], ["can", "steel"],
		["van", "painted_metal"], ["car", "painted_metal"], ["locker", "painted_metal"],
		["cabinet", "painted_metal"], ["jbox", "painted_metal"], ["gen", "painted_metal"],
		["inverter", "painted_metal"], ["drawer", "painted_metal"], ["desk", "painted_metal"],
		["psu", "painted_metal"], ["fgen", "painted_metal"], ["scope", "painted_metal"],
		["solder", "plastic"], ["dmm", "plastic"], ["rack", "painted_metal"],
		["battery", "plastic"], ["dark", "plastic"], ["cone", "plastic"],
		["boxes", "fabric"], ["paper", "fabric"], ["poster", "fabric"], ["signboard", "painted_metal"],
		["cable", "plastic"], ["coax", "plastic"], ["tool", "plastic"], ["knob", "plastic"],
		["panel", "painted_metal"], ["bboard", "plastic"],
	]
	for r in rules:
		if key.begins_with(r[0]):
			return r[1]
	return ""

## Quality 0 keeps only the albedo map (one triplanar fetch), 1+ uses the full set.
static func apply_quality(q: int) -> void:
	for m in all:
		if not is_instance_valid(m):
			continue
		var full: bool = q >= 1
		m.normal_enabled = full
		var set_name: String = m.get_meta("pbr_set")
		m.orm_texture = tex(set_name + "_orm") if full else null
