// Open water: two sheets of waves crossing, brightest at a low angle.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float sl_wind;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz;
	float t = TIME * (0.5 + sl_wind * 0.5);
	vec2 a = texture(normal_tex, p * 0.085 + vec2(t * 0.021, t * 0.013)).xy * 2.0 - 1.0;
	vec2 b = texture(normal_tex, p * 0.031 - vec2(t * 0.009, t * 0.014)).xy * 2.0 - 1.0;
	float far = clamp(distance(CAMERA_POSITION_WORLD, wpos) / 90.0, 0.0, 1.0);
	vec2 s = (a * 0.6 + b) * mix(0.55, 0.12, far);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(s.x, 1.0, -s.y)), 0.0)).xyz);
	vec3 foam = texture(albedo_tex, p * 0.045 + b * 0.02 + vec2(t * 0.012, 0.0)).rgb;
	ALBEDO = foam * 0.42;
	ROUGHNESS = mix(0.09, 0.22, far);
	SPECULAR = 0.6;
}
