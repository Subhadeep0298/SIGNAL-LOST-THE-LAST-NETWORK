// Abandoned vehicles: faded paint, rust creeping up from the sills, road dirt,
// and glass. Vertex colour alpha 0 = bodywork, 1 = fixed paint. UV.x = baked
// ambient occlusion, UV.y = 1 on glass.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
global uniform float sl_wet;
global uniform vec4 sl_sky : source_color;
uniform vec3 base : source_color = vec3(0.4, 0.1, 0.09);
uniform float rust = 0.5;
uniform sampler2D grime_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying vec3 on;

void vertex() {
	p = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec2 side = vec2(p.z, p.y);
	vec2 q = abs(on.y) > 0.6 ? p.xz : (abs(on.x) > 0.5 ? side : p.xy);
	float g = texture(grime_tex, q * 0.42).r;
	float f = texture(grime_tex, q * 1.7 + 0.3).r;
	float body = 1.0 - COLOR.a;
	float low = 1.0 - smoothstep(0.2, 1.1, p.y);
	float r = smoothstep(0.62, 0.74, g * 0.6 + f * 0.4 + low * 0.16 + (rust - 0.5) * 0.3) * body;
	vec3 paint = mix(pow(COLOR.rgb, vec3(1.6)), base * (0.82 + 0.3 * g), body);
	vec3 rusty = mix(vec3(0.16, 0.055, 0.02), vec3(0.32, 0.13, 0.045), f);
	vec3 c = mix(paint, rusty, r);
	float dirt = clamp(low * 0.75 + smoothstep(0.5, 0.8, f) * 0.35, 0.0, 0.8) * (1.0 - 0.45 * sl_wet);
	c = mix(c, vec3(0.085, 0.075, 0.06), dirt * 0.65);
	float glass = step(0.5, UV.y);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c * (0.45 + 0.55 * UV.x);
	AO = UV.x;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mix(mix(mix(0.42, 0.24, sl_wet), 0.9, max(r, dirt * 0.8)), 0.08 + dirt * 0.4, glass);
	SPECULAR = 0.5;
	EMISSION = sl_sky.rgb * fres * mix(0.12 * (1.0 - r), 0.6, glass) * UV.x;
}
