## Detail pass for the world: facade dressing, street furniture, overhead
## cables, wet-street reflections, fake volumetric light shafts and workshop
## clutter. Purely visual (no collisions), so gameplay and tests are untouched.
## Static pieces are merged by the world's batching pass afterwards.
extends RefCounted

const FX_SHADERS := {
	# Additive light shaft: bright at the source, fading with distance and at
	# silhouette edges so the cone reads as lit fog rather than geometry.
	"shaft": """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float intensity = 0.35;
uniform float height = 5.0;
varying float vy;
void vertex() { vy = VERTEX.y / height + 0.5; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float fall = smoothstep(0.0, 1.0, vy) * smoothstep(1.02, 0.8, vy);
	float noise = 0.85 + 0.15 * sin(TIME * 0.7 + vy * 9.0);
	ALBEDO = color.rgb * intensity * edge * fall * noise;
}
""",
	# Light reflected in the wet street: a soft streak stretched toward the
	# camera, broken up by moving ripples. `wet` follows the weather.
	"reflection": """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float intensity = 1.0;
uniform float wet = 1.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = UV - 0.5;
	float across = exp(-c.x * c.x * 28.0);
	float along = smoothstep(0.5, 0.0, abs(c.y)) ;
	float rip = vnoise(wpos.xz * vec2(3.5, 1.1) + vec2(0.0, TIME * 0.9)) * 0.45 + vnoise(wpos.xz * vec2(7.0, 2.0) - vec2(TIME * 0.4, 0.0)) * 0.25 + 0.3;
	float puddle = smoothstep(0.35, 0.7, vnoise(wpos.xz * 0.35));
	ALBEDO = color.rgb * intensity * wet * across * along * rip * mix(0.35, 1.0, puddle);
}
""",
	# Lit apartment windows: blinds, a warm/cold room gradient and per-window
	# variation from a world-position hash (survives mesh merging).
	"window": """
shader_type spatial;
render_mode unshaded;
uniform vec4 tint : source_color = vec4(1.0, 0.75, 0.4, 1.0);
uniform float energy = 1.4;
varying vec3 wpos;
varying vec3 lpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 cell = floor(vec2(wpos.x + wpos.z, wpos.y) / vec2(2.2, 3.0));
	float h = hash(cell);
	float fy = fract(wpos.y / 3.0 + 0.17);
	float blinds = mix(1.0, 0.55 + 0.45 * step(0.5, fract(wpos.y * 14.0)), step(0.45, h));
	float lamp = 0.6 + 0.4 * smoothstep(0.0, 1.0, fy);
	vec3 col = mix(tint.rgb, tint.rgb * vec3(0.8, 0.9, 1.2), step(0.8, h));
	float tv = step(0.88, h) * (0.6 + 0.4 * sin(TIME * 6.0 + h * 40.0));
	ALBEDO = col * energy * blinds * lamp * (0.6 + 0.5 * h) + vec3(0.2, 0.35, 0.9) * tv;
}
""",
}

var w  # World
var _shaders := {}

func _init(world) -> void:
	w = world

func build() -> void:
	var street: Node3D = w.get_node("Street")
	var ws: Node3D = w.get_node("Workshop")
	var fx := Node3D.new()
	fx.name = "FX"
	w.add_child(fx)
	var hi := Node3D.new()
	hi.name = "DetailHigh"
	w.add_child(hi)
	w._high_only.append(hi)
	_street_furniture(street, fx, hi)
	_facade_detail(street, hi)
	_overhead_cables(street)
	_neon_reflections(fx)
	for lp in w._props_lamp_fx:
		reflection(fx, lp, Color(1.0, 0.6, 0.3), 6.0, 1.4, 0.55)
	_workshop_detail(ws, fx, hi)

func shader_mat(kind: String, params := {}) -> ShaderMaterial:
	if not _shaders.has(kind):
		var sh := Shader.new()
		sh.code = FX_SHADERS[kind]
		_shaders[kind] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[kind]
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

## A cone of lit fog under a lamp.
func light_shaft(parent: Node3D, top: Vector3, height: float, radius: float, color: Color, intensity := 0.3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 20
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = shader_mat("shaft", {"color": color, "intensity": intensity, "height": height})
	mi.position = top - Vector3(0, height * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	w._volumetrics.append(mi)
	return mi

## A light's reflection streak on the wet ground, stretched toward the camera (+z).
func reflection(parent: Node3D, pos: Vector3, color: Color, length := 6.0, width := 1.6, intensity := 0.8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, length)
	mi.mesh = pm
	var m := shader_mat("reflection", {"color": color, "intensity": intensity})
	mi.material_override = m
	mi.position = Vector3(pos.x, 0.03, pos.z + length * 0.35)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	w._volumetrics.append(mi)
	w._reflections.append(m)
	return mi

## Sagging cable between two points, built from short segments.
func cable(parent: Node3D, a: Vector3, b: Vector3, sag: float, m: Material, segments := 10, radius := 0.018) -> void:
	var prev := a
	for i in range(1, segments + 1):
		var t := float(i) / segments
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var mid := (prev + p) * 0.5
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = prev.distance_to(p)
		cm.radial_segments = 5
		cm.rings = 1
		seg.mesh = cm
		seg.material_override = m
		parent.add_child(seg)
		seg.position = mid
		var dir := (p - prev).normalized()
		var axis := Vector3.UP.cross(dir)
		if axis.length() > 0.0001:
			seg.basis = Basis(axis.normalized(), Vector3.UP.angle_to(dir))
		prev = p

func sphere(parent: Node3D, r: float, pos: Vector3, m: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = squash
	parent.add_child(mi)
	return mi

func soft_stain(parent: Node3D, pos: Vector3, size: float, color: Color) -> void:
	# Cheap decal: a flat quad with a radial alpha falloff.
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size * randf_range(0.6, 1.0))
	mi.mesh = pm
	var key := "stain_%s" % color.to_html()
	if not w._mats.has(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = color
		m.roughness = 0.15
		m.metallic_specular = 0.8
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 64
		gt.height = 64
		m.albedo_texture = gt
		w._mats[key] = m
	mi.material_override = w._mats[key]
	mi.position = pos
	mi.rotation.y = randf() * TAU
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# ---------------------------------------------------------------- street

func _street_furniture(out: Node3D, fx: Node3D, hi: Node3D) -> void:
	var concrete: Material = w.mat("concrete_curb", Color(0.5, 0.5, 0.48), 0.9)
	var steel: Material = w.mat("metal_dark", Color(0.2, 0.21, 0.23), 0.5, 0.7)
	var iron: Material = w.mat("metal_iron", Color(0.12, 0.12, 0.13), 0.6, 0.8)
	# Kerbs along both sidewalks (street side), with gutters.
	w.box(out, Vector3(52, 0.16, 0.3), Vector3(0, 0.06, -9.15), concrete)
	w.box(out, Vector3(52, 0.16, 0.3), Vector3(0, 0.06, -36.45), concrete)
	# Manhole covers and storm drains.
	for p in [Vector3(-2, 0.012, -20), Vector3(9, 0.012, -31), Vector3(-15, 0.012, -26)]:
		var mh: MeshInstance3D = w.cyl(out, 0.45, 0.02, p, iron)
		mh.mesh.radial_segments = 18
	for x in [-18.0, -4.0, 10.0]:
		w.box(out, Vector3(0.9, 0.02, 0.35), Vector3(x, 0.012, -9.45), iron)
		w.box(out, Vector3(0.9, 0.02, 0.35), Vector3(x + 6, 0.012, -36.15), iron)
	# Garbage bags and cardboard by the dumpster and store.
	var bag: Material = w.mat("plastic_bag", Color(0.04, 0.045, 0.05), 0.25, 0.0)
	var card: Material = w.mat("crate_cardboard", Color(0.5, 0.38, 0.24), 1.0)
	for p in [Vector3(-16.6, 0.25, -28.9), Vector3(-16.2, 0.2, -27.5), Vector3(-12.8, 0.22, -40.2), Vector3(-13.5, 0.2, -39.6), Vector3(19.5, 0.22, -37.3)]:
		sphere(out, 0.38, p, bag, Vector3(1.0, 0.7, 0.9)).rotation.y = randf() * TAU
	for p in [Vector3(-15.8, 0.18, -29.6), Vector3(-2.2, 0.18, -40.0), Vector3(20.3, 0.2, -36.8)]:
		w.box(out, Vector3(0.55, 0.36, 0.45), p, card, false, randf() * PI)
	# Litter: paper scraps on the road.
	var paper: Material = w.mat("paper_litter", Color(0.75, 0.73, 0.68), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 26:
		var lp := Vector3(rng.randf_range(-20, 20), 0.015, rng.randf_range(-42, -9))
		var b: MeshInstance3D = w.box(out, Vector3(rng.randf_range(0.15, 0.35), 0.005, rng.randf_range(0.2, 0.3)), lp, paper)
		b.rotation.y = rng.randf() * TAU
	# Fire hydrant.
	var red: Material = w.mat("painted_hydrant", Color(0.6, 0.08, 0.06), 0.5, 0.2)
	var hp := Vector3(-8.5, 0, -8.6)
	w.cyl(out, 0.14, 0.6, hp + Vector3(0, 0.3, 0), red)
	w.cyl(out, 0.17, 0.08, hp + Vector3(0, 0.62, 0), red)
	sphere(out, 0.13, hp + Vector3(0, 0.68, 0), red)
	w.cyl(out, 0.06, 0.32, hp + Vector3(0, 0.42, 0), red).rotation_degrees.z = 90
	# Dead traffic light at the corner with a blinking amber lamp.
	var tl := Vector3(-20.5, 0, -10.2)
	w.cyl(out, 0.1, 5.2, tl + Vector3(0, 2.6, 0), steel)
	w.cyl(out, 0.07, 4.0, tl + Vector3(2.0, 5.0, 0), steel).rotation_degrees.z = 90
	w.box(out, Vector3(0.36, 1.0, 0.3), tl + Vector3(3.6, 4.5, 0), iron)
	for i in 3:
		w.cyl(out, 0.1, 0.06, tl + Vector3(3.6, 4.82 - i * 0.32, 0.16), w.mat("dark_lens%d" % i, [Color(0.2, 0.03, 0.03), Color(0.25, 0.15, 0.02), Color(0.02, 0.12, 0.05)][i], 0.1, 0.0)).rotation_degrees.x = 90
	var amber: StandardMaterial3D = w.emissive(Color(1.0, 0.6, 0.1), 4.0, true)
	var amber_mesh: MeshInstance3D = w.cyl(fx, 0.1, 0.07, tl + Vector3(3.6, 4.5, 0.17), amber)
	amber_mesh.rotation_degrees.x = 90
	var BlinkLight = load("res://scripts/world/blink_light.gd")
	var al: OmniLight3D = w.omni(fx, tl + Vector3(3.6, 4.3, 0.8), Color(1.0, 0.6, 0.1), 1.2, 6.0, BlinkLight)
	al.period = 1.2
	al.on_energy = 1.2
	al.mesh_mat = amber
	# Street name sign + no-parking sign.
	var sign_post := Vector3(19.5, 0, -9.3)
	w.cyl(out, 0.04, 3.0, sign_post + Vector3(0, 1.5, 0), steel)
	w.box(out, Vector3(1.3, 0.25, 0.03), sign_post + Vector3(0, 2.9, 0), w.mat("painted_sign_green", Color(0.05, 0.3, 0.15), 0.4, 0.3))
	w.label3d(out, "KESTREL AVE", sign_post + Vector3(0, 2.9, 0.025), Color(0.92, 0.95, 0.92), 16, 0, false)
	# Steam rising from a manhole (High only: transparent overdraw).
	var steam := CPUParticles3D.new()
	steam.position = Vector3(-2, 0.05, -20)
	steam.amount = 18
	steam.lifetime = 3.5
	steam.direction = Vector3.UP
	steam.spread = 12
	steam.gravity = Vector3(0.25, 0.35, 0)
	steam.initial_velocity_min = 0.4
	steam.initial_velocity_max = 0.8
	steam.scale_amount_min = 0.8
	steam.scale_amount_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(1, 1.6))
	steam.scale_amount_curve = sc
	var sq := QuadMesh.new()
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.albedo_texture = _soft_dot()
	sq.material = smat
	steam.mesh = sq
	var sg := Gradient.new()
	sg.set_color(0, Color(0.6, 0.65, 0.75, 0.0))
	sg.add_point(0.2, Color(0.6, 0.65, 0.75, 0.22))
	sg.set_color(sg.get_point_count() - 1, Color(0.6, 0.65, 0.75, 0.0))
	steam.color_ramp = sg
	hi.add_child(steam)

static var _dot_tex: GradientTexture2D
static func _soft_dot() -> GradientTexture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_dot_tex = GradientTexture2D.new()
		_dot_tex.gradient = g
		_dot_tex.fill = GradientTexture2D.FILL_RADIAL
		_dot_tex.fill_from = Vector2(0.5, 0.5)
		_dot_tex.fill_to = Vector2(0.5, 0.0)
		_dot_tex.width = 64
		_dot_tex.height = 64
	return _dot_tex

## Ledges, parapets, drainpipes, AC units, a fire escape and rooftop clutter
## on the facades that frame the street.
func _facade_detail(out: Node3D, hi: Node3D) -> void:
	var ledge: Material = w.mat("concrete_ledge", Color(0.45, 0.45, 0.43), 0.9)
	var pipe: Material = w.mat("metal_pipe", Color(0.3, 0.32, 0.33), 0.5, 0.6)
	var ac: Material = w.mat("painted_ac", Color(0.62, 0.62, 0.6), 0.6, 0.3)
	var rail: Material = w.mat("metal_rail", Color(0.12, 0.12, 0.13), 0.5, 0.8)
	# West facade (x = -23, faces +x), 16 m tall; east facade (x = 23, faces -x), 20 m.
	for side in [[-23.0, 16.0, 1.0], [23.0, 20.0, -1.0]]:
		var x: float = side[0]
		var hgt: float = side[1]
		var n: float = side[2]
		var floors := int(hgt / 3.0)
		for f in range(1, floors + 1):
			w.box(out, Vector3(0.25, 0.18, 36), Vector3(x + n * 0.12, f * 3.0 + 0.6, -26), ledge)
		w.box(out, Vector3(0.6, 0.6, 36.4), Vector3(x + n * 0.1, hgt + 0.3, -26), ledge)  # parapet cap
		for z in [-12.5, -27.0, -40.0]:
			w.cyl(out, 0.07, hgt, Vector3(x + n * 0.3, hgt * 0.5, z), pipe)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(x) * 13)
		for i in 9:
			var z := rng.randf_range(-42, -10)
			var y := 3.0 * rng.randi_range(1, floors - 1) + 1.4
			w.box(out, Vector3(0.6, 0.55, 0.9), Vector3(x + n * 0.55, y, z), ac)
			w.box(out, Vector3(0.02, 0.4, 0.4), Vector3(x + n * 0.86, y, z), rail)  # fan grille
	# Fire escape on the east building: landings + railings + ladders per floor.
	var fe_z := -21.0
	for f in range(1, 6):
		var y := f * 3.0 + 0.2
		w.box(out, Vector3(1.2, 0.06, 3.2), Vector3(22.4, y, fe_z), rail)
		w.box(out, Vector3(0.04, 0.9, 3.2), Vector3(21.82, y + 0.45, fe_z), rail)
		for dz in [-1.6, 1.6]:
			w.cyl(out, 0.025, 0.95, Vector3(21.82, y + 0.47, fe_z + dz), rail)
		var ladder: MeshInstance3D = w.box(out, Vector3(0.5, 3.3, 0.06), Vector3(22.3, y + 1.4, fe_z - 1.0), rail)
		ladder.rotation_degrees.x = 25
	# Rooftop water tank and antennas, seen at the top of the frame.
	var wood: Material = w.mat("wood_tank", Color(0.35, 0.25, 0.17), 0.9)
	var tank := Vector3(-21.5, 16.0, -33)
	for c in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)]:
		w.cyl(hi, 0.06, 2.0, tank + Vector3(c.x, 1.0, c.y), rail)
	w.cyl(hi, 1.2, 2.4, tank + Vector3(0, 3.2, 0), wood)
	w.cyl(hi, 1.3, 0.6, tank + Vector3(0, 4.7, 0), w.mat("metal_cap", Color(0.25, 0.25, 0.26), 0.5, 0.7), false, 0.1)
	for i in 4:
		w.cyl(hi, 0.03, 3.0 + i, Vector3(21.5 + i * 0.4, 20.0 + (3.0 + i) * 0.5, -14 - i * 3.0), rail)
	# Billboard on the east building with a neon frame.
	var bb := Vector3(22.85, 11.5, -32.0)
	w.box(out, Vector3(0.15, 3.2, 6.2), bb, w.mat("dark_billboard", Color(0.05, 0.05, 0.06), 0.5))
	var frame: StandardMaterial3D = w.emissive(Color(1.0, 0.2, 0.75), 3.0)
	for dz in [-3.05, 3.05]:
		w.box(out, Vector3(0.08, 3.2, 0.08), bb + Vector3(-0.1, 0, dz), frame)
	for dy in [-1.6, 1.6]:
		w.box(out, Vector3(0.08, 0.08, 6.1), bb + Vector3(-0.1, dy, 0), frame)
	w.label3d(out, "STAY\nCONNECTED", bb + Vector3(-0.1, 0.0, 0), Color(0.4, 0.95, 1.0), 120, -PI / 2)
	w.omni(out, bb + Vector3(-2.0, 0, 0), Color(1.0, 0.3, 0.8), 1.4, 8.0)

func _overhead_cables(out: Node3D) -> void:
	var cab: Material = w.mat("cable_overhead", Color(0.03, 0.03, 0.035), 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var z := -12.0 - i * 4.3 + rng.randf_range(-1, 1)
		var y1 := rng.randf_range(7.5, 11.0)
		var y2 := rng.randf_range(8.0, 13.0)
		cable(out, Vector3(-22.9, y1, z), Vector3(22.9, y2, z + rng.randf_range(-3, 3)), rng.randf_range(1.0, 2.2), cab, 14)
	# Lines from the utility pole to the workshop roof.
	cable(out, Vector3(12, 7.5, -10.5), Vector3(4, 4.2, -6.2), 0.6, cab, 8)
	cable(out, Vector3(12.6, 7.5, -10.5), Vector3(22.9, 9.0, -12.0), 0.5, cab, 8)

func _neon_reflections(fx: Node3D) -> void:
	# Pairs: where a light hangs, and how its smear lands on the wet ground.
	reflection(fx, Vector3(-8, 0, -42.0), Color(0.2, 0.9, 1.0), 7.0, 6.0, 0.9)   # ELECTRONICS
	reflection(fx, Vector3(-11, 0, -41.5), Color(1.0, 0.25, 0.6), 5.0, 2.5, 0.6)  # 24h repair
	reflection(fx, Vector3(-20.8, 0, -20), Color(1.0, 0.2, 0.3), 6.0, 2.0, 0.7)    # HOTEL
	reflection(fx, Vector3(20.8, 0, -30), Color(0.3, 1.0, 0.5), 5.0, 2.0, 0.6)     # PHARMACY
	reflection(fx, Vector3(20.5, 0, -32), Color(1.0, 0.3, 0.8), 6.0, 2.5, 0.5)     # billboard
	reflection(fx, Vector3(0, 0, -6.6), Color(1.0, 0.65, 0.3), 3.5, 3.0, 0.5)      # workshop sign
	reflection(fx, Vector3(-3.5, 0, -12.5), Color(1.0, 0.5, 0.18), 3.0, 1.5, 0.6)  # burn barrel

# ---------------------------------------------------------------- workshop

func _workshop_detail(ws: Node3D, fx: Node3D, hi: Node3D) -> void:
	var steel: Material = w.mat("metal_duct", Color(0.5, 0.52, 0.54), 0.45, 0.7)
	var cab: Material = w.mat("cable_ws", Color(0.04, 0.04, 0.045), 0.5)
	var rubber: Material = w.mat("dark_rubber", Color(0.06, 0.06, 0.065), 0.9)
	# Ventilation duct along the ceiling with hangers.
	var duct: MeshInstance3D = w.box(ws, Vector3(0.5, 0.4, 11.0), Vector3(-2.2, 3.7, 0.2), steel)
	duct.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [-4.5, -1.5, 1.5, 4.5]:
		w.box(ws, Vector3(0.6, 0.04, 0.04), Vector3(-2.2, 3.92, z), steel)
	# Cables sagging between ceiling lamps and to the wall.
	cable(ws, Vector3(-4.0, 3.55, 0.0), Vector3(3.5, 3.55, 0.5), 0.35, cab, 10, 0.015)
	cable(ws, Vector3(0, 3.55, -3.8), Vector3(-4.0, 3.55, 0.0), 0.25, cab, 8, 0.015)
	cable(ws, Vector3(3.5, 3.55, 0.5), Vector3(7.6, 3.2, 1.6), 0.3, cab, 8, 0.015)
	# Wall fuse box and conduit near the door.
	w.box(ws, Vector3(0.6, 0.8, 0.15), Vector3(-2.2, 2.0, -5.72), w.mat("painted_fusebox", Color(0.6, 0.6, 0.55), 0.5, 0.3))
	w.cyl(ws, 0.03, 1.6, Vector3(-2.2, 3.2, -5.72), steel)
	# Tyre stack and a pallet in the corner.
	var tp := Vector3(-0.6, 0, 3.3)
	for i in 3:
		var t: MeshInstance3D = w.cyl(ws, 0.36, 0.24, tp + Vector3(randf_range(-0.03, 0.03), 0.12 + i * 0.25, 0), rubber, false, 0.36)
		t.mesh.radial_segments = 16
	var pal := Vector3(-5.4, 0, 4.6)
	for i in 5:
		w.box(ws, Vector3(1.2, 0.03, 0.14), pal + Vector3(0, 0.15, -0.45 + i * 0.225), w.mat("wood_pallet", Color(0.55, 0.42, 0.28), 0.9))
	for dx in [-0.5, 0.0, 0.5]:
		w.box(ws, Vector3(0.1, 0.12, 1.0), pal + Vector3(dx, 0.06, 0), w.mat("wood_pallet", Color(0.55, 0.42, 0.28), 0.9))
	# Cable reel and a toolbox on the floor.
	var reel: MeshInstance3D = w.cyl(ws, 0.3, 0.3, Vector3(2.4, 0.3, 4.6), w.mat("painted_reel", Color(0.85, 0.55, 0.1), 0.6, 0.2))
	reel.rotation_degrees.x = 90
	w.box(ws, Vector3(0.6, 0.3, 0.3), Vector3(-6.0, 0.15, -3.6), w.mat("painted_toolbox", Color(0.7, 0.12, 0.1), 0.5, 0.3))
	# Oil stains and puddles of drip under the door (soft decals).
	for p in [Vector3(-1.5, 0.006, -1.0), Vector3(2.5, 0.006, 2.0), Vector3(-5.0, 0.006, 2.4), Vector3(0.3, 0.006, -5.2)]:
		soft_stain(ws, p, randf_range(0.8, 1.6), Color(0.03, 0.03, 0.03, 0.55))
	# Blue street light spilling through the north windows: light shafts.
	for wx in [-5.5, 4.0]:
		var sh := light_shaft(fx, Vector3(wx, 2.6, -5.7), 3.2, 1.3, Color(0.35, 0.55, 1.0), 0.12)
		sh.rotation_degrees.x = -38
		sh.position.z += 1.3
	# Warm cones under the ceiling lamps (only when powered; see World).
	for lp in [Vector3(-4.0, 3.3, 0.0), Vector3(3.5, 3.3, 0.5), Vector3(0, 3.3, -3.8)]:
		var cone := light_shaft(fx, lp, 3.3, 1.7, Color(1.0, 0.75, 0.45), 0.08)
		w._powered_fx.append(cone)
	# Dust motes drifting in the light (High only).
	var dust := CPUParticles3D.new()
	dust.position = Vector3(0, 1.8, 0)
	dust.amount = 60
	dust.lifetime = 8.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(7, 1.5, 5)
	dust.gravity = Vector3(0, -0.01, 0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.08
	dust.spread = 180
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.2
	var dq := QuadMesh.new()
	dq.size = Vector2(0.035, 0.035)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.albedo_color = Color(1.0, 0.9, 0.75, 0.35)
	dm.albedo_texture = _soft_dot()
	dq.material = dm
	dust.mesh = dq
	hi.add_child(dust)
