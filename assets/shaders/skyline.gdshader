// The far city: silhouettes that fade into the haze, with a window grid that
// lights up as you bring the network back.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
global uniform float sl_life;
global uniform float sl_dark;
uniform vec3 haze;
uniform vec3 body;
uniform float thick = 1.0;
varying float dist;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	// UV is in window units, UV2.x identifies the building, COLOR.r = shade.
	vec2 id = floor(UV);
	vec2 p = fract(UV);
	float glass = step(0.22, p.x) * step(p.x, 0.80) * step(0.24, p.y) * step(p.y, 0.76) * COLOR.g;
	float h = hash(id + UV2.x * 57.0);
	float block = hash(vec2(UV2.x * 91.0, floor(id.y / 3.0)));
	float on = step(h, mix(0.012, 0.42, sl_life) * (0.35 + block * 1.3));
	float blur = clamp(fwidth(UV.x) * 1.4, 0.0, 1.0);
	float cover = mix(glass * on, 0.27 * COLOR.g * mix(0.012, 0.42, sl_life), blur);
	vec3 warm = mix(vec3(1.0, 0.66, 0.32), vec3(0.72, 0.85, 1.0), step(0.82, fract(h * 53.0)));
	vec3 c = body * COLOR.r * mix(1.0, 0.80, glass * (1.0 - blur));
	float f = 1.0 - exp(-dist * 0.0105 * thick);
	c = mix(c, haze, f);
	c += warm * cover * sl_dark * 1.15 * (1.0 - f * 0.72);
	ALBEDO = c;
}
