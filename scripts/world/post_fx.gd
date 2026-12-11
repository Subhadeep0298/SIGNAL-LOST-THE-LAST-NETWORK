## Screen-space finishing pass drawn between the 3D world and the HUD:
## lens vignette, film grain, subtle chromatic aberration at the edges,
## rain-on-lens streaks while it rains, and a lightning flash.
## Medium quality uses a cheap overlay (no screen copy); High reads the
## rendered frame for the chromatic aberration and lens effects.
extends CanvasLayer

const SHADER_HIGH := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.55;
uniform float grain = 0.045;
uniform float aberration = 0.5;
uniform float rain = 0.0;
uniform float flash = 0.0;
uniform vec3 grade_shadows = vec3(0.92, 0.98, 1.08);
uniform vec3 grade_highlights = vec3(1.06, 1.0, 0.94);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	// Rain running down the lens: vertical wobbling streaks that refract.
	vec2 ruv = uv;
	if (rain > 0.0) {
		float col = floor(uv.x * 46.0);
		float speed = 0.25 + hash(vec2(col, 1.0)) * 0.6;
		float y = fract(uv.y * 0.6 - TIME * speed + hash(vec2(col, 7.0)));
		float lane = abs(fract(uv.x * 46.0) - 0.5);
		float drop = smoothstep(0.18, 0.0, lane) * smoothstep(0.0, 0.08, y) * smoothstep(0.35, 0.1, y);
		drop *= step(0.62, hash(vec2(col, floor(TIME * speed + hash(vec2(col, 3.0)) * 10.0))));
		ruv += vec2(drop * 0.006, drop * 0.01) * rain;
	}
	vec2 dir = c * aberration * r2 * 0.02;
	vec3 col;
	col.r = textureLod(screen_tex, ruv + dir, 0.0).r;
	col.g = textureLod(screen_tex, ruv, 0.0).g;
	col.b = textureLod(screen_tex, ruv - dir, 0.0).b;
	// Split tone: cool shadows, warm highlights.
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col *= mix(grade_shadows, grade_highlights, smoothstep(0.1, 0.7, l));
	col += flash * vec3(0.55, 0.62, 0.8);
	float v = smoothstep(0.85, 0.2, r2 * 2.2 * vignette + 0.1);
	col *= mix(0.35, 1.0, v);
	col += (hash(uv * 512.0 + fract(TIME) * 37.0) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
"""

const SHADER_LOW := """
shader_type canvas_item;
render_mode unshaded;
uniform float vignette = 0.55;
uniform float grain = 0.03;
uniform float flash = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 c = UV - 0.5;
	float r2 = dot(c, c);
	float v = smoothstep(0.85, 0.2, r2 * 2.2 * vignette + 0.1);
	float g = (hash(UV * 512.0 + fract(TIME) * 37.0) - 0.5) * grain;
	vec4 dark = vec4(0.0, 0.0, 0.02, (1.0 - v) * 0.65);
	COLOR = mix(dark, vec4(0.6, 0.68, 0.85, 1.0), flash) + vec4(vec3(g), abs(g));
}
"""

var rect: ColorRect
var _mat_high: ShaderMaterial
var _mat_low: ShaderMaterial
var _flash := 0.0

func _ready() -> void:
	layer = 1
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	_mat_high = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER_HIGH
	_mat_high.shader = sh
	_mat_low = ShaderMaterial.new()
	var sl := Shader.new()
	sl.code = SHADER_LOW
	_mat_low.shader = sl

func apply_quality(q: int) -> void:
	rect.visible = q >= 1
	rect.material = _mat_high if q >= 2 else _mat_low

func set_rain(amount: float) -> void:
	_mat_high.set_shader_parameter("rain", amount)

func flash(strength := 1.0) -> void:
	_flash = strength

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 3.0, 0.0)
		var m: ShaderMaterial = rect.material
		if m:
			m.set_shader_parameter("flash", _flash * 0.35)
