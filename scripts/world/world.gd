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
## Area scenes: each builds itself with the helpers below (see areas/).
## Loaded at runtime, not preloaded: the area scripts reference World, and a
## preload would make a compile-time cycle.
const WORKSHOP_SCENE := "res://scenes/world/workshop.tscn"
const STREET_SCENE := "res://scenes/world/street.tscn"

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
var _props_lamp_fx: Array = []       # street lamp heads, dressed by Props          # light shafts that need workshop power

func _ready() -> void:
	PBR.all.clear()
	props = Props.new(self)
	_build_environment()
	_add_area(WORKSHOP_SCENE)
	_add_area(STREET_SCENE)
	_build_rain()
	props.build()
	post_fx = PostFX.new()
	add_child(post_fx)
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
	EventBus.game_loaded.connect(func(): _refresh_power(); _refresh_flags())
	Settings.changed.connect(apply_quality)
	apply_quality()
	_refresh_power()
	_refresh_flags()
	_on_weather(ResourceManager.weather)

func _add_area(path: String) -> Node3D:
	var area := (load(path) as PackedScene).instantiate() as Node3D
	add_child(area)
	area.build(self)
	return area

# ---------------------------------------------------------------- helpers

func mat(key: String, color: Color, rough := 0.8, metal := 0.0, emission := Color.BLACK, e_energy := 0.0) -> BaseMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var set_name := PBR.set_for_key(key) if color.a > 0.99 else ""
	if set_name != "":
		var pm := PBR.make(set_name, color, clampf(rough + 0.15, 0.0, 1.0), metal)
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
	# Night sky with a sodium/neon city glow on the horizon. It is rarely seen
	# from the gameplay camera, but it lights the scene (ambient) and gives
	# wet and metal surfaces something to reflect.
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.07, 0.08, 0.12)
	sm.sky_horizon_color = Color(0.3, 0.22, 0.24)
	sm.sky_curve = 0.12
	sm.ground_bottom_color = Color(0.02, 0.025, 0.035)
	sm.ground_horizon_color = Color(0.2, 0.15, 0.16)
	sm.ground_curve = 0.08
	sm.sun_angle_max = 0.0
	sm.energy_multiplier = 1.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.3, 0.36, 0.52)
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 1.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.4
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.13, 0.17, 0.26)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.0
	env.fog_density = 0.012
	env.fog_sky_affect = 0.6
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
	env.fog_density = [0.008, 0.012, 0.014][q]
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

# ---------------------------------------------------------------- workshop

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

# ---------------------------------------------------------------- dynamics

func _refresh_power() -> void:
	var powered := ResourceManager.is_powered()
	var lights_on := ResourceManager.circuit_on("lights")
	for l in _workshop_lights:
		if l.has_method("_process") and "enabled_state" in l:
			l.enabled_state = lights_on
		else:
			l.visible = lights_on
	for c in _powered_fx:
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
	if _tower_status_mat:
		var online := NetworkManager.tower_online()
		var repaired := NetworkManager.tower_repaired()
		_tower_status_mat.emission = Color(0.2, 1.0, 0.4) if online else (Color(1.0, 0.75, 0.1) if repaired else Color(1, 0.15, 0.1))
	if _yagi_node:
		_yagi_node.visible = NetworkManager.yagi_mounted()
		# Map bearing (0 = north = -z) to a rotation around y.
		_yagi_node.rotation.y = -deg_to_rad(float(NetworkManager.tower_config.get("bearing_deg", 0.0)))
		_yagi_node.position.y = float(NetworkManager.tower_config.get("height", 15.0)) * 0.92 + 0.3

func refresh_markers() -> void:
	var targets := QuestManager.marker_targets()
	for id in interactables.keys():
		interactables[id].set_marker(targets.has(id))

func _on_weather(state: String) -> void:
	var p: Dictionary = ResourceManager.WEATHER[state]
	if rain:
		rain.emitting = p["rain"] > 0.0
		rain.speed_scale = 0.8 + p["rain"] * 0.4
	env.fog_density = [0.008, 0.012, 0.014][Settings.graphics_quality] * (1.0 + p["rain"] * 0.6)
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

func _process(delta: float) -> void:
	# High quality: only the street lamps closest to the camera cast shadows,
	# since each shadowed light re-draws everything it touches.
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
	# Sparks from the fallen line
	_spark_t -= delta
	if _spark_t <= 0.0:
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
	var tw := create_tween()
	if post_fx:
		post_fx.flash(1.0)
	moon.light_energy = 3.5
	env.ambient_light_energy = 1.6
	tw.tween_property(moon, "light_energy", 0.4, 0.35)
	tw.parallel().tween_property(env, "ambient_light_energy", 1.3, 0.5)
	get_tree().create_timer(randf_range(0.6, 1.8)).timeout.connect(func(): AudioManager.play_sfx("thunder", -2.0, 0.1))
