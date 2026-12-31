## Builds the playable area: the workshop interior and the street outside.
## Everything is constructed from primitives so the build stays tiny and
## mobile-friendly; dynamic visuals react to power, weather and story flags.
class_name World
extends Node3D

const FlickerLight = preload("res://scripts/world/flicker_light.gd")
const BlinkLight = preload("res://scripts/world/blink_light.gd")
const FlickerSpot = preload("res://scripts/world/flicker_spot.gd")
const PBR = preload("res://scripts/world/pbr.gd")
const PostFX = preload("res://scripts/world/post_fx.gd")
const Props = preload("res://scripts/world/props.gd")
const LAB_HATCH := Vector3(0.6, 0, 3.3)

var env: Environment
var moon: DirectionalLight3D
var rain: CPUParticles3D
var interactables: Dictionary = {}
var _mats: Dictionary = {}

# Dynamic visuals
var _workshop_lights: Array = []     # lights that need power
var _screens: Array = []             # emissive materials of screens that need power
var _power_leds: Array = []          # [material, on_color, off_color]
var _tower_status_mat: StandardMaterial3D
var _yagi_node: Node3D
var _tower_beacon: OmniLight3D
var _emergency_light: OmniLight3D
var _lightning_t := 8.0
var _spark: CPUParticles3D
var _spark_t := 3.0
var _spark_light: OmniLight3D
var post_fx: CanvasLayer
var props
var splashes: CPUParticles3D
const WET_SETS := ["asphalt", "paving", "concrete", "painted_metal", "corrugated", "rusty", "facade", "brick", "steel"]
var _shared: Dictionary = {}
var _shadow_t := 0.0
const SHADOWED_LAMPS := 1         # share key + root -> shared vertex-colour material
var _shadow_lights: Array = []       # lights that cast shadows on High
var _volumetrics: Array = []         # fake light shafts (hidden on Low)
var _wet_mats: Array = []            # [material, dry roughness] darkened & glossier in rain
var _high_only: Array = []           # detail nodes shown on High only
var _reflections: Array = []         # wet-ground light reflection materials
var _powered_fx: Array = []
var _props_lamp_fx: Array = []       # street lamp heads, dressed by Props
# Premium visuals
var follow: Node3D                   # the player: rain splashes and dust follow it
var _splash: CPUParticles3D
var _dust: CPUParticles3D
var _dressed: Array = []             # [material, kind] given procedural surfaces
var _wet_keys := ["asphalt", "sidewalk", "concrete", "marking", "dumpster", "barrel"]
var _cones_ws: Array = []            # light shafts under workshop lamps (need power)
var _flicker_cones: Array = []       # [material, light, base alpha]
var _wet := 0.0
# Day and night (0.9)
var _sky_m: ProceduralSkyMaterial
var _cycle_t := 0.0
var _sky_pushed: Array = []          # sky colours last sent to the GPU
## Underground (lab annex, dark districts): always the night palette.
var underground := false
## What the sky light and ambient are now; lightning flashes return here.
var cycle_light := 0.32
var cycle_ambient := 0.5
var sky_pushes := 0                  # how often the sky re-baked (tests watch the cost)
var _street_lamps: Array = []        # [FlickerLight, head material, index]
var _on_air: Node3D
const DEAD_LAMPS := [2, 4]           # out until the street lights are restored
const FLICKER_LAMP := 1

func _ready() -> void:
	PBR.all.clear()
	props = Props.new(self)
	_build_environment()
	_build_workshop()
	_build_outside()
	_build_rain()
	props.build()
	post_fx = PostFX.new()
	add_child(post_fx)
	_build_atmosphere()
	_dress_surfaces()
	# Static batching: merge primitives per material and 8 m cell to cut
	# draw calls while keeping lights local (mobile caps lights per mesh).
	_merge_static(get_node("Workshop"))
	_merge_static(get_node("Street"))
	_merge_static(get_node("DetailHigh"))
	for n in get_node("DetailHigh").find_children("*", "GeometryInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n in get_node("FX").find_children("*", "GeometryInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The moon can't shadow the interior meaningfully: skip it in the shadow pass.
	for n in get_node("Workshop").find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	EventBus.power_changed.connect(_refresh_power)
	EventBus.flag_set.connect(func(_f): _refresh_flags())
	EventBus.weather_changed.connect(_on_weather)
	EventBus.game_loaded.connect(func(): _refresh_power(); _refresh_flags(); refresh_npcs())
	EventBus.npcs_changed.connect(refresh_npcs)
	EventBus.flag_set.connect(func(_f): refresh_npcs())
	EventBus.objective_changed.connect(refresh_npcs)
	Settings.changed.connect(apply_quality)
	apply_quality()
	_refresh_power()
	_refresh_flags()
	_on_weather(ResourceManager.weather)
	refresh_npcs()
	update_cycle(true)

# ---------------------------------------------------------------- helpers

func mat(key: String, color: Color, rough := 0.8, metal := 0.0, emission := Color.BLACK, e_energy := 0.0) -> BaseMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var set_name := PBR.set_for_key(key) if color.a > 0.99 else ""
	if set_name != "":
		var pm: BaseMaterial3D
		if SurfaceKit.kind_for(key) != "":
			var surface := StandardMaterial3D.new()
			surface.albedo_color = color
			surface.roughness = clampf(rough + 0.15, 0.0, 1.0)
			surface.metallic = metal
			surface.set_meta("pbr_set", set_name)
			pm = surface
		else:
			pm = PBR.make(set_name, color, clampf(rough + 0.15, 0.0, 1.0), metal)
		if e_energy > 0.0:
			pm.emission_enabled = true
			pm.emission = emission
			pm.emission_energy_multiplier = e_energy
		else:
			# Static batching folds every material of the same surface type into
			# one shared material, carrying this colour as a vertex colour.
			pm.set_meta("share", "%s_%.1f_%.2f" % [set_name, pm.roughness, metal])
			pm.set_meta("tint", color)
		_mats[key] = pm
		return pm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if e_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = e_energy
	_mats[key] = m
	return m

func emissive(color: Color, energy := 2.0, unique := false) -> StandardMaterial3D:
	var key := "em_%s_%.2f" % [color.to_html(), energy]
	if not unique and _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.3)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if not unique:
		_mats[key] = m
	return m

func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, collide := false, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi

func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, collide := false, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi

func omni(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float, script_res: Script = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	if script_res:
		l.set_script(script_res)
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.2
	if script_res == FlickerLight:
		l.base_energy = energy
	parent.add_child(l)
	return l

func label3d(parent: Node3D, text: String, pos: Vector3, color: Color, size := 32, rot_y := 0.0, emissive_text := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 0
	l.shaded = not emissive_text
	l.double_sided = false
	parent.add_child(l)
	return l

func add_interactable(id: String, prompt: String, pos: Vector3, radius := 1.9) -> Interactable:
	var it := Interactable.new()
	it.id = id
	it.prompt = prompt
	it.radius = radius
	it.position = pos
	add_child(it)
	interactables[id] = it
	return it

func wall_block(parent: Node3D, from: Vector3, to: Vector3, m: Material) -> void:
	var size := (to - from).abs()
	box(parent, size, (from + to) * 0.5, m, true)

func _merge_static(root: Node3D, cell := 12.0) -> void:
	var groups := {}
	var mats := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.material_override == null or mi.mesh == null:
			continue
		if _yagi_node and _yagi_node.is_ancestor_of(mi):
			continue
		if mi.is_in_group("no_merge"):
			continue
		var gp := mi.global_position
		var m: Material = mi.material_override
		var mkey: String = str(m.get_instance_id())
		if m.has_meta("share"):
			mkey = "%s@%s" % [m.get_meta("share"), root.name]
			m = _shared_material(mkey, m)
		var key := "%s_%d_%d" % [mkey, int(floor(gp.x / cell)), int(floor(gp.z / cell))]
		if not groups.has(key):
			groups[key] = []
			mats[key] = m
		groups[key].append(mi)
	for key in groups.keys():
		var list: Array = groups[key]
		var shared: bool = mats[key].has_meta("shared")
		if list.size() < 2 and not shared:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi in list:
			var xf: Transform3D = root.global_transform.affine_inverse() * mi.global_transform
			if shared:
				# Bake the object's colour into vertex colours.
				var arrays: Array = mi.mesh.surface_get_arrays(0)
				var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var cols := PackedColorArray()
				cols.resize(count)
				cols.fill(mi.material_override.get_meta("tint"))
				arrays[Mesh.ARRAY_COLOR] = cols
				var tmp := ArrayMesh.new()
				tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				st.append_from(tmp, 0, xf)
			else:
				st.append_from(mi.mesh, 0, xf)
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		merged.material_override = mats[key]
		# Flat pieces (ground tiles, kerbs, litter, markings) never need to cast.
		if merged.mesh.get_aabb().size.y < 0.35:
			merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(merged)
		for mi in list:
			for c in mi.get_children():
				if c is StaticBody3D:
					c.reparent(root, true)
			mi.queue_free()

func _shared_material(key: String, proxy: BaseMaterial3D) -> BaseMaterial3D:
	if _shared.has(key):
		return _shared[key]
	var set_name: String = proxy.get_meta("pbr_set")
	var m: ORMMaterial3D = PBR.make(set_name, Color.WHITE, proxy.roughness, proxy.metallic)
	var neutral: float = PBR.SETS[set_name][1]
	var k := 1.0 / neutral if neutral > 0.0 else 1.0
	m.albedo_color = Color(k, k, k)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.set_meta("shared", true)
	_shared[key] = m
	if set_name in WET_SETS and not key.ends_with("@Workshop"):
		_wet_mats.append([m, m.roughness, m.albedo_color])
	return m

# ---------------------------------------------------------------- environment

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	# The day cycle adjusts this base palette and only rebakes changed colours.
	var sky_m := ProceduralSkyMaterial.new()
	_sky_m = sky_m
	sky_m.sky_top_color = Color(0.07, 0.08, 0.12)
	sky_m.sky_horizon_color = Color(0.3, 0.22, 0.24)
	sky_m.sky_curve = 0.12
	sky_m.ground_bottom_color = Color(0.02, 0.025, 0.035)
	sky_m.ground_horizon_color = Color(0.2, 0.15, 0.16)
	sky_m.ground_curve = 0.08
	sky_m.sun_angle_max = 0.0
	sky_m.sky_energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.52)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.13, 0.17, 0.26)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.0
	env.fog_density = 0.012
	env.fog_sky_affect = 1.0
	env.fog_height = 1.5
	env.fog_height_density = 0.04
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.85
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in 7:
		env.set_glow_level(i, [0.0, 1.0, 0.8, 1.0, 0.6, 0.3, 0.0][i])
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.15
	we.environment = env
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, -30, 0)
	moon.light_color = Color(0.55, 0.65, 0.9)
	moon.light_energy = 0.4
	moon.shadow_enabled = false
	moon.shadow_blur = 1.5
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(moon)

func apply_quality() -> void:
	var q := Settings.graphics_quality
	PBR.apply_quality(q)
	# The Compatibility renderer draws shadowed lights in an extra pass per
	# object, which tripled draw calls on Medium; shadows are a High feature.
	moon.shadow_enabled = q >= 2
	moon.directional_shadow_max_distance = 24.0
	env.glow_enabled = q >= 1
	env.adjustment_enabled = q >= 1
	_apply_fog()
	if rain:
		rain.amount = [350, 1100, 2200][q]
	if splashes:
		splashes.visible = q >= 1
		splashes.amount = [40, 140, 260][q]
	_shadow_t = 0.0
	if q < 2:
		for l in _shadow_lights:
			l.shadow_enabled = false
	for v in _volumetrics:
		v.visible = q >= 1
	for n in _high_only:
		n.visible = q >= 2
	if post_fx:
		post_fx.apply_quality(q)
	if _emergency_light:
		_refresh_power()
	get_viewport().scaling_3d_scale = [0.7, 0.85, 1.0][q]
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if q < 2 else Viewport.MSAA_4X
	get_viewport().anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X][q]
	# Bloom spreads wider on High; Low keeps only the colour grain on surfaces.
	env.set_glow_level(5, 0.6 if q >= 2 else 0.0)
	env.adjustment_enabled = q >= 1
	for d in _dressed:
		SurfaceKit.dress(d[0], d[1], q >= 1)
		if _wet_keys.has(d[0].get_meta("surface_key", "")):
			SurfaceKit.set_wet(d[0], _wet)
	for c in _cones_ws + _street_cones():
		c.visible = q >= 1 and (not _cones_ws.has(c) or ResourceManager.circuit_on("lights"))
	if _splash:
		_splash.amount = [16, 48, 96][q]
	if _dust:
		_dust.visible = q >= 1

func _street_cones() -> Array:
	return get_tree().get_nodes_in_group("light_cone_street")

## Procedural concrete, brick, asphalt, wood and metal on the shared materials.
func _dress_surfaces() -> void:
	for key in _mats.keys():
		var kind := SurfaceKit.kind_for(key)
		if kind == "":
			continue
		if not _mats[key] is StandardMaterial3D:
			continue
		var m: StandardMaterial3D = _mats[key]
		m.set_meta("surface_key", key)
		SurfaceKit.dress(m, kind, Settings.graphics_quality >= 1)
		_dressed.append([m, kind])

## A soft cone of light under a lamp: fakes light scattering in rain and dust.
func light_cone(parent: Node3D, top: Vector3, height: float, radius: float, color: Color, alpha: float, unique := false) -> MeshInstance3D:
	var key := "cone_%s_%.2f" % [color.to_html(), alpha]
	var m: StandardMaterial3D = null if unique else _mats.get(key)
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.disable_fog = true
		m.albedo_color = Color(color.r, color.g, color.b, alpha)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.45))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		gt.height = 64
		m.albedo_texture = gt
		if not unique:
			_mats[key] = m
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.08
	cm.bottom_radius = radius
	cm.height = height
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 16
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = top - Vector3(0, height * 0.5, 0)
	mi.add_to_group("no_merge")
	parent.add_child(mi)
	return mi

## Rain splashes and drifting dust around the player, and wet-street sheen.
func _build_atmosphere() -> void:
	_splash = CPUParticles3D.new()
	_splash.local_coords = false
	_splash.emitting = false
	_splash.amount = 48
	_splash.lifetime = 0.35
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_splash.emission_box_extents = Vector3(9, 0, 7)
	_splash.direction = Vector3.UP
	_splash.spread = 35
	_splash.initial_velocity_min = 0.8
	_splash.initial_velocity_max = 1.8
	_splash.gravity = Vector3(0, -9.8, 0)
	# Particle size lives in the quad itself: per-particle scale is not
	# reliable for billboards on every renderer.
	_splash.scale_amount_min = 0.6
	_splash.scale_amount_max = 1.2
	var sq := QuadMesh.new()
	sq.size = Vector2(0.05, 0.05)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.75, 0.85, 1.0, 0.55)
	sq.material = sm
	_splash.mesh = sq
	add_child(_splash)
	# Dust motes in the workshop air, lit by the lamps.
	_dust = CPUParticles3D.new()
	_dust.position = Vector3(0, 1.8, 0)
	_dust.amount = 60
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(7.5, 1.6, 5.5)
	_dust.direction = Vector3(1, 0.2, 0)
	_dust.spread = 180
	_dust.initial_velocity_min = 0.02
	_dust.initial_velocity_max = 0.08
	_dust.gravity = Vector3(0, -0.005, 0)
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.2
	var dq := QuadMesh.new()
	dq.size = Vector2(0.02, 0.02)
	var dm := StandardMaterial3D.new()
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.92, 0.8, 0.5)
	dm.emission_enabled = true
	dm.emission = Color(1.0, 0.85, 0.6)
	dm.emission_energy_multiplier = 0.6
	dq.material = dm
	_dust.mesh = dq
	add_child(_dust)

# ---------------------------------------------------------------- workshop

func _build_workshop() -> void:
	var ws := Node3D.new()
	ws.name = "Workshop"
	add_child(ws)
	var floor_m := mat("ws_floor", Color(0.22, 0.21, 0.2), 0.85)
	var wall_m := mat("ws_wall", Color(0.3, 0.33, 0.38), 0.9)
	var brick_m := mat("ws_brick", Color(0.36, 0.24, 0.2), 0.95)
	var wood_m := mat("wood", Color(0.42, 0.29, 0.18), 0.7)
	var metal_m := mat("metal", Color(0.45, 0.48, 0.52), 0.45, 0.6)
	var dark_m := mat("dark", Color(0.08, 0.09, 0.1), 0.6, 0.2)

	# Floor (concrete) with painted safety lines
	box(ws, Vector3(16.4, 0.2, 12.4), Vector3(0, -0.1, 0), floor_m, true)
	box(ws, Vector3(0.08, 0.01, 11.5), Vector3(-4.6, 0.005, 0.3), mat("paint_y", Color(0.8, 0.65, 0.1), 0.7))
	box(ws, Vector3(0.08, 0.01, 11.5), Vector3(3.2, 0.005, 0.3), mat("paint_y", Color(0.8, 0.65, 0.1), 0.7))
	# Walls: west, east, north (with doorway), low south wall so the camera sees in.
	wall_block(ws, Vector3(-8.2, 0, -6.2), Vector3(-7.8, 4.0, 6.2), brick_m)
	wall_block(ws, Vector3(7.8, 0, -6.2), Vector3(8.2, 4.0, 6.2), brick_m)
	wall_block(ws, Vector3(-8.2, 0, -6.2), Vector3(-1.2, 4.0, -5.8), wall_m)
	wall_block(ws, Vector3(1.2, 0, -6.2), Vector3(8.2, 4.0, -5.8), wall_m)
	wall_block(ws, Vector3(-1.2, 3.0, -6.2), Vector3(1.2, 4.0, -5.8), wall_m)
	# Roller shutter, half open
	box(ws, Vector3(2.4, 0.9, 0.12), Vector3(0, 2.55, -6.0), mat("shutter", Color(0.5, 0.52, 0.5), 0.5, 0.5))
	wall_block(ws, Vector3(-8.2, 0, 5.8), Vector3(8.2, 0.9, 6.2), wall_m)
	# Windows in the north wall glowing with the blue street light
	for wx in [-5.5, 4.0]:
		box(ws, Vector3(1.6, 1.0, 0.05), Vector3(wx, 2.4, -5.76), emissive(Color(0.25, 0.45, 0.75), 0.7))
		box(ws, Vector3(1.7, 0.08, 0.15), Vector3(wx, 1.88, -5.72), dark_m)
	# Pipes & cable trays along the walls
	cyl(ws, 0.06, 15.6, Vector3(0, 3.6, -5.6), metal_m).rotation_degrees.z = 90
	cyl(ws, 0.05, 11.6, Vector3(7.55, 3.5, 0), metal_m).rotation_degrees.x = 90
	box(ws, Vector3(0.4, 0.05, 11.0), Vector3(-7.4, 3.3, 0), dark_m)

	# Ceiling lamps (need power)
	for lp in [Vector3(-4.0, 3.4, 0.0), Vector3(3.5, 3.4, 0.5), Vector3(0, 3.4, -3.8)]:
		cyl(ws, 0.25, 0.15, lp + Vector3(0, 0.15, 0), dark_m, false, 0.1)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		bulb.mesh = sm
		var bm := emissive(Color(1.0, 0.8, 0.45), 4.0)
		bulb.material_override = bm
		bulb.position = lp
		ws.add_child(bulb)
		_screens.append(bm)
		var l := omni(ws, lp + Vector3(0, -0.3, 0), Color(1.0, 0.78, 0.5), 3.2, 9.0, FlickerLight)
		l.flicker_chance = 0.01
		l.shadow_enabled = false
		_workshop_lights.append(l)
		_cones_ws.append(light_cone(ws, lp + Vector3(0, -0.05, 0), 3.3, 1.6, Color(1.0, 0.8, 0.5), 0.07))
	# Emergency lamp (battery backed, always on, dim orange)
	_emergency_light = omni(ws, Vector3(6.8, 3.0, -4.8), Color(1.0, 0.45, 0.15), 0.9, 6.0, FlickerLight)
	box(ws, Vector3(0.3, 0.15, 0.15), Vector3(6.8, 3.2, -5.7), emissive(Color(1.0, 0.4, 0.1), 3.0))

	_build_bench(ws, wood_m, metal_m, dark_m)
	_build_storage(ws, metal_m)
	_build_comm_lab(ws, wood_m, metal_m, dark_m)
	_build_power_station(ws, metal_m, dark_m)
	_build_research(ws, wood_m, dark_m)
	_build_living(ws, wood_m, metal_m, dark_m)
	_build_lab_access(ws, metal_m, dark_m)

func _build_bench(ws: Node3D, wood_m: Material, metal_m: Material, dark_m: Material) -> void:
	# Electronics bench along the west wall
	var base := Vector3(-7.1, 0, -1.2)
	box(ws, Vector3(1.2, 0.08, 3.6), base + Vector3(0, 0.95, 0), wood_m, true)
	for dz in [-1.65, 1.65]:
		box(ws, Vector3(1.1, 0.92, 0.08), base + Vector3(0, 0.46, dz), metal_m, true)
	# Pegboard with tools
	box(ws, Vector3(0.05, 1.3, 3.4), Vector3(-7.75, 1.9, -1.2), mat("peg", Color(0.55, 0.45, 0.3), 0.9))
	for i in 7:
		box(ws, Vector3(0.04, 0.35 + (i % 3) * 0.1, 0.05), Vector3(-7.7, 2.1, -2.5 + i * 0.42), mat("tool%d" % (i % 3), [Color(0.8, 0.2, 0.15), Color(0.2, 0.4, 0.8), Color(0.9, 0.7, 0.1)][i % 3], 0.5, 0.3))
	# Oscilloscope with glowing screen
	box(ws, Vector3(0.5, 0.35, 0.6), base + Vector3(-0.2, 1.17, -1.1), mat("scope", Color(0.75, 0.75, 0.7), 0.6))
	var scope_screen := emissive(Color(0.2, 1.0, 0.5), 1.8)
	box(ws, Vector3(0.02, 0.22, 0.3), base + Vector3(0.06, 1.2, -1.2), scope_screen)
	_screens.append(scope_screen)
	# Bench power supply with red digits
	box(ws, Vector3(0.45, 0.25, 0.4), base + Vector3(-0.2, 1.12, -0.35), mat("psu", Color(0.2, 0.25, 0.3), 0.5))
	var psu_digits := label3d(ws, "12.0V", base + Vector3(0.04, 1.15, -0.35), Color(1.0, 0.25, 0.2), 18, PI / 2)
	psu_digits.name = "PsuDigits"
	# Multimeter (yellow), function generator, breadboard, soldering station
	box(ws, Vector3(0.18, 0.06, 0.3), base + Vector3(0.25, 1.02, 0.2), mat("dmm", Color(0.95, 0.75, 0.1), 0.6))
	box(ws, Vector3(0.4, 0.2, 0.45), base + Vector3(-0.25, 1.09, 0.45), mat("fgen", Color(0.3, 0.32, 0.36), 0.5))
	box(ws, Vector3(0.5, 0.03, 0.8), base + Vector3(0.15, 1.005, 1.1), mat("bboard", Color(0.92, 0.92, 0.88), 0.7))
	box(ws, Vector3(0.25, 0.15, 0.2), base + Vector3(-0.2, 1.06, 1.45), mat("solder", Color(0.15, 0.4, 0.75), 0.5))
	cyl(ws, 0.015, 0.25, base + Vector3(0.0, 1.12, 1.55), metal_m)
	# Desk lamp
	cyl(ws, 0.02, 0.6, base + Vector3(-0.4, 1.3, 0.8), dark_m)
	var lamp := omni(ws, base + Vector3(0.0, 1.65, 0.0), Color(1.0, 0.85, 0.6), 1.0, 3.5)
	_workshop_lights.append(lamp)
	# Stool
	cyl(ws, 0.22, 0.05, base + Vector3(1.2, 0.7, 0), wood_m)
	cyl(ws, 0.04, 0.7, base + Vector3(1.2, 0.35, 0), metal_m)
	add_interactable("electronics_bench", "Electronics bench", base + Vector3(1.0, 0, 0), 2.2)

func _build_storage(ws: Node3D, metal_m: Material) -> void:
	var base := Vector3(-7.35, 0, 3.4)
	box(ws, Vector3(0.7, 2.4, 2.2), base + Vector3(0, 1.2, 0), metal_m, true)
	var colors := [Color(0.85, 0.25, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.75, 0.15), Color(0.3, 0.75, 0.4), Color(0.85, 0.85, 0.85)]
	for row in 6:
		for col in 5:
			box(ws, Vector3(0.05, 0.28, 0.36), base + Vector3(0.36, 0.35 + row * 0.35, -0.85 + col * 0.42), mat("drawer%d" % ((row + col) % 5), colors[(row + col) % 5], 0.6))
	label3d(ws, "COMPONENTS", base + Vector3(0.38, 2.5, 0), Color(0.6, 0.9, 1.0), 22, PI / 2)
	add_interactable("component_storage", "Component storage", base + Vector3(1.0, 0, 0), 2.0)

func _build_comm_lab(ws: Node3D, wood_m: Material, metal_m: Material, dark_m: Material) -> void:
	var base := Vector3(4.3, 0, -5.1)
	box(ws, Vector3(3.0, 0.08, 1.0), base + Vector3(0, 0.95, 0), mat("desk", Color(0.25, 0.27, 0.3), 0.6), true)
	for dx in [-1.4, 1.4]:
		box(ws, Vector3(0.08, 0.92, 0.9), base + Vector3(dx, 0.46, 0), metal_m, true)
	# Radio rack: RF transmitter, receiver, spectrum analyzer
	box(ws, Vector3(0.9, 0.9, 0.55), base + Vector3(-0.9, 1.44, -0.1), dark_m)
	for i in 3:
		box(ws, Vector3(0.85, 0.22, 0.03), base + Vector3(-0.9, 1.15 + i * 0.28, 0.19), mat("rack%d" % i, [Color(0.25, 0.25, 0.28), Color(0.3, 0.3, 0.34), Color(0.22, 0.22, 0.25)][i], 0.5, 0.4))
	var spec := emissive(Color(0.2, 0.85, 1.0), 1.6)
	box(ws, Vector3(0.35, 0.15, 0.02), base + Vector3(-1.05, 1.72, 0.2), spec)
	_screens.append(spec)
	# The old (burned) radio: wooden case
	box(ws, Vector3(0.6, 0.35, 0.35), base + Vector3(0.05, 1.17, 0.0), wood_m)
	cyl(ws, 0.07, 0.04, base + Vector3(0.18, 1.2, 0.19), mat("knob", Color(0.85, 0.8, 0.7), 0.5)).rotation_degrees.x = 90
	box(ws, Vector3(0.25, 0.12, 0.02), base + Vector3(-0.08, 1.22, 0.18), mat("dial", Color(0.95, 0.8, 0.45), 0.5, 0, Color(1.0, 0.7, 0.3), 0.6))
	# Microphone & headphones
	cyl(ws, 0.03, 0.25, base + Vector3(0.6, 1.12, 0.2), dark_m)
	box(ws, Vector3(0.25, 0.08, 0.2), base + Vector3(0.9, 1.03, 0.25), dark_m)
	# Coax feed line entering through the wall (visible once tower works)
	cyl(ws, 0.025, 3.0, base + Vector3(-1.45, 2.4, -0.3), mat("coax", Color(0.05, 0.05, 0.05), 0.6))
	add_interactable("comm_lab", "Communication lab", base + Vector3(-0.3, 0, 1.1), 1.8)

	# Network monitoring console (separate station)
	var nbase := Vector3(6.9, 0, -3.3)
	box(ws, Vector3(1.0, 0.08, 1.6), nbase + Vector3(0, 0.95, 0), mat("desk", Color(0.25, 0.27, 0.3), 0.6), true)
	box(ws, Vector3(0.9, 0.92, 0.08), nbase + Vector3(0, 0.46, 0.72), metal_m, true)
	box(ws, Vector3(0.9, 0.92, 0.08), nbase + Vector3(0, 0.46, -0.72), metal_m, true)
	box(ws, Vector3(0.08, 0.6, 0.9), nbase + Vector3(0.35, 1.35, 0), dark_m)
	var mon := emissive(Color(0.2, 0.7, 1.0), 1.5)
	box(ws, Vector3(0.02, 0.5, 0.8), nbase + Vector3(0.3, 1.35, 0), mon)
	_screens.append(mon)
	label3d(ws, "NET", nbase + Vector3(0.28, 1.35, 0), Color(0.6, 1.0, 1.0), 40, -PI / 2)
	var screen_light := omni(ws, nbase + Vector3(-0.4, 1.4, 0), Color(0.3, 0.7, 1.0), 0.8, 3.0)
	_workshop_lights.append(screen_light)
	add_interactable("network_console", "Network console", nbase + Vector3(-0.9, 0, 0), 1.7)

func _build_power_station(ws: Node3D, metal_m: Material, dark_m: Material) -> void:
	var base := Vector3(7.3, 0, 1.6)
	# Battery rack
	box(ws, Vector3(0.8, 1.6, 2.0), base + Vector3(0, 0.8, 0), metal_m, true)
	for row in 3:
		for col in 3:
			box(ws, Vector3(0.6, 0.35, 0.5), base + Vector3(-0.05, 0.3 + row * 0.5, -0.6 + col * 0.6), mat("battery", Color(0.15, 0.17, 0.2), 0.5))
	# Inverter + breaker panel with status LEDs
	box(ws, Vector3(0.25, 0.9, 0.7), base + Vector3(0.25, 2.3, -0.4), mat("inverter", Color(0.75, 0.75, 0.72), 0.5))
	box(ws, Vector3(0.15, 0.7, 0.5), base + Vector3(0.3, 2.2, 0.5), dark_m)
	for i in 4:
		var led := emissive(Color(1, 0.2, 0.15), 3.0, true)
		box(ws, Vector3(0.03, 0.06, 0.06), base + Vector3(0.12, 2.5 - i * 0.12, -0.4), led)
		_power_leds.append(led)
	# Cables up to the roof (solar array)
	for dz in [-0.3, -0.15]:
		cyl(ws, 0.03, 1.6, base + Vector3(0.2, 3.2, dz), mat("cable_red", Color(0.6, 0.1, 0.1), 0.6))
	label3d(ws, "POWER", base + Vector3(-0.42, 2.9, 0), Color(1.0, 0.75, 0.3), 26, -PI / 2)
	add_interactable("power_station", "Power station", base + Vector3(-1.1, 0, 0), 2.0)

func _build_research(ws: Node3D, wood_m: Material, dark_m: Material) -> void:
	var base := Vector3(-4.3, 0, -5.0)
	box(ws, Vector3(2.4, 0.08, 1.0), base + Vector3(0, 0.95, 0), wood_m, true)
	for dx in [-1.1, 1.1]:
		box(ws, Vector3(0.08, 0.92, 0.9), base + Vector3(dx, 0.46, 0), wood_m, true)
	# Papers, blueprints, laptop
	for i in 5:
		box(ws, Vector3(0.3, 0.005, 0.4), base + Vector3(-0.8 + i * 0.2, 1.0 + i * 0.002, 0.1 + (i % 2) * 0.1), mat("paper", Color(0.9, 0.9, 0.85), 0.9), false, randf_range(-0.4, 0.4))
	box(ws, Vector3(0.5, 0.02, 0.35), base + Vector3(0.6, 1.0, 0.1), dark_m)
	var lap := emissive(Color(0.55, 0.8, 1.0), 1.4)
	box(ws, Vector3(0.5, 0.33, 0.02), base + Vector3(0.6, 1.17, -0.08), lap)
	_screens.append(lap)
	# Corkboard with the blueprint and red string
	box(ws, Vector3(2.0, 1.1, 0.05), base + Vector3(0, 2.2, -0.75), mat("cork", Color(0.6, 0.45, 0.28), 0.95))
	label3d(ws, "03:12 ?", base + Vector3(-0.5, 2.4, -0.71), Color(0.9, 0.15, 0.1), 40, 0, false)
	label3d(ws, "ALL BANDS\nSAME TIME", base + Vector3(0.45, 2.1, -0.71), Color(0.12, 0.12, 0.15), 22, 0, false)
	box(ws, Vector3(0.5, 0.35, 0.01), base + Vector3(0.5, 2.5, -0.72), mat("blueprint", Color(0.15, 0.3, 0.6), 0.9))
	add_interactable("research_station", "Research station", base + Vector3(0, 0, 1.2), 1.9)

## Floor hatch down to the lab annex, and the contract board on the north wall.
func _build_lab_access(ws: Node3D, metal_m: Material, dark_m: Material) -> void:
	var h := LAB_HATCH
	box(ws, Vector3(1.3, 0.04, 1.3), h + Vector3(0, 0.02, 0), mat("hatch_frame", Color(0.32, 0.34, 0.36), 0.5, 0.6))
	box(ws, Vector3(1.1, 0.05, 1.1), h + Vector3(0, 0.035, 0), mat("hatch_plate", Color(0.2, 0.22, 0.24), 0.45, 0.7))
	for i in 5:
		box(ws, Vector3(1.0, 0.012, 0.04), h + Vector3(0, 0.065, -0.4 + i * 0.2), metal_m)
	cyl(ws, 0.05, 0.08, h + Vector3(0.4, 0.09, 0), dark_m).rotation_degrees.z = 90
	label3d(ws, "LAB ANNEX", h + Vector3(0, 0.08, 0.75), Color(0.45, 0.9, 1.0), 20).rotation_degrees.x = -90
	add_interactable("labs_hatch", "Lab annex hatch", h + Vector3(0, 0, -0.2), 1.5)
	var b := Vector3(0.0, 0, -5.82)
	box(ws, Vector3(1.8, 1.2, 0.06), b + Vector3(0, 1.9, 0), mat("cboard", Color(0.18, 0.2, 0.22), 0.7))
	box(ws, Vector3(1.9, 0.08, 0.1), b + Vector3(0, 2.54, 0.02), metal_m)
	var paper := mat("cpaper", Color(0.88, 0.86, 0.78), 0.9)
	var pins := [Vector3(-0.55, 2.1, 0), Vector3(0.0, 2.0, 0), Vector3(0.55, 2.15, 0), Vector3(-0.3, 1.6, 0), Vector3(0.4, 1.55, 0)]
	for i in pins.size():
		box(ws, Vector3(0.38, 0.45, 0.01), b + pins[i] + Vector3(0, 0, 0.04), paper, false, 0.0)
		box(ws, Vector3(0.04, 0.04, 0.02), b + pins[i] + Vector3(0, 0.2, 0.05), emissive(Color(1.0, 0.4, 0.2), 1.5))
	label3d(ws, "CONTRACTS", b + Vector3(0, 2.7, 0.06), Color(1.0, 0.75, 0.35), 24)
	add_interactable("contract_board", "Contract board", b + Vector3(0, 0, 1.2), 1.7)

func _build_living(ws: Node3D, wood_m: Material, metal_m: Material, dark_m: Material) -> void:
	# Cot
	var cot := Vector3(5.0, 0, 4.7)
	box(ws, Vector3(2.0, 0.4, 0.9), cot + Vector3(0, 0.25, 0), metal_m, true)
	box(ws, Vector3(1.9, 0.12, 0.85), cot + Vector3(0, 0.5, 0), mat("blanket", Color(0.2, 0.35, 0.3), 0.95))
	box(ws, Vector3(0.4, 0.12, 0.6), cot + Vector3(-0.7, 0.62, 0), mat("pillow", Color(0.75, 0.75, 0.7), 0.95))
	add_interactable("cot", "Cot (rest & save)", cot + Vector3(0, 0, -1.0), 1.6)
	# Locker / wardrobe
	box(ws, Vector3(0.6, 2.0, 0.9), Vector3(7.4, 1.0, 4.9), mat("locker", Color(0.3, 0.45, 0.4), 0.5, 0.4), true)
	box(ws, Vector3(0.02, 1.6, 0.02), Vector3(7.09, 1.1, 4.9), dark_m)
	add_interactable("locker", "Locker (outfit)", Vector3(6.4, 0, 4.4), 1.4)
	# Supply shelf
	var sup := Vector3(-2.6, 0, 5.4)
	box(ws, Vector3(2.0, 1.4, 0.5), sup + Vector3(0, 0.7, 0), wood_m, true)
	for i in 6:
		cyl(ws, 0.07, 0.16, sup + Vector3(-0.8 + i * 0.3, 1.48, 0), mat("can", Color(0.75, 0.5, 0.2), 0.4, 0.5))
	for i in 4:
		cyl(ws, 0.06, 0.3, sup + Vector3(-0.6 + i * 0.4, 0.85, 0), mat("bottle", Color(0.4, 0.65, 0.95), 0.2))
	add_interactable("supply_shelf", "Supply shelf", sup + Vector3(0, 0, -1.0), 1.6)
	# Crates and clutter
	box(ws, Vector3(0.8, 0.6, 0.8), Vector3(1.8, 0.3, 4.9), mat("crate", Color(0.45, 0.35, 0.22), 0.9), true)
	box(ws, Vector3(0.6, 0.45, 0.6), Vector3(1.9, 0.82, 4.85), mat("crate", Color(0.45, 0.35, 0.22), 0.9), true, 0.3)
	box(ws, Vector3(0.9, 0.5, 0.6), Vector3(-6.8, 0.25, -4.9), mat("crate2", Color(0.3, 0.35, 0.25), 0.9), true)
	# Generator (dead), a fan, cable on floor
	box(ws, Vector3(1.0, 0.7, 0.6), Vector3(-0.5, 0.35, 4.9), mat("gen", Color(0.7, 0.2, 0.12), 0.6, 0.3), true)
	for i in 6:
		cyl(ws, 0.025, 0.9, Vector3(-1.5 + i * 0.75, 0.03, 1.8 + sin(i) * 0.4), mat("coax", Color(0.05, 0.05, 0.05), 0.6)).rotation_degrees = Vector3(0, i * 25, 90)
	# Workshop toolkit drawer (bench drawer contains the toolkit)
	add_interactable("bench_drawer", "Bench drawer", Vector3(-6.0, 0, 1.4), 1.2)
	box(ws, Vector3(0.6, 0.6, 0.8), Vector3(-7.1, 0.35, 1.3), mat("drawer_unit", Color(0.55, 0.2, 0.15), 0.6, 0.3), true)

# ---------------------------------------------------------------- outside

func _build_outside() -> void:
	var out := Node3D.new()
	out.name = "Street"
	add_child(out)
	var asphalt := mat("asphalt", Color(0.1, 0.105, 0.12), 0.55, 0.1)
	var sidewalk := mat("sidewalk", Color(0.3, 0.31, 0.32), 0.85)
	var concrete := mat("concrete", Color(0.42, 0.42, 0.4), 0.9)
	var metal_m := mat("metal", Color(0.45, 0.48, 0.52), 0.45, 0.6)
	var dark_m := mat("dark", Color(0.08, 0.09, 0.1), 0.6, 0.2)

	# Ground: one collision slab, visuals split into tiles so each tile only
	# receives the few lights near it (mobile renderers cap lights per mesh).
	var slab := box(out, Vector3(52, 0.2, 40), Vector3(0, -0.12, -26), asphalt, true)
	slab.visible = false
	for gx in range(-26, 26, 8):
		for gz in range(-46, -6, 8):
			box(out, Vector3(8, 0.2, 8), Vector3(gx + 4, -0.12, gz + 4), asphalt)
	box(out, Vector3(52, 0.05, 3.0), Vector3(0, 0.0, -7.6), sidewalk)
	box(out, Vector3(52, 0.05, 3.0), Vector3(0, 0.0, -38.0), sidewalk)
	# Road markings
	for i in 9:
		box(out, Vector3(2.2, 0.01, 0.18), Vector3(-20 + i * 5.0, 0.0, -23), mat("marking", Color(0.75, 0.7, 0.55), 0.8))
	# Puddles live in the asphalt texture (glossy patches) plus the light
	# reflections added by Props.
	# Boundary: low barriers + invisible walls
	for x in [-24.0, 24.0]:
		box(out, Vector3(0.5, 6, 40), Vector3(x, 3, -26), mat("invis", Color(0, 0, 0, 0)), true).visible = false
	box(out, Vector3(52, 6, 0.5), Vector3(0, 3, -45.5), mat("invis", Color(0, 0, 0, 0)), true).visible = false
	for i in 6:
		box(out, Vector3(1.8, 0.8, 0.5), Vector3(-21 + i * 0.1, 0.4, -12 - i * 4.5), concrete, true, PI / 2)
		box(out, Vector3(1.8, 0.8, 0.5), Vector3(21 - i * 0.1, 0.4, -12 - i * 4.5), concrete, true, PI / 2)

	# Workshop exterior sign over the door
	box(out, Vector3(4.0, 0.7, 0.1), Vector3(0, 3.5, -6.28), mat("signboard", Color(0.12, 0.13, 0.16), 0.6))
	label3d(out, "VOLT & WIRE REPAIRS", Vector3(0, 3.5, -6.35), Color(1.0, 0.7, 0.3), 34, PI)
	# ON AIR sign, lit once the community station runs.
	_on_air = Node3D.new()
	_on_air.name = "OnAirSign"
	out.add_child(_on_air)
	var oa := box(_on_air, Vector3(1.1, 0.42, 0.08), Vector3(2.75, 2.75, -6.3), emissive(Color(1.0, 0.12, 0.08), 2.6, true))
	oa.add_to_group("no_merge")
	label3d(_on_air, "ON AIR", Vector3(2.75, 2.75, -6.36), Color(1.0, 0.95, 0.9), 30, PI)
	omni(_on_air, Vector3(2.75, 2.6, -6.9), Color(1.0, 0.2, 0.12), 0.9, 4.0)
	_on_air.visible = false
	# Workshop roof edge + solar panels visible from the street
	box(out, Vector3(16.4, 0.3, 0.6), Vector3(0, 4.1, -6.0), concrete)
	for i in 4:
		var sp := box(out, Vector3(1.6, 0.05, 1.0), Vector3(-5 + i * 1.8, 4.6, -4.8), mat("solar", Color(0.1, 0.15, 0.4), 0.2, 0.6))
		sp.rotation_degrees.x = -25

	_build_buildings(out, concrete, dark_m)
	_build_store(out, dark_m, metal_m)
	_build_signs(out)
	_build_vehicles(out, metal_m, dark_m)
	_build_tower(out, metal_m, dark_m)
	_build_street_props(out, metal_m, dark_m, concrete)

func _build_buildings(out: Node3D, concrete: Material, dark_m: Material) -> void:
	var facades := [
		# [pos, size, color]
		[Vector3(-14, 2.25, -5.5), Vector3(11, 4.5, 1.0), Color(0.24, 0.26, 0.3)],
		[Vector3(14, 2.25, -5.5), Vector3(11, 4.5, 1.0), Color(0.28, 0.24, 0.22)],
		[Vector3(-23.5, 8, -26), Vector3(1, 16, 36), Color(0.22, 0.24, 0.28)],
		[Vector3(23.5, 10, -26), Vector3(1, 20, 36), Color(0.26, 0.25, 0.27)],
		[Vector3(9, 9, -44.5), Vector3(14, 18, 1), Color(0.25, 0.27, 0.32)],
		[Vector3(-19, 7, -44.5), Vector3(8, 14, 1), Color(0.3, 0.26, 0.22)],
	]
	var win_warm: Material = props.shader_mat("window", {"tint": Color(1.0, 0.72, 0.38), "energy": 1.5})
	var win_cold: Material = props.shader_mat("window", {"tint": Color(0.45, 0.65, 1.0), "energy": 1.1})
	var win_dark := StandardMaterial3D.new()  # glass: mirrors the sky and neon
	win_dark.albedo_color = Color(0.02, 0.025, 0.035)
	win_dark.roughness = 0.06
	win_dark.metallic = 0.85
	var frame_m := mat("metal_frame", Color(0.1, 0.1, 0.11), 0.5, 0.6)
	var sill_m := mat("concrete_sill", Color(0.5, 0.5, 0.48), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 312
	for f in facades:
		var pos: Vector3 = f[0]
		var size: Vector3 = f[1]
		box(out, size, pos, mat("facade_%s" % str(f[2]), f[2], 0.9), true)
		# Windows grid on the face toward the street
		var along_x := size.x > size.z
		var count := int((size.x if along_x else size.z) / 2.2)
		for row in max(int(size.y / 3.0) - 1, 1):
			for i in count:
				var off := -((size.x if along_x else size.z) / 2.0) + 1.2 + i * 2.2
				var y: float = 2.5 + row * 3.0
				var r := rng.randf()
				var m: Material = win_dark
				if r > 0.82:
					m = win_warm
				elif r > 0.72:
					m = win_cold
				var wp: Vector3
				var ws: Vector3
				if along_x:
					wp = Vector3(pos.x + off, y, pos.z + (0.51 if pos.z < -40 else -0.51))
					ws = Vector3(1.2, 1.4, 0.05)
				else:
					wp = Vector3(pos.x + (0.51 if pos.x < 0 else -0.51), y, pos.z + off)
					ws = Vector3(0.05, 1.4, 1.2)
				box(out, ws, wp, m)
				# Frame, mullion and sill around each window.
				var nrm := Vector3(0, 0, 0.02 if pos.z < -40 else -0.02) if along_x else Vector3(0.02 if pos.x < 0 else -0.02, 0, 0)
				var fw := ws + (Vector3(0.12, 0.12, 0.0) if along_x else Vector3(0.0, 0.12, 0.12))
				box(out, Vector3(fw.x, 0.07, fw.z) if along_x else Vector3(0.07, 0.07, fw.z), wp + Vector3(0, 0.73, 0) + nrm, frame_m)
				box(out, Vector3(0.06, 1.4, 0.07) if along_x else Vector3(0.07, 1.4, 0.06), wp + nrm, frame_m)
				box(out, Vector3(fw.x + 0.1, 0.09, 0.22) if along_x else Vector3(0.22, 0.09, fw.z + 0.1), wp + Vector3(0, -0.76, 0) + nrm * 4.0, sill_m)

func _build_signs(out: Node3D) -> void:
	# Neon signs on the side buildings give each block its own colour.
	var hotel := label3d(out, "H\nO\nT\nE\nL", Vector3(-22.9, 9.0, -20), Color(1.0, 0.25, 0.35), 110, PI / 2)
	hotel.line_spacing = -20
	omni(out, Vector3(-21.5, 8.0, -20), Color(1.0, 0.2, 0.3), 2.0, 9.0, FlickerLight).flicker_chance = 0.12
	label3d(out, "+ PHARMACY", Vector3(22.9, 4.5, -30), Color(0.3, 1.0, 0.5), 70, -PI / 2)
	omni(out, Vector3(21.5, 4.5, -30), Color(0.3, 1.0, 0.5), 1.8, 8.0)
	label3d(out, "NO SIGNAL", Vector3(22.9, 3.0, -16), Color(0.4, 0.8, 1.0), 48, -PI / 2)

func _build_store(out: Node3D, dark_m: Material, metal_m: Material) -> void:
	var base := Vector3(-8, 0, -43.5)
	box(out, Vector3(12, 6.5, 1.0), base + Vector3(0, 3.25, -0.5), mat("store", Color(0.2, 0.22, 0.26), 0.8), true)
	# Shopfront (broken glass, dark interior)
	box(out, Vector3(9, 2.6, 0.05), base + Vector3(0, 1.5, 0.05), mat("glass", Color(0.12, 0.2, 0.28), 0.05, 0.5))
	# Neon sign
	var neon := label3d(out, "ELECTRONICS", base + Vector3(0, 4.2, 0.12), Color(0.3, 1.0, 1.0), 90)
	neon.name = "NeonSign"
	omni(out, base + Vector3(0, 4.0, 1.5), Color(0.2, 0.9, 1.0), 2.2, 9.0, FlickerLight).flicker_chance = 0.06
	label3d(out, "24h REPAIR · PARTS · RADIO", base + Vector3(0, 3.3, 0.12), Color(1.0, 0.3, 0.7), 34)
	omni(out, base + Vector3(-3, 3.2, 1.2), Color(1.0, 0.25, 0.6), 1.0, 5.0)
	# Awning
	var aw := box(out, Vector3(11, 0.1, 2.0), base + Vector3(0, 2.9, 1.0), mat("awning", Color(0.55, 0.12, 0.12), 0.8))
	aw.rotation_degrees.x = 12
	# Display shelves outside and a counter by the door
	var shelf := Vector3(-11.5, 0, -40.8)
	box(out, Vector3(2.2, 1.6, 0.6), shelf + Vector3(0, 0.8, 0), metal_m, true)
	for i in 4:
		box(out, Vector3(0.35, 0.25, 0.35), shelf + Vector3(-0.8 + i * 0.5, 1.7, 0), mat("boxes%d" % (i % 2), [Color(0.6, 0.5, 0.3), Color(0.3, 0.45, 0.6)][i % 2], 0.9))
	add_interactable("store_shelf", "Store display shelves", shelf + Vector3(0, 0, 1.3), 1.8)
	var counter := Vector3(-4.5, 0, -41.0)
	box(out, Vector3(2.5, 1.0, 0.8), counter + Vector3(0, 0.5, 0), mat("counter", Color(0.35, 0.3, 0.25), 0.7), true)
	box(out, Vector3(0.5, 0.35, 0.4), counter + Vector3(0.6, 1.17, 0), dark_m)
	add_interactable("store_counter", "Store counter", counter + Vector3(0, 0, 1.3), 1.8)

func _wheel(parent: Node3D, p: Vector3, r: float, wdt: float, tyre: Material, rim: Material) -> void:
	var t := cyl(parent, r, wdt, p, tyre)
	t.mesh.radial_segments = 18
	t.rotation_degrees.z = 90
	var hub := cyl(parent, r * 0.58, wdt + 0.02, p, rim)
	hub.mesh.radial_segments = 12
	hub.rotation_degrees.z = 90

## Vehicle body built from tapered slabs: chassis, cabin, glass, lights, bumpers.
func _vehicle_lights(parent: Node3D, front_z: float, rear_z: float, half_w: float, y: float, dead := true) -> void:
	var head := mat("plastic_headlight", Color(0.7, 0.72, 0.7), 0.1, 0.3)
	var tail := emissive(Color(0.6, 0.02, 0.02), 0.3) if dead else emissive(Color(1, 0.05, 0.03), 3.0)
	for sx in [-1.0, 1.0]:
		box(parent, Vector3(0.36, 0.16, 0.05), Vector3(sx * (half_w - 0.28), y, front_z), head)
		box(parent, Vector3(0.3, 0.14, 0.05), Vector3(sx * (half_w - 0.25), y + 0.05, rear_z), tail)

func _build_vehicles(out: Node3D, metal_m: Material, dark_m: Material) -> void:
	var tyre := mat("dark_tyre", Color(0.05, 0.05, 0.055), 0.9)
	var rim := mat("metal_rim", Color(0.5, 0.52, 0.55), 0.35, 0.9)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.03, 0.05, 0.07)
	glass.roughness = 0.04
	glass.metallic = 0.9
	var trim := mat("plastic_trim", Color(0.07, 0.07, 0.075), 0.6)
	# Abandoned service van: box body, sloped cab, roof ladder, open side door.
	var van := Node3D.new()
	van.position = Vector3(-10.5, 0, -19)
	van.rotation.y = 0.25
	out.add_child(van)
	var van_m := mat("van", Color(0.5, 0.49, 0.45), 0.5, 0.2)
	box(van, Vector3(2.1, 2.0, 3.6), Vector3(0, 1.5, 0.6), van_m, true)
	box(van, Vector3(2.1, 1.0, 1.5), Vector3(0, 1.0, -1.85), van_m, true)
	var cab := box(van, Vector3(2.04, 0.95, 1.0), Vector3(0, 1.85, -1.55), van_m)
	cab.rotation_degrees.x = -18
	box(van, Vector3(1.9, 0.7, 0.05), Vector3(0, 1.95, -2.08), glass).rotation_degrees.x = -22
	for sx in [-1.06, 1.06]:
		box(van, Vector3(0.04, 0.5, 0.8), Vector3(sx, 1.85, -1.5), glass)
	box(van, Vector3(2.2, 0.25, 0.15), Vector3(0, 0.55, -2.62), trim)   # front bumper
	box(van, Vector3(2.2, 0.25, 0.15), Vector3(0, 0.55, 2.45), trim)    # rear bumper
	box(van, Vector3(1.9, 0.5, 0.04), Vector3(0, 0.92, -2.61), mat("metal_grille", Color(0.2, 0.2, 0.21), 0.5, 0.8))
	box(van, Vector3(0.05, 1.6, 1.3), Vector3(1.4, 1.25, 0.9), van_m).rotation_degrees.y = 25  # open side door
	box(van, Vector3(0.02, 1.5, 1.2), Vector3(1.06, 1.3, 0.5), mat("dark_interior", Color(0.03, 0.03, 0.035), 0.9))
	for sx in [-0.6, 0.6]:
		box(van, Vector3(0.05, 0.05, 3.2), Vector3(sx, 2.55, 0.6), rim)  # roof rack
	box(van, Vector3(1.4, 0.06, 0.4), Vector3(0, 2.62, 0.0), mat("metal_ladder", Color(0.6, 0.6, 0.62), 0.4, 0.8))
	box(van, Vector3(0.05, 0.12, 0.25), Vector3(1.12, 1.95, -1.95), trim)  # mirror
	box(van, Vector3(0.05, 0.12, 0.25), Vector3(-1.12, 1.95, -1.95), trim)
	_vehicle_lights(van, -2.6, 2.42, 1.05, 0.95)
	for p in [Vector3(-0.95, 0.4, -1.6), Vector3(0.95, 0.4, -1.6), Vector3(-0.95, 0.4, 1.6), Vector3(0.95, 0.4, 1.6)]:
		_wheel(van, p, 0.4, 0.28, tyre, rim)
	box(van, Vector3(0.02, 0.18, 3.4), Vector3(1.06, 1.15, 0.6), mat("painted_stripe", Color(0.15, 0.3, 0.65), 0.5, 0.2))
	label3d(van, "CITY RADIO SERVICE", Vector3(1.07, 1.8, 0.6), Color(0.15, 0.25, 0.55), 28, PI / 2, false)
	add_interactable("van", "Abandoned van", van.position + Vector3(2.0, 0, 0.6), 2.0)

	# Wrecked sedan: low body, cabin with a smashed windscreen, flat tyre.
	var car := Node3D.new()
	car.position = Vector3(5.5, 0, -15)
	car.rotation.y = -0.6
	out.add_child(car)
	var car_m := mat("car", Color(0.42, 0.08, 0.08), 0.35, 0.55)
	box(car, Vector3(1.8, 0.62, 4.3), Vector3(0, 0.62, 0), car_m, true)
	var hood := box(car, Vector3(1.74, 0.12, 1.3), Vector3(0, 0.96, -1.45), car_m)
	hood.rotation_degrees.x = 4
	var hood_up := box(car, Vector3(1.6, 0.05, 1.1), Vector3(0, 1.25, -1.95), car_m)  # crumpled, popped hood
	hood_up.rotation_degrees.x = 35
	box(car, Vector3(1.6, 0.5, 1.9), Vector3(0, 1.17, 0.25), car_m)
	box(car, Vector3(1.66, 0.06, 1.7), Vector3(0, 1.44, 0.3), car_m)
	var ws_glass := box(car, Vector3(1.5, 0.55, 0.04), Vector3(0, 1.17, -0.78), glass)
	ws_glass.rotation_degrees.x = -40
	label3d(car, "✶", Vector3(0.3, 1.2, -0.82), Color(0.8, 0.85, 0.9, 0.7), 60, PI, false).rotation_degrees.x = -40
	var rear_glass := box(car, Vector3(1.5, 0.5, 0.04), Vector3(0, 1.17, 1.25), glass)
	rear_glass.rotation_degrees.x = 40
	for sx in [-0.81, 0.81]:
		box(car, Vector3(0.03, 0.36, 1.7), Vector3(sx, 1.2, 0.25), glass)
	box(car, Vector3(1.9, 0.2, 0.12), Vector3(0, 0.45, -2.18), trim)
	box(car, Vector3(1.9, 0.2, 0.12), Vector3(0, 0.45, 2.18), trim)
	_vehicle_lights(car, -2.16, 2.16, 0.9, 0.72)
	for p in [Vector3(-0.9, 0.35, -1.35), Vector3(0.9, 0.35, -1.35), Vector3(-0.9, 0.35, 1.35)]:
		_wheel(car, p, 0.35, 0.24, tyre, rim)
	_wheel(car, Vector3(0.9, 0.2, 1.35), 0.3, 0.26, tyre, rim)  # flat rear tyre
	add_interactable("car", "Wrecked car", car.position + Vector3(1.6, 0, -1.0), 2.0)

	# A parked hatchback further down, covered in grime (decoration only).
	var hb := Node3D.new()
	hb.position = Vector3(-15.5, 0, -34.5)
	hb.rotation.y = 1.45
	out.add_child(hb)
	var hb_m := mat("car_blue", Color(0.12, 0.2, 0.32), 0.4, 0.5)
	box(hb, Vector3(1.7, 0.6, 3.8), Vector3(0, 0.6, 0), hb_m, true)
	box(hb, Vector3(1.55, 0.55, 2.1), Vector3(0, 1.17, 0.4), hb_m)
	box(hb, Vector3(1.45, 0.5, 0.04), Vector3(0, 1.15, -0.7), glass).rotation_degrees.x = -35
	for sx in [-0.79, 0.79]:
		box(hb, Vector3(0.03, 0.4, 1.8), Vector3(sx, 1.2, 0.4), glass)
	_vehicle_lights(hb, -1.92, 1.92, 0.85, 0.7)
	for p in [Vector3(-0.85, 0.33, -1.2), Vector3(0.85, 0.33, -1.2), Vector3(-0.85, 0.33, 1.2), Vector3(0.85, 0.33, 1.2)]:
		_wheel(hb, p, 0.33, 0.22, tyre, rim)

func _build_tower(out: Node3D, metal_m: Material, dark_m: Material) -> void:
	var t := Node3D.new()
	t.name = "Tower"
	t.position = Vector3(NetworkManager.TOWER_LOCAL.x, 0, NetworkManager.TOWER_LOCAL.y)
	out.add_child(t)
	var steel := mat("steel", Color(0.55, 0.58, 0.6), 0.5, 0.7)
	var h := 26.0
	# Lattice: 4 tapered legs + cross bracing
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var leg := cyl(t, 0.09, h, Vector3(c.x * 0.75, h / 2.0, c.y * 0.75), steel, false, 0.06)
		leg.rotation_degrees = Vector3(c.y * -1.3, 0, c.x * 1.3)
	for i in 12:
		var y := 1.0 + i * 2.1
		var w := 1.5 - i * 0.07
		box(t, Vector3(w * 1.05, 0.06, 0.06), Vector3(0, y, -w * 0.5), steel)
		box(t, Vector3(w * 1.05, 0.06, 0.06), Vector3(0, y, w * 0.5), steel)
		box(t, Vector3(0.06, 0.06, w * 1.05), Vector3(-w * 0.5, y, 0), steel)
		box(t, Vector3(0.06, 0.06, w * 1.05), Vector3(w * 0.5, y, 0), steel)
		var diag := box(t, Vector3(0.04, 2.2, 0.04), Vector3(0, y + 1.0, -w * 0.5), steel)
		diag.rotation_degrees.z = 35 if i % 2 == 0 else -35
	# Collision for the tower base
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.8, 4, 1.8)
	cs.shape = sh
	cs.position.y = 2
	body.add_child(cs)
	t.add_child(body)
	# Platforms at the selectable mast heights
	for y in [15.0, 20.0, 25.0]:
		box(t, Vector3(1.8, 0.08, 1.8), Vector3(0, y * 0.92, 0), dark_m)
	# Panel antennas (broken: one hanging)
	for a in 3:
		var pa := box(t, Vector3(0.3, 1.4, 0.12), Vector3(cos(a * 2.1) * 0.9, 23.5, sin(a * 2.1) * 0.9), mat("panel", Color(0.85, 0.85, 0.82), 0.6))
		pa.rotation.y = -a * 2.1
		if a == 2:
			pa.rotation_degrees.z = 50
	# Omni whip on top
	cyl(t, 0.04, 3.0, Vector3(0, h + 1.5, 0), metal_m)
	# Aviation beacon
	var bm := emissive(Color(1, 0.1, 0.05), 4.0, true)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	bulb.mesh = sm
	bulb.material_override = bm
	bulb.position = Vector3(0, h + 0.2, 0)
	t.add_child(bulb)
	_tower_beacon = omni(t, Vector3(0, h + 0.2, 0), Color(1, 0.15, 0.1), 2.0, 12.0, BlinkLight)
	_tower_beacon.mesh_mat = bm
	# Yagi (shown once mounted), aimed by the network config
	_yagi_node = Node3D.new()
	_yagi_node.position = Vector3(0, 23.0, 0)
	t.add_child(_yagi_node)
	box(_yagi_node, Vector3(0.06, 0.06, 2.4), Vector3(0, 0, -1.2), metal_m)
	for i in 3:
		box(_yagi_node, Vector3(1.6 - i * 0.15, 0.04, 0.04), Vector3(0, 0, -0.2 - i * 0.9), metal_m)
	_yagi_node.visible = false
	# Junction box + maintenance cabinet at the base, inside a fence
	box(t, Vector3(0.7, 1.0, 0.35), Vector3(-1.6, 0.9, 1.4), mat("jbox", Color(0.55, 0.58, 0.5), 0.6, 0.3), true)
	_tower_status_mat = emissive(Color(1, 0.2, 0.1), 3.0, true)
	box(t, Vector3(0.1, 0.1, 0.05), Vector3(-1.6, 1.25, 1.59), _tower_status_mat)
	add_interactable("tower", "Tower junction box", t.position + Vector3(-1.6, 0, 2.6), 2.0)
	box(t, Vector3(1.0, 1.6, 0.6), Vector3(2.2, 0.8, 1.0), mat("cabinet", Color(0.3, 0.38, 0.42), 0.6, 0.4), true)
	add_interactable("tower_cabinet", "Maintenance cabinet", t.position + Vector3(2.2, 0, 2.3), 1.8)
	# Fence posts
	for i in 8:
		var ang := i / 8.0 * TAU
		cyl(t, 0.05, 2.0, Vector3(cos(ang) * 3.2, 1.0, sin(ang) * 3.2), metal_m)
	label3d(t, "DANGER · RF HAZARD", Vector3(0, 1.6, 3.25), Color(1.0, 0.85, 0.2), 24, 0, false)

func _build_street_props(out: Node3D, metal_m: Material, dark_m: Material, concrete: Material) -> void:
	# Street lamps: sodium orange, one flickering badly
	var lamp_spots := [Vector3(-6, 0, -9.5), Vector3(8, 0, -9.5), Vector3(-16, 0, -36), Vector3(3, 0, -36), Vector3(18, 0, -22), Vector3(-13, 0, -24), Vector3(4, 0, -26)]
	for i in lamp_spots.size():
		var p: Vector3 = lamp_spots[i]
		var pole_m := mat("metal_lamp", Color(0.16, 0.17, 0.18), 0.5, 0.7)
		cyl(out, 0.2, 0.5, p + Vector3(0, 0.25, 0), pole_m)
		cyl(out, 0.08, 6.0, p + Vector3(0, 3, 0), pole_m, true, 0.06)
		var arm := cyl(out, 0.045, 1.3, p + Vector3(0.55, 6.05, 0), pole_m)
		arm.rotation_degrees.z = 80
		box(out, Vector3(0.7, 0.14, 0.34), p + Vector3(1.05, 6.08, 0), pole_m)
		var head_m := emissive(Color(1.0, 0.6, 0.25), 3.5, true)
		var head := box(out, Vector3(0.56, 0.04, 0.26), p + Vector3(1.05, 5.99, 0), head_m)
		head.add_to_group("no_merge")
		var l := SpotLight3D.new()
		l.set_script(FlickerSpot)
		l.position = p + Vector3(1.05, 5.9, 0)
		l.rotation_degrees.x = -90
		l.light_color = Color(1.0, 0.6, 0.28)
		l.light_energy = 4.0
		l.base_energy = 4.0
		l.spot_range = 14.0
		l.spot_angle = 68.0
		l.spot_angle_attenuation = 0.6
		l.spot_attenuation = 0.7
		l.shadow_bias = 0.08
		l.flicker_chance = 0.25 if i == 1 else 0.01
		out.add_child(l)
		_shadow_lights.append(l)
		_street_lamps.append([l, head_m, i])
		var cone := light_cone(out, p + Vector3(1.05, 5.9, 0), 5.9, 1.9, Color(1.0, 0.6, 0.28), 0.055, true)
		cone.add_to_group("light_cone_street")
		_flicker_cones.append([cone.material_override, l, 0.055])
		_props_lamp_fx.append(p + Vector3(1.05, 5.95, 0))
	# The lamps' control box on the first pole (restoration project).
	var cb := lamp_spots[0] as Vector3
	box(out, Vector3(0.34, 0.5, 0.22), cb + Vector3(0, 1.15, 0.12), mat("lampbox", Color(0.32, 0.36, 0.3), 0.7, 0.3))
	add_interactable("restore_streetlights", "Street light control box", cb + Vector3(0, 0, 1.1), 1.4)
	# Dumpster with scrap
	var d := Vector3(-18, 0, -28)
	box(out, Vector3(2.0, 1.3, 1.2), d + Vector3(0, 0.65, 0), mat("dumpster", Color(0.15, 0.35, 0.2), 0.7, 0.3), true)
	for i in 4:
		var rod := cyl(out, 0.025, 1.6, d + Vector3(-0.6 + i * 0.35, 1.4, 0), metal_m)
		rod.rotation_degrees.z = 70 + i * 6
	add_interactable("dumpster", "Dumpster", d + Vector3(1.8, 0, 0), 1.9)
	# Rubble piles to search
	var rubble := [["rubble_1", Vector3(-3, 0, -28)], ["rubble_2", Vector3(16, 0, -38)], ["rubble_3", Vector3(-19, 0, -14)]]
	for r in rubble:
		var p: Vector3 = r[1]
		for i in 5:
			var b := box(out, Vector3(randf_range(0.4, 0.9), randf_range(0.2, 0.5), randf_range(0.4, 0.9)), p + Vector3(randf_range(-0.6, 0.6), 0.15, randf_range(-0.6, 0.6)), concrete, i == 0, randf() * PI)
			b.rotation_degrees.x = randf_range(-15, 15)
		add_interactable(r[0], "Rubble pile", p + Vector3(0, 0, 1.2), 1.7)
	# Fallen power line sparking: "occasional electrical failures"
	var pole := Vector3(12, 0, -10.5)
	cyl(out, 0.15, 8.0, pole + Vector3(0, 4, 0), mat("pole", Color(0.3, 0.22, 0.15), 0.9), true)
	box(out, Vector3(1.6, 0.1, 0.1), pole + Vector3(0, 7.5, 0), mat("pole", Color(0.3, 0.22, 0.15), 0.9))
	var wire := cyl(out, 0.02, 8.0, pole + Vector3(-2.5, 4.0, -1.5), dark_m)
	wire.rotation_degrees = Vector3(20, 0, 55)
	_spark = CPUParticles3D.new()
	_spark.position = pole + Vector3(-5.6, 0.2, -2.6)
	_spark.emitting = false
	_spark.one_shot = true
	_spark.amount = 30
	_spark.lifetime = 0.5
	_spark.explosiveness = 0.9
	_spark.direction = Vector3(0, 1, 0)
	_spark.spread = 70
	_spark.initial_velocity_min = 2.0
	_spark.initial_velocity_max = 4.5
	_spark.gravity = Vector3(0, -9.8, 0)
	_spark.scale_amount_min = 0.6
	_spark.scale_amount_max = 1.2
	var sq := QuadMesh.new()
	sq.size = Vector2(0.05, 0.05)
	var spark_m := StandardMaterial3D.new()
	spark_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_m.albedo_color = Color(1.0, 0.85, 0.4)
	spark_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sq.material = spark_m
	_spark.mesh = sq
	out.add_child(_spark)
	_spark_light = omni(out, _spark.position + Vector3(0, 0.5, 0), Color(0.6, 0.8, 1.0), 0.0, 6.0)
	_spark_light.visible = false
	# Burn barrel: someone was here recently. Warm light for the street.
	var barrel := Vector3(-3.5, 0, -12.5)
	cyl(out, 0.32, 0.9, barrel + Vector3(0, 0.45, 0), mat("barrel", Color(0.3, 0.18, 0.12), 0.8, 0.4), true)
	var fire := CPUParticles3D.new()
	fire.position = barrel + Vector3(0, 0.95, 0)
	fire.amount = 24
	fire.lifetime = 0.7
	fire.direction = Vector3.UP
	fire.spread = 15
	fire.initial_velocity_min = 0.8
	fire.initial_velocity_max = 1.6
	fire.gravity = Vector3(0, 0.5, 0)
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.2
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.18
	var fq := QuadMesh.new()
	fq.size = Vector2(0.25, 0.25)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.vertex_color_use_as_albedo = true
	fq.material = fm
	fire.mesh = fq
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.3, 0.9))
	grad.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	fire.color_ramp = grad
	out.add_child(fire)
	omni(out, barrel + Vector3(0, 1.4, 0), Color(1.0, 0.5, 0.18), 2.6, 7.0, FlickerLight).flicker_chance = 0.3
	# Abandoned cart, cones, scattered paper
	box(out, Vector3(0.6, 0.6, 0.9), Vector3(-1.5, 0.5, -17), metal_m, true, 0.5)
	for c in [Vector3(1.0, 0, -26), Vector3(2.0, 0, -26.5), Vector3(-12, 0, -9)]:
		cyl(out, 0.22, 0.6, c + Vector3(0, 0.3, 0), mat("cone", Color(1.0, 0.45, 0.1), 0.6), false, 0.03)
	# Bus stop with dead emergency poster
	box(out, Vector3(3.0, 0.08, 1.2), Vector3(-16, 2.5, -9.5), dark_m)
	box(out, Vector3(0.05, 1.6, 1.0), Vector3(-17.4, 1.3, -9.5), mat("poster", Color(0.85, 0.8, 0.7), 0.9))
	label3d(out, "STAY TUNED\nEMERGENCY\n91.5 FM", Vector3(-17.35, 1.4, -9.5), Color(0.6, 0.1, 0.1), 22, PI / 2, false)
	_build_route_board(out, metal_m)

func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.position = Vector3(0, 14, -25)
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(24, 1, 18)
	rain.amount = 1100
	rain.lifetime = 1.1
	rain.direction = Vector3(0.15, -1, 0)
	rain.spread = 3
	rain.initial_velocity_min = 13.0
	rain.initial_velocity_max = 16.0
	rain.gravity = Vector3(0, -6, 0)
	rain.scale_amount_min = 0.6
	rain.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.albedo_color = Color(0.6, 0.72, 0.9, 0.45)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	# Streak texture: bright head, fading tail, soft sides.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.75, Color(1, 1, 1, 0.8))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	m.albedo_texture = gt
	q.material = m
	rain.mesh = q
	add_child(rain)
	# Splashes on the road: tiny expanding rings of light catching the lamps.
	splashes = CPUParticles3D.new()
	splashes.position = Vector3(0, 0.04, -25)
	splashes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splashes.emission_box_extents = Vector3(22, 0, 17)
	splashes.amount = 140
	splashes.lifetime = 0.35
	splashes.gravity = Vector3.ZERO
	splashes.initial_velocity_min = 0.0
	splashes.initial_velocity_max = 0.0
	splashes.scale_amount_min = 0.12
	splashes.scale_amount_max = 0.28
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.2))
	sc.add_point(Vector2(1, 1.0))
	splashes.scale_amount_curve = sc
	var sg := Gradient.new()
	sg.set_color(0, Color(0.75, 0.82, 0.95, 0.7))
	sg.set_color(1, Color(0.75, 0.82, 0.95, 0.0))
	splashes.color_ramp = sg
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	var spm := StandardMaterial3D.new()
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spm.disable_fog = true
	spm.vertex_color_use_as_albedo = true
	var rg := Gradient.new()
	rg.offsets = PackedFloat32Array([0.0, 0.6, 0.8, 1.0])
	rg.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var rt := GradientTexture2D.new()
	rt.gradient = rg
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(0.5, 0.0)
	rt.width = 64
	rt.height = 64
	spm.albedo_texture = rt
	pm.material = spm
	splashes.mesh = pm
	add_child(splashes)

## The old transit map by the bus stop: the way out to the rest of the city.
func _build_route_board(out: Node3D, metal_m: Material) -> void:
	var p := Vector3(-19.6, 0, -13.2)
	for dz in [-0.9, 0.9]:
		cyl(out, 0.06, 2.4, p + Vector3(0, 1.2, dz), metal_m, true)
	box(out, Vector3(0.08, 1.3, 2.0), p + Vector3(0, 1.7, 0), mat("routemap", Color(0.12, 0.16, 0.2), 0.6))
	var face := box(out, Vector3(0.02, 1.1, 1.8), p + Vector3(0.05, 1.7, 0), emissive(Color(0.25, 0.55, 0.75), 0.6, true))
	face.add_to_group("no_merge")
	label3d(out, "CITY ROUTES", p + Vector3(0.08, 2.5, 0), Color(1.0, 0.75, 0.35), 26, PI / 2)
	for i in 4:
		box(out, Vector3(0.02, 0.04, 1.4 - i * 0.2), p + Vector3(0.07, 1.35 + i * 0.22, (i % 2) * 0.15 - 0.1), emissive([Color(1.0, 0.4, 0.3), Color(0.4, 1.0, 0.5), Color(1.0, 0.85, 0.3), Color(0.5, 0.8, 1.0)][i], 1.8))
	omni(out, p + Vector3(1.2, 2.6, 0), Color(0.5, 0.8, 1.0), 0.9, 4.0)
	add_interactable("route_board", "Read the city route map", p + Vector3(0.9, 0, 0), 2.0)

# ---------------------------------------------------------------- dynamics

func _refresh_power() -> void:
	var powered := ResourceManager.is_powered()
	var lights_on := ResourceManager.circuit_on("lights")
	for l in _workshop_lights:
		if l.has_method("_process") and "enabled_state" in l:
			l.enabled_state = lights_on
		else:
			l.visible = lights_on
	for c in _powered_fx + _cones_ws:
		c.visible = lights_on and Settings.graphics_quality >= 1
	for m in _screens:
		m.emission_energy_multiplier = 1.6 if powered else 0.0
		m.albedo_color = m.emission.darkened(0.3) if powered else Color(0.05, 0.06, 0.08)
	for i in _power_leds.size():
		var led: StandardMaterial3D = _power_leds[i]
		var on: bool = [powered, ResourceManager.solar_connected, ResourceManager.circuit_on("bench"), ResourceManager.circuit_on("tower")][i]
		led.emission = Color(0.2, 1.0, 0.4) if on else Color(1.0, 0.15, 0.1)
	_emergency_light.enabled_state = not lights_on
	var psu := get_node_or_null("Workshop/PsuDigits")
	if psu:
		psu.visible = ResourceManager.circuit_on("bench")
	_refresh_flags()

func _refresh_flags() -> void:
	if _on_air:
		_on_air.visible = GameState.has_flag("restored_broadcast")
	_refresh_lamps()
	if _tower_status_mat:
		var online := NetworkManager.tower_online()
		var repaired := NetworkManager.tower_repaired()
		_tower_status_mat.emission = Color(0.2, 1.0, 0.4) if online else (Color(1.0, 0.75, 0.1) if repaired else Color(1, 0.15, 0.1))
	if _yagi_node:
		_yagi_node.visible = NetworkManager.yagi_mounted()
		# Map bearing (0 = north = -z) to a rotation around y.
		_yagi_node.rotation.y = -deg_to_rad(float(NetworkManager.tower_config.get("bearing_deg", 0.0)))
		_yagi_node.position.y = float(NetworkManager.tower_config.get("height", 15.0)) * 0.92 + 0.3

# ---------------------------------------------------------------- survivors
var npcs: Dictionary = {} # id -> Npc
var _npc_check_t := 2.0

## Spawn, move or remove survivors so the street and workshop match who is
## around: appearance conditions, recruitment (they move to the workshop).
func refresh_npcs() -> void:
	if not is_inside_tree():
		return
	var changed := false
	for id in NpcManager.survivors():
		var area := NpcManager.area_of(id)
		var want := area == "street" or area == "workshop"
		var pos := NpcManager.position_of(id)
		var have: Npc = npcs.get(id)
		if have and (not want or have.position.distance_to(pos) > 0.5):
			interactables.erase("npc_" + id)
			have.queue_free()
			npcs.erase(id)
			have = null
			changed = true
		if want and have == null:
			var c: CharacterData = Data.character(id)
			var n := Npc.new()
			n.setup(id, c.facing if not NpcManager.is_recruited(id) else PI)
			n.position = pos
			add_child(n)
			npcs[id] = n
			interactables["npc_" + id] = n.interactable
			changed = true
	if changed:
		refresh_markers()

func refresh_markers() -> void:
	var targets := QuestManager.marker_targets()
	for id in interactables.keys():
		if is_instance_valid(interactables[id]):
			interactables[id].set_marker(targets.has(id))
	for d in get_tree().get_nodes_in_group("district"):
		d._refresh_cache_marker()

func _on_weather(state: String) -> void:
	var p: Dictionary = ResourceManager.WEATHER[state]
	if rain:
		rain.emitting = p["rain"] > 0.0
		rain.speed_scale = 0.8 + p["rain"] * 0.4
	_apply_fog()
	if splashes:
		splashes.emitting = p["rain"] > 0.0
	# Wet surfaces: darker albedo and much glossier, so lamps and neon smear on them.
	var wet: float = clampf(p["rain"] * 1.4, 0.0, 1.0)
	for e in _wet_mats:
		var wm: BaseMaterial3D = e[0]
		wm.roughness = lerpf(float(e[1]), float(e[1]) * 0.45, wet)
		wm.albedo_color = (e[2] as Color).darkened(0.3 * wet)
	for rm in _reflections:
		rm.set_shader_parameter("wet", lerpf(0.35, 1.0, wet))
	if post_fx:
		post_fx.set_rain(p["rain"])
	AudioManager.set_ambient({"rain_loop": p["rain"] * 0.9, "wind_loop": 0.25 + p["rain"] * 0.5})
	# Wind drives the rain sideways.
	if rain:
		rain.direction = Vector3(float(p.get("wind", 0.0)) * 0.5, -1.0, 0.0).normalized()
	update_cycle(true)
	# Streets turn glossy in the rain and dry slowly back to matte.
	var goal := clampf(0.55 + float(p["rain"]) * 0.45, 0.0, 1.0) if float(p["rain"]) > 0.0 else 0.0
	var tw := create_tween()
	tw.tween_method(_set_wet, _wet, goal, 4.0 if goal > _wet else 20.0)

func _set_wet(v: float) -> void:
	_wet = v
	for d in _dressed:
		if _wet_keys.has(d[0].get_meta("surface_key", "")):
			SurfaceKit.set_wet(d[0], v)
	# Rain and wind levels are set by the game controller (muffled indoors).

func _process(delta: float) -> void:
	_cycle_t -= delta
	if _cycle_t <= 0.0:
		_cycle_t = 0.5
		update_cycle()
	if follow and _splash:
		var outside: bool = follow.global_position.z < -6.0
		_splash.global_position = follow.global_position + Vector3(0, 0.03, -2.0)
		_splash.emitting = outside and rain.emitting and Settings.graphics_quality >= 1
	# Light shafts follow their lamp's flicker.
	for fc in _flicker_cones:
		var l: Light3D = fc[1]
		var e := l.light_energy / 3.4 if l.visible else 0.0
		fc[0].albedo_color.a = fc[2] * clampf(e, 0.0, 1.2)
	# High quality: only the street lamps closest to the camera cast shadows.
	if Settings.graphics_quality >= 2:
		_shadow_t -= delta
		if _shadow_t <= 0.0:
			_shadow_t = 0.5
			_update_lamp_shadows()
	# Lightning during storms
	if ResourceManager.weather == "storm":
		_lightning_t -= delta
		if _lightning_t <= 0.0:
			_lightning_t = randf_range(6.0, 16.0)
			_flash()
	# Survivors who appear on a condition we have no signal for (a build).
	_npc_check_t -= delta
	if _npc_check_t <= 0.0:
		_npc_check_t = 2.0
		refresh_npcs()
	# Sparks from the fallen line, until Tomas repairs it.
	_spark_t -= delta
	if _spark_t <= 0.0 and not GameState.has_flag("power_line_repaired"):
		_spark_t = randf_range(2.5, 7.0)
		_spark.restart()
		_spark.emitting = true
		_spark_light.light_energy = 3.0
		_spark_light.visible = true
		var tw := create_tween()
		tw.tween_property(_spark_light, "light_energy", 0.0, 0.35)
		tw.tween_callback(func(): _spark_light.visible = false)

func _update_lamp_shadows() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var focus := cam.global_position + (-cam.global_basis.z) * 9.0
	var sorted := _shadow_lights.duplicate()
	sorted.sort_custom(func(a, b): return a.global_position.distance_squared_to(focus) < b.global_position.distance_squared_to(focus))
	for i in sorted.size():
		sorted[i].shadow_enabled = i < SHADOWED_LAMPS and sorted[i].global_position.distance_to(focus) < 16.0

func _flash() -> void:
	for p in get_tree().get_nodes_in_group("post_fx"):
		p.lightning()
	var tw := create_tween()
	if post_fx:
		post_fx.flash(1.0)
	moon.light_energy = 3.5
	env.ambient_light_energy = 1.6
	tw.tween_property(moon, "light_energy", cycle_light, 0.35)
	tw.parallel().tween_property(env, "ambient_light_energy", cycle_ambient, 0.5)
	get_tree().create_timer(randf_range(0.6, 1.8)).timeout.connect(func(): AudioManager.play_sfx("thunder", -2.0, 0.1))

# ---------------------------------------------------------------- day and night

## Palettes for the sky light, ambient, sky and fog. NIGHT is the original
## look exactly, so night and the lab annex stay as they always were.
const PALETTES := {
	"night": {"top": Color(0.02, 0.03, 0.07), "horizon": Color(0.16, 0.2, 0.3), "ground": Color(0.12, 0.13, 0.18), "sky_e": 0.8,
		"amb": Color(0.32, 0.38, 0.52), "amb_e": 0.5, "fog": Color(0.16, 0.22, 0.32), "light": Color(0.55, 0.65, 0.9), "light_e": 0.32, "exp": 1.25},
	"dawn": {"top": Color(0.16, 0.18, 0.3), "horizon": Color(0.85, 0.5, 0.32), "ground": Color(0.3, 0.24, 0.22), "sky_e": 0.9,
		"amb": Color(0.55, 0.47, 0.45), "amb_e": 0.6, "fog": Color(0.5, 0.38, 0.33), "light": Color(1.0, 0.62, 0.4), "light_e": 0.6, "exp": 1.15},
	"day": {"top": Color(0.33, 0.38, 0.46), "horizon": Color(0.62, 0.65, 0.68), "ground": Color(0.36, 0.37, 0.38), "sky_e": 1.0,
		"amb": Color(0.6, 0.63, 0.68), "amb_e": 0.85, "fog": Color(0.52, 0.55, 0.6), "light": Color(1.0, 0.95, 0.86), "light_e": 1.1, "exp": 1.0},
	"dusk": {"top": Color(0.14, 0.13, 0.26), "horizon": Color(0.9, 0.42, 0.28), "ground": Color(0.28, 0.2, 0.2), "sky_e": 0.9,
		"amb": Color(0.52, 0.42, 0.45), "amb_e": 0.58, "fog": Color(0.48, 0.32, 0.3), "light": Color(1.0, 0.5, 0.32), "light_e": 0.55, "exp": 1.15},
}
## [hour, palette, sky light pitch, yaw]. The sun rises in the east (yaw
## -100), stands highest at midday and sets in the west; at night the light
## is the moon in its old place.
const KEYS := [
	[0.0, "night", -55.0, -30.0], [5.0, "night", -55.0, -30.0], [6.0, "dawn", -8.0, -100.0],
	[7.5, "day", -35.0, -60.0], [12.75, "day", -62.0, 0.0], [18.0, "day", -35.0, 60.0],
	[19.25, "dusk", -8.0, 100.0], [20.5, "night", -55.0, -30.0], [24.0, "night", -55.0, -30.0],
]

## Name of the part of the day: night, sunrise, day or sunset.
static func phase_at(hour: float) -> String:
	if hour < 5.0 or hour >= 20.5:
		return "night"
	if hour < 7.5:
		return "sunrise"
	if hour < 18.0:
		return "day"
	return "sunset"

## The blended look for an hour of the day, before weather.
static func sky_look(hour: float) -> Dictionary:
	hour = fposmod(hour, 24.0)
	var i := 0
	while i < KEYS.size() - 2 and hour >= float(KEYS[i + 1][0]):
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var t := clampf((hour - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var pa: Dictionary = PALETTES[a[1]]
	var pb: Dictionary = PALETTES[b[1]]
	var out := {}
	for k in pa.keys():
		if pa[k] is Color:
			out[k] = (pa[k] as Color).lerp(pb[k], t)
		else:
			out[k] = lerpf(float(pa[k]), float(pb[k]), t)
	out["pitch"] = lerpf(float(a[2]), float(b[2]), t)
	out["yaw"] = lerpf(float(a[3]), float(b[3]), t)
	return out

## How bright the day is at an hour: 0 at night, 1 in full daylight.
static func day_amount(hour: float) -> float:
	var n: Dictionary = PALETTES["night"]
	var d: Dictionary = PALETTES["day"]
	var l: Dictionary = sky_look(hour)
	return clampf((float(l["light_e"]) - float(n["light_e"])) / (float(d["light_e"]) - float(n["light_e"])), 0.0, 1.0)

func _fog_base() -> float:
	return [0.008, 0.012, 0.014][Settings.graphics_quality]

func _apply_fog() -> void:
	if env == null:
		return
	var p: Dictionary = ResourceManager.weather_params()
	env.fog_density = _fog_base() * (1.0 + float(p["rain"]) * 0.6 + float(p.get("fog", 0.0)) * 2.0)

## Moves the light, sky, ambient and fog to the clock and weather. Runs
## twice a second; the sky (which re-bakes its reflections) only changes
## when the colours have moved noticeably.
func update_cycle(force := false) -> void:
	if env == null or moon == null:
		return
	var h := 0.0 if underground else ResourceManager.hour()
	var l := sky_look(h)
	var p: Dictionary = ResourceManager.weather_params()
	var rain_v := float(p["rain"])
	var fog_v := float(p.get("fog", 0.0))
	var dayness := 0.0 if underground else day_amount(h)
	# Cloud and rain take the edge off daylight; fog flattens it.
	var dim := lerpf(1.0, 1.0 - rain_v * 0.45 - fog_v * 0.25, dayness)
	cycle_light = float(l["light_e"]) * dim
	cycle_ambient = float(l["amb_e"]) * lerpf(1.0, 1.0 - rain_v * 0.2 + fog_v * 0.1, dayness)
	moon.light_color = l["light"]
	moon.light_energy = cycle_light
	moon.rotation_degrees = Vector3(float(l["pitch"]), float(l["yaw"]), 0)
	env.ambient_light_color = l["amb"]
	env.ambient_light_energy = cycle_ambient
	env.tonemap_exposure = float(l["exp"])
	var grey := Color(0.3, 0.32, 0.35)
	var fog_c: Color = (l["fog"] as Color).lerp(grey, (rain_v * 0.3 + fog_v * 0.2) * dayness)
	env.fog_light_color = fog_c
	var top: Color = (l["top"] as Color).lerp(grey * 0.8, rain_v * 0.5 * dayness)
	var hor: Color = (l["horizon"] as Color).lerp(fog_c, maxf(rain_v * 0.4, fog_v * 0.7) * dayness)
	var ground: Color = l["ground"]
	var push := [top, hor, ground, float(l["sky_e"])]
	if force or _sky_changed(push):
		_sky_pushed = push
		sky_pushes += 1
		_sky_m.sky_top_color = top
		_sky_m.sky_horizon_color = hor
		_sky_m.ground_horizon_color = ground
		_sky_m.sky_energy_multiplier = float(l["sky_e"])
	_refresh_lamps()

func _sky_changed(push: Array) -> bool:
	if _sky_pushed.size() != push.size():
		return true
	for i in 3:
		var a: Color = _sky_pushed[i]
		var b: Color = push[i]
		if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.03:
			return true
	return absf(float(_sky_pushed[3]) - float(push[3])) > 0.03

func set_underground(v: bool) -> void:
	if underground != v:
		underground = v
		update_cycle(true)

## Street lamps: before restoration two are dead and one flickers; after,
## all seven burn steadily and a light sensor turns them off by day.
func _refresh_lamps() -> void:
	var restored := GameState.has_flag("restored_streetlights")
	var daytime := false
	if restored and not underground:
		var h := ResourceManager.hour()
		daytime = h >= 7.0 and h < 18.5
	for e in _street_lamps:
		var l = e[0]
		var m: StandardMaterial3D = e[1]
		var i: int = e[2]
		var on := not daytime and (restored or not DEAD_LAMPS.has(i))
		l.enabled_state = on
		l.flicker_chance = 0.0 if restored else (0.25 if i == FLICKER_LAMP else 0.01)
		m.emission_energy_multiplier = 3.5 if on else 0.0
		m.albedo_color = Color(0.7, 0.42, 0.18) if on else Color(0.18, 0.16, 0.14)

## Restoration state for tests and the HUD.
func lamps_lit() -> int:
	var n := 0
	for e in _street_lamps:
		if e[0].enabled_state:
			n += 1
	return n
