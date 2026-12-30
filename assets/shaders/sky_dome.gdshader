// The sky you see: gradient, sun or moon, stars and two drifting cloud decks.
// (Reflections use the cheap procedural sky in world.gd, so this can animate
// without re-baking anything.)
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
uniform vec3 top;
uniform vec3 horizon;
uniform vec3 fog;
uniform vec3 light_col;
uniform vec3 light_dir;          // towards the sun or moon
uniform float night = 0.0;
uniform float cover = 0.5;       // cloud cover
uniform float flash = 0.0;
uniform float wind = 0.2;
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
varying vec3 dir;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() {
	dir = VERTEX;
}
void fragment() {
	vec3 d = normalize(dir);
	float y = max(d.y, 0.0);
	vec3 c = mix(horizon, top, pow(smoothstep(0.0, 0.62, y), 0.62));
	float s = max(dot(d, light_dir), 0.0);
	// Warm (or silver) scatter round the light, strongest near the horizon.
	c += light_col * (pow(s, 6.0) * 0.22 + pow(s, 48.0) * 0.35) * (1.0 - y * 0.6) * mix(1.0, 0.35, night);
	if (night > 0.02) {
		vec2 g = vec2(atan(d.x, d.z) * 72.0, d.y * 92.0);
		float h = hash(floor(g));
		float tw = 0.65 + 0.35 * sin(TIME * (1.0 + h * 3.0) + h * 40.0);
		float st = smoothstep(0.42, 0.0, length(fract(g) - 0.5)) * step(0.955, h) * tw;
		c += vec3(0.8, 0.88, 1.0) * st * night * smoothstep(0.04, 0.35, y) * (h - 0.955) * 22.0;
	}
	float disc = smoothstep(mix(0.9994, 0.99925, night), mix(0.9997, 0.99955, night), s);
	c += light_col * disc * mix(5.0, 1.5, night);
	vec2 p = d.xz / (y + 0.16);
	float t = TIME * (0.0018 + wind * 0.005);
	float a = texture(cloud_tex, p * 0.105 + vec2(t, t * 0.35)).r;
	float b = texture(cloud_tex, p * 0.31 - vec2(t * 1.7, t * 0.5) + a * 0.12).r;
	float n = a * 0.68 + b * 0.32;
	float lo = mix(0.72, 0.26, cover);
	float dens = smoothstep(lo, lo + 0.26, n) * smoothstep(0.0, 0.10, y);
	// Edges towards the light are bright, cores are dark.
	float a2 = texture(cloud_tex, p * 0.105 + vec2(t, t * 0.35) + light_dir.xz * 0.035).r;
	float lit = clamp(0.5 + (a - a2) * 3.2, 0.0, 1.0);
	vec3 dark = mix(horizon * 0.55 + top * 0.35, fog * 0.8, 0.35);
	vec3 bright = horizon * 0.75 + light_col * mix(0.42, 0.10, night) * (0.45 + pow(s, 3.0));
	vec3 cl = mix(dark, bright, lit * (1.0 - dens * 0.45));
	cl += vec3(0.55, 0.65, 1.0) * flash * (0.3 + n);
	c = mix(c, cl, dens * 0.94);
	c = mix(fog, c, smoothstep(-0.01, 0.13, d.y));
	ALBEDO = c;
}
