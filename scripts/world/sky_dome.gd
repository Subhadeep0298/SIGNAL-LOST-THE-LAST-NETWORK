## The visible sky and the far city. Both follow the player's area, never the
## camera's rotation. Colours come from World.update_cycle.
class_name SkyDome
extends Node3D

var sky_mat := ShaderMaterial.new()
var city_mat := ShaderMaterial.new()
var ground_mat := StandardMaterial3D.new()
var dome: MeshInstance3D
var city: Node3D
var land: MeshInstance3D
var water: MeshInstance3D
var _beacon: StandardMaterial3D
var _t := 0.0

func _ready() -> void:
	name = "SkyDome"
	sky_mat.shader = load("res://assets/shaders/sky_dome.gdshader")
	sky_mat.render_priority = -100
	sky_mat.set_shader_parameter("cloud_tex", load("res://assets/shaders/clouds.png"))
	dome = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 380.0
	s.height = 760.0
	s.radial_segments = 32
	s.rings = 20
	dome.mesh = s
	dome.material_override = sky_mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.extra_cull_margin = 1000.0
	add_child(dome)
	city = Node3D.new()
	add_child(city)
	city_mat.shader = load("res://assets/shaders/skyline.gdshader")
	_build_city()
	land = _disc(ground_mat, -0.22)
	ground_mat.roughness = 0.95
	var sea := ShaderMaterial.new()
	sea.shader = load("res://assets/shaders/sea.gdshader")
	sea.set_shader_parameter("normal_tex", load("res://afterlight/tex/sea_n.png"))
	sea.set_shader_parameter("albedo_tex", load("res://afterlight/tex/sea.png"))
	water = _disc(sea, -0.20)

func _disc(m: Material, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(700, 700)
	mi.mesh = p
	mi.material_override = m
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## Rings of buildings, then hills with the old transmitter mast. One mesh per
## quarter of the horizon, so three of the four are culled.
func _build_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1043
	var tools := []
	for q in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)
	for ring in [[58.0, 78.0, 46, 9.0, 20.0], [88.0, 124.0, 64, 14.0, 44.0], [138.0, 190.0, 72, 22.0, 78.0]]:
		for i in int(ring[2]):
			var a: float = (i + rng.randf_range(-0.3, 0.3)) / float(ring[2]) * TAU
			var r := rng.randf_range(ring[0], ring[1])
			var h := lerpf(ring[3], ring[4], pow(rng.randf(), 2.2))
			var w := rng.randf_range(7.0, 15.0)
			var d := rng.randf_range(7.0, 13.0)
			var at := Vector3(sin(a) * r, 0, cos(a) * r)
			var st: SurfaceTool = tools[int(fposmod(a, TAU) / TAU * 4.0) % 4]
			var id := rng.randf()
			var yaw := roundf(a / (PI / 2)) * PI / 2 + rng.randf_range(-0.14, 0.14)
			_block(st, at, Vector3(w, h, d), yaw, id, rng.randf_range(0.7, 1.15), 1.0)
			if h > 24.0 and rng.randf() < 0.6:       # setback storeys
				_block(st, at + Vector3(0, h, 0), Vector3(w * 0.62, h * 0.24, d * 0.62), yaw, id + 0.3, 0.95, 1.0)
			if rng.randf() < 0.5:                    # plant room or tank
				_block(st, at + Vector3(rng.randf_range(-2, 2), h, 0), Vector3(2.6, rng.randf_range(1.6, 3.4), 2.4), yaw, id, 0.7, 0.0)
			if rng.randf() < 0.35:                   # whip mast
				_block(st, at + Vector3(rng.randf_range(-2, 2), h, 0), Vector3(0.22, rng.randf_range(4, 9), 0.22), yaw, id, 0.6, 0.0)
	for i in 40:                                     # hills
		var a := i / 40.0 * TAU
		_hill(tools[int(a / TAU * 4.0) % 4], a, TAU / 40.0, 245.0)
	# The mast on Kestrel Ridge, north-east.
	var m := Vector3(sin(2.55) * 232.0, 26.0, cos(2.55) * 232.0)
	for leg in [-1.0, 1.0]:
		_block(tools[1], m + Vector3(leg * 1.6, 0, 0), Vector3(0.8, 44, 0.8), 0.0, 0.0, 0.5, 0.0)
	for k in 9:
		_block(tools[1], m + Vector3(0, 3.0 + k * 4.8, 0), Vector3(3.6, 0.5, 0.5), 0.0, 0.0, 0.5, 0.0)
	for st in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = city_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(mi)
	_beacon = StandardMaterial3D.new()
	_beacon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon.disable_fog = true
	_beacon.albedo_color = Color(1, 0.16, 0.08)
	for y in [14.0, 30.0, 45.0]:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.9
		sm.height = 1.8
		sm.radial_segments = 8
		sm.rings = 4
		b.mesh = sm
		b.material_override = _beacon
		b.position = m + Vector3(0, y, 0)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(b)

func _block(st: SurfaceTool, base: Vector3, size: Vector3, yaw: float, id: float, shade: float, glass: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var hw := size.x * 0.5
	var hd := size.z * 0.5
	for f in 4:
		var turn := b * Basis(Vector3.UP, f * PI / 2)
		var half := hw if f % 2 == 0 else hd
		var depth := hd if f % 2 == 0 else hw
		var cols := maxf(floorf(half * 2.0 / 1.9), 1.0)
		var rows := maxf(floorf(size.y / 2.9), 1.0)
		var p := [Vector3(-half, 0, depth), Vector3(half, 0, depth), Vector3(half, size.y, depth), Vector3(-half, size.y, depth)]
		var uv := [Vector2(0, rows), Vector2(cols, rows), Vector2(cols, 0), Vector2(0, 0)]
		st.set_color(Color(shade * (1.0 if f % 2 == 0 else 0.82), glass, 0))
		st.set_uv2(Vector2(id + f * 0.21, 0))
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[i])
			st.add_vertex(base + turn * p[i])

func _hill(st: SurfaceTool, a: float, step: float, r: float) -> void:
	var top := func(x: float) -> float:
		return 13.0 + 8.0 * sin(x * 3.0 + 0.4) + 5.0 * sin(x * 7.0) + 14.0 * exp(-pow(wrapf(x - 2.55, -PI, PI) / 0.34, 2.0))
	st.set_color(Color(0.62, 0, 0))
	st.set_uv2(Vector2.ZERO)
	st.set_uv(Vector2.ZERO)
	var b := a + step
	var p := [Vector3(sin(a) * r, -1, cos(a) * r), Vector3(sin(b) * r, -1, cos(b) * r), Vector3(sin(b) * r, top.call(b), cos(b) * r), Vector3(sin(a) * r, top.call(a), cos(a) * r)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(p[i])

## kind: "city", "coast" (sea to the north), "sea" (all round), "none" (indoors).
func set_place(at: Vector3, kind: String) -> void:
	position = at
	visible = kind != "none"
	city.visible = kind in ["city", "coast"]
	# The harbour looks out over open water, so its northern half has no city.
	for i in 4:
		city.get_child(i).visible = kind != "coast" or i in [0, 3]
	land.visible = kind == "city"
	water.visible = kind in ["coast", "sea"]

func look(l: Dictionary) -> void:
	for k in ["top", "horizon", "fog", "light_col"]:
		var c: Color = l[k]
		sky_mat.set_shader_parameter(k, Vector3(c.r, c.g, c.b))
	for k in ["light_dir", "night", "cover", "wind"]:
		sky_mat.set_shader_parameter(k, l[k])
	var h: Color = l["fog"]
	city_mat.set_shader_parameter("haze", Vector3(h.r, h.g, h.b))
	var b: Color = l["body"]
	city_mat.set_shader_parameter("body", Vector3(b.r, b.g, b.b))
	city_mat.set_shader_parameter("thick", l["thick"])
	ground_mat.albedo_color = Color(0.10, 0.11, 0.11)

func flash(v: float) -> void:
	sky_mat.set_shader_parameter("flash", v)

func _process(delta: float) -> void:
	_t += delta
	var on := pow(maxf(sin(_t * 1.9), 0.0), 3.0)
	_beacon.albedo_color = Color(0.25, 0.03, 0.02).lerp(Color(1.0, 0.2, 0.1), on)
	_beacon.emission_enabled = on > 0.3
	_beacon.emission = Color(1.0, 0.15, 0.08) * 2.0
