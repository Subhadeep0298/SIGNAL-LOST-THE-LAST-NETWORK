## Screen-space finish over the 3D view, under the HUD: a cool-shadow and
## warm-highlight grade, vignette, fine film grain and (on High) a touch of
## lens colour fringing at the edges. Off on Low graphics quality.
class_name PostFX
extends CanvasLayer

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.42;
uniform float grain = 0.035;
uniform float fringe = 0.0;
uniform float grade = 1.0;
uniform float flash = 0.0;
uniform float hurt = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float d = length(c * vec2(1.2, 1.0));
	vec3 col;
	if (fringe > 0.0) {
		vec2 off = c * d * fringe;
		col.r = texture(screen_tex, uv - off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv + off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	// Split tone: teal in the shadows, amber in the highlights.
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 shadows = vec3(0.86, 1.0, 1.12);
	vec3 highs = vec3(1.08, 1.0, 0.9);
	col = mix(col, col * mix(shadows, highs, smoothstep(0.15, 0.75, l)), grade);
	// Lift the blacks a little toward deep blue: night, not void.
	col = max(col, vec3(0.008, 0.012, 0.024) * grade);
	col += vec3(0.75, 0.85, 1.0) * flash;
	// Vignette, red-tinted when health is low.
	float v = smoothstep(0.35, 0.95, d);
	col *= 1.0 - v * vignette;
	col = mix(col, col * vec3(1.0, 0.35, 0.3) + vec3(0.12, 0.0, 0.0) * v, v * hurt);
	// Film grain, re-seeded every frame.
	float n = hash(uv * 1000.0 + fract(TIME * 7.13) * 100.0) - 0.5;
	col += n * grain;
	COLOR = vec4(col, 1.0);
}
"""

var rect: ColorRect
var mat: ShaderMaterial

func _ready() -> void:
	layer = 1   # above the 3D view, below the HUD (layer 10)
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	add_child(rect)
	Settings.changed.connect(apply_quality)
	apply_quality()

func apply_quality() -> void:
	var q := Settings.graphics_quality
	visible = q >= 1
	mat.set_shader_parameter("fringe", 0.004 if q >= 2 else 0.0)
	mat.set_shader_parameter("grain", 0.010)
	mat.set_shader_parameter("vignette", 0.30)
	mat.set_shader_parameter("grade", 0.75)

## Lightning: a quick white-blue lift of the whole frame.
func lightning() -> void:
	var tw := create_tween()
	mat.set_shader_parameter("flash", 0.22)
	tw.tween_method(func(v): mat.set_shader_parameter("flash", v), 0.22, 0.0, 0.45)

func _process(_delta: float) -> void:
	var h := 0.0
	if GameState.in_game and GameState.health < 30.0:
		h = (30.0 - GameState.health) / 30.0 * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004))
	mat.set_shader_parameter("hurt", h)
