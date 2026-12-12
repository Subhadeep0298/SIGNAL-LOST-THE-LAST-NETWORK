## Procedural surface textures: concrete, asphalt, brick, wood and metal.
## Every texture is generated from noise when the game starts, so surfaces get
## grain, bumps and wet patches without adding image files to the build.
## Materials use world triplanar mapping, so primitives and merged meshes
## need no UVs.
class_name SurfaceKit
extends RefCounted

const SIZE := 256

## kind -> {albedo, normal, rough, scale, normal_scale}
static var _cache: Dictionary = {}

## Which material keys get which surface. Facades share the concrete look.
const KINDS := {
	"ws_floor": "concrete", "concrete": "concrete", "sidewalk": "pavers",
	"ws_wall": "plaster", "store": "plaster", "signboard": "metal",
	"ws_brick": "brick", "asphalt": "asphalt", "wood": "wood",
	"desk": "wood", "crate": "wood", "crate2": "wood", "counter": "wood",
	"metal": "metal", "steel": "metal", "shutter": "shutter", "cabinet": "metal",
	"locker": "metal", "dumpster": "metal", "barrel": "metal", "pole": "wood",
}

static func kind_for(key: String) -> String:
	if KINDS.has(key):
		return KINDS[key]
	if key.begins_with("facade_"):
		return "plaster"
	return ""

## Adds textures for `kind` to `m`. `detail` false keeps only the colour grain
## (Low graphics quality): one texture fetch set instead of three.
static func dress(m: StandardMaterial3D, kind: String, detail := true) -> void:
	var t := _build_kind(kind)
	if t.is_empty():
		return
	if not m.has_meta("base_color"):
		m.set_meta("base_color", m.albedo_color)
		m.set_meta("base_rough", m.roughness)
	# Texture values sit below 1.0, so lift the base colour to keep brightness.
	var c: Color = m.get_meta("base_color")
	m.albedo_color = Color(minf(c.r * 1.18, 1.0), minf(c.g * 1.18, 1.0), minf(c.b * 1.18, 1.0), c.a)
	m.albedo_texture = t["albedo"]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * float(t["scale"])
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.normal_enabled = detail
	m.normal_texture = t["normal"] if detail else null
	m.normal_scale = float(t["normal_scale"])
	m.roughness_texture = t["rough"] if detail else null
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

## Wetness 0..1: rain makes rough surfaces glossy, most of all in the puddle
## patches the roughness texture marks.
static func set_wet(m: StandardMaterial3D, wet: float) -> void:
	if not m.has_meta("base_rough"):
		return
	var r: float = m.get_meta("base_rough")
	m.roughness = lerpf(r, minf(r, 0.32), wet)
	var c: Color = m.get_meta("base_color")
	var k := lerpf(1.18, 0.95, wet)   # wet surfaces read darker
	m.albedo_color = Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), c.a)

static func _build_kind(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var height: Image
	var tint: Image
	var rough: Image
	var scale := 0.25
	var nscale := 0.6
	match kind:
		"concrete":
			height = _mix(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5, 11), _noise(FastNoiseLite.TYPE_VALUE, 0.18, 1, 12), 0.25)
			tint = _levels(height, 0.78, 1.0)
			rough = _levels(_noise(FastNoiseLite.TYPE_SIMPLEX, 0.01, 3, 13), 0.55, 1.0)
			scale = 0.22
			nscale = 0.35
		"plaster":
			height = _mix(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 4, 21), _streaks(_noise(FastNoiseLite.TYPE_SIMPLEX, 0.03, 3, 22), true), 0.45)
			tint = _levels(height, 0.74, 1.0)
			rough = _levels(height, 0.8, 1.0)
			scale = 0.18
			nscale = 0.3
		"asphalt":
			var grain := _noise(FastNoiseLite.TYPE_SIMPLEX, 0.09, 2, 31)
			var cracks := _cracks(32)
			height = _mix(grain, cracks, 0.55)
			tint = _levels(_mix(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.015, 4, 33), cracks, 0.4), 0.7, 1.0)
			# Low patches hold water: dark in the roughness map = glossy puddles.
			rough = _threshold(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 3, 34), 0.42, 0.62, 0.25, 1.0)
			scale = 0.2
			nscale = 0.35
		"pavers":
			height = _tiles(4, 4, 0.04, 41, false)
			tint = _levels(_mix(height, _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.03, 3, 42), 0.5), 0.72, 1.0)
			rough = _threshold(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 3, 43), 0.45, 0.6, 0.35, 1.0)
			scale = 0.5
			nscale = 0.8
		"brick":
			height = _tiles(8, 4, 0.07, 51, true)
			tint = _levels(_mix(height, _noise(FastNoiseLite.TYPE_VALUE, 0.25, 2, 52), 0.3), 0.55, 1.0)
			rough = _levels(height, 0.85, 1.0)
			scale = 0.4
			nscale = 1.0
		"wood":
			height = _streaks(_noise(FastNoiseLite.TYPE_SIMPLEX, 0.02, 4, 61), false)
			tint = _levels(height, 0.68, 1.0)
			rough = _levels(height, 0.75, 1.0)
			scale = 0.7
			nscale = 0.35
		"metal":
			height = _mix(_streaks(_noise(FastNoiseLite.TYPE_VALUE, 0.3, 2, 71), true), _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 3, 72), 0.5)
			tint = _levels(height, 0.82, 1.0)
			# Scuffs and grime: rougher patches.
			rough = _levels(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.025, 4, 73), 0.55, 1.0)
			scale = 0.5
			nscale = 0.25
		"shutter":
			height = _ribs(16)
			tint = _levels(_mix(height, _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.03, 3, 81), 0.5), 0.7, 1.0)
			rough = _levels(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.03, 3, 82), 0.6, 1.0)
			scale = 0.6
			nscale = 1.0
		_:
			_cache[kind] = {}
			return {}
	var normal := height.duplicate()
	normal.bump_map_to_normal_map(4.0)
	var out := {
		"albedo": _tex(tint), "normal": _tex(normal), "rough": _tex(rough),
		"scale": scale, "normal_scale": nscale,
	}
	_cache[kind] = out
	return out

# ------------------------------------------------------------ image helpers

static func _noise(type: int, freq: float, octaves: int, seed_v: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.fractal_octaves = octaves
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.seed = seed_v
	var img := n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	img.convert(Image.FORMAT_L8)
	return img

static func _tex(img: Image) -> ImageTexture:
	var i := img.duplicate()
	if i.get_format() == Image.FORMAT_L8:
		i.convert(Image.FORMAT_RGB8)
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)

static func _mix(a: Image, b: Image, t: float) -> Image:
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	var da := a.get_data()
	var db := b.get_data()
	var d := PackedByteArray()
	d.resize(da.size())
	for i in da.size():
		d[i] = int(lerpf(da[i], db[i], t))
	out.set_data(SIZE, SIZE, false, Image.FORMAT_L8, d)
	return out

## Remaps 0..255 to lo..hi (as 0..1 brightness).
static func _levels(src: Image, lo: float, hi: float) -> Image:
	var d := src.get_data()
	for i in d.size():
		d[i] = int(255.0 * lerpf(lo, hi, d[i] / 255.0))
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	out.set_data(SIZE, SIZE, false, Image.FORMAT_L8, d)
	return out

## Smoothstep between e0 and e1, mapped to lo..hi.
static func _threshold(src: Image, e0: float, e1: float, lo: float, hi: float) -> Image:
	var d := src.get_data()
	for i in d.size():
		d[i] = int(255.0 * lerpf(lo, hi, smoothstep(e0, e1, d[i] / 255.0)))
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	out.set_data(SIZE, SIZE, false, Image.FORMAT_L8, d)
	return out

## Stretches noise along one axis: wood grain or brushed metal.
static func _streaks(src: Image, horizontal: bool) -> Image:
	var img := src.duplicate()
	if horizontal:
		img.crop(SIZE, 8)
	else:
		img.crop(8, SIZE)
	img.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return img

## Thin dark lines along cellular cell borders: cracks in asphalt.
static func _cracks(seed_v: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.frequency = 0.018
	n.seed = seed_v
	var img := n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	img.convert(Image.FORMAT_L8)
	return _threshold(img, 0.02, 0.12, 0.35, 0.75)

## Running-bond bricks (offset rows) or square pavers with mortar joints.
static func _tiles(cols: int, rows: int, joint: float, seed_v: int, offset_rows: bool) -> Image:
	const S := SIZE / 2   # drawn at half size and scaled up: a quarter of the work
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var shades := []
	for i in cols * rows * 2:
		shades.append(rng.randf_range(0.55, 0.9))
	var d := PackedByteArray()
	d.resize(S * S)
	for y in S:
		var fy := float(y) / S * rows
		var row := int(fy)
		var ly := fy - row
		for x in S:
			var fx := float(x) / S * cols + (0.5 if offset_rows and row % 2 == 1 else 0.0)
			var col := int(fx) % cols
			var lx: float = fx - floor(fx)
			var edge := minf(minf(lx, 1.0 - lx) * rows / cols * 2.0, minf(ly, 1.0 - ly))
			var v: float = shades[row * cols + col]
			if edge < joint:
				v = 0.25
			elif edge < joint * 1.8:
				v = lerpf(0.25, v, (edge - joint) / (joint * 0.8))
			d[y * S + x] = int(v * 255.0)
	var out := Image.create(S, S, false, Image.FORMAT_L8)
	out.set_data(S, S, false, Image.FORMAT_L8, d)
	out.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return out

## Horizontal ribs of a roller shutter.
static func _ribs(count: int) -> Image:
	var d := PackedByteArray()
	d.resize(SIZE * SIZE)
	for y in SIZE:
		var v := 0.5 + 0.5 * sin(float(y) / SIZE * count * TAU)
		for x in SIZE:
			d[y * SIZE + x] = int(255.0 * (0.35 + 0.6 * v))
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	out.set_data(SIZE, SIZE, false, Image.FORMAT_L8, d)
	return out
