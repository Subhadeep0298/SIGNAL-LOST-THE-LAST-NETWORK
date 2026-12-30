// Buildings, roads and props. One shader for every textured surface, so the
// phone compiles it once. Rain, puddles and lit windows are driven by the
// sl_* globals set in scripts/world/scenery.gd.
global uniform float sl_wet;
global uniform vec4 sl_sky : source_color;
global uniform float sl_rain;
global uniform float sl_life;     // 0 blackout .. 1 the city is back
global uniform float sl_dark;     // 0 day .. 1 night
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D puddle_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float rough = 0.78;
uniform float metal = 0.0;
uniform float normal_depth = 1.0;
uniform float uv_scale = 1.0;
uniform float ground = 0.0;       // 1 = outdoors underfoot: takes puddles
uniform float tarmac = 0.0;       // 1 = road: fine grain, faint cracks
uniform float detail = 1.0;       // 0 on Low quality
uniform int windows = 0;          // which facade's window layout to light
varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float inside(vec2 p, vec2 c, vec2 h) {
	vec2 d = smoothstep(h, h - 0.012, abs(p - c));
	return d.x * d.y;
}

// Light behind some of the painted windows. More come on as sl_life rises.
vec3 window_light(vec2 uv, vec3 tex) {
	vec2 cell = floor(uv);
	vec2 p = fract(uv);
	vec2 id = vec2(0.0);
	float m = 0.0;
	if (windows == 1) {
		for (int i = 0; i < 6; i++) {
			vec2 k = vec2(float(i % 3), float(i / 3));
			float q = inside(p, vec2(0.207 + k.x * 0.299, 0.267 + k.y * 0.533), vec2(0.088, 0.16));
			m += q; id += k * step(0.01, q);
		}
	} else if (windows == 2) {
		for (int i = 0; i < 4; i++) {
			vec2 k = vec2(float(i % 2), float(i / 2));
			float q = inside(p, vec2(0.327 + k.x * 0.453, 0.238 + k.y * 0.535), vec2(0.165, 0.135));
			m += q; id += k * step(0.01, q);
		}
	} else if (windows == 3) {
		id = floor(p * vec2(4.0, 5.0));
		m = 1.0;
	} else {
		id = vec2(floor(p.x * 2.0), floor(p.y * 3.0));
		m = max(inside(p, vec2(0.5, 0.22), vec2(0.47, 0.11)), max(inside(p, vec2(0.5, 0.555), vec2(0.47, 0.11)), inside(p, vec2(0.5, 0.87), vec2(0.47, 0.065))));
	}
	float h = hash(cell * 7.0 + id * 3.0 + floor(wpos.xz * 0.02) * 13.0);
	float on = step(h, mix(0.07, 0.62, sl_life));
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(0.75, 0.86, 1.0), step(0.8, fract(h * 91.7)));
	return warm * m * on * (0.25 + dot(tex, vec3(0.6))) * (0.5 + 1.3 * fract(h * 37.0)) * sl_dark;
}

// Rings spreading from raindrops, as a tilt for the water surface.
vec2 ripples(vec2 p, float t) {
	vec2 o = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (i == 0 ? 2.6 : 3.7) + float(i) * 5.3;
		vec2 c = floor(q);
		float h = hash(c + float(i) * 17.0);
		float age = fract(t * 1.15 + h);
		vec2 d = q - c - 0.5 - (vec2(hash(c + 3.1), hash(c + 7.7)) - 0.5) * 0.45;
		float r = length(d);
		float w = sin((r - age * 0.45) * 48.0) * smoothstep(0.07, 0.0, abs(r - age * 0.45)) * (1.0 - age);
		o += d / max(r, 0.02) * w;
	}
	return o;
}

void shade(vec2 uv, vec3 t_axis, vec3 b_axis, vec3 vcol, mat4 view, vec3 eye, inout vec3 n_out, out vec3 alb, out float ro, out float me, out vec3 em, out float spec) {
	vec3 tex = texture(albedo_tex, uv).rgb;
	if (tarmac > 0.5) {
		// The painted stones are far too big for a road seen from standing
		// height: use them small and soft, and keep only the cracks at size.
		float crack = smoothstep(0.012, 0.045, dot(textureLod(albedo_tex, uv, 1.5).rgb, vec3(0.333)));
		tex = mix(textureLod(albedo_tex, uv, 5.0).rgb, texture(albedo_tex, uv * 3.1 + 0.2).rgb, 0.5) * mix(0.62, 1.0, crack);
	}
	vec3 wn = normalize(wnorm);
	float up = smoothstep(0.75, 0.92, wn.y);
	float dist = distance(eye, wpos);
	vec3 c = tex * tint * vcol;
	if (ground > 0.5) {
		// The same texture again, much larger, hides the repeat.
		float big = dot(texture(albedo_tex, uv * 0.171 + 0.37).rgb, vec3(0.4));
		c *= 0.85 + big * 1.7;
	}
	vec3 n = wn;
	float height = dot(tex, vec3(0.35));
	if (detail > 0.5) {
		vec2 nm = texture(normal_tex, tarmac > 0.5 ? uv * 3.1 + 0.2 : uv).xy * 2.0 - 1.0;
		// Bumps flatten with distance, or wet ground glitters like foil.
		n = normalize(wn + (t_axis * nm.x + b_axis * nm.y) * normal_depth * mix(1.0, 0.25, smoothstep(5.0, 28.0, dist)));
	}
	ro = clamp(rough + (0.35 - height) * 0.35, 0.05, 1.0);
	me = metal;
	spec = 0.5;
	// Grime and contact shadow gather where walls meet the ground.
	float wall = 1.0 - smoothstep(0.3, 0.7, abs(wn.y));
	c *= mix(1.0, mix(0.5, 1.0, smoothstep(-0.05, 0.85, wpos.y)), wall * 0.8);
	em = windows > 0 ? window_light(uv, tex) : vec3(0.0);
	float w = sl_wet * mix(0.55, 1.0, ground);
	if (w > 0.01) {
		float open = max(up, 0.45 * wall);
		c *= mix(1.0, 0.74, w * open);
		ro = mix(ro, ro * 0.5, w * open);
		if (ground > 0.5) {
			float pn = texture(puddle_tex, wpos.xz * 0.043).r * 0.72 + texture(puddle_tex, wpos.xz * 0.19 + 0.4).r * 0.28;
			float pool = smoothstep(0.69, 0.76, pn - (height - 0.12) * 0.16) * up * w;
			c *= mix(1.0, 0.5, pool);
			ro = mix(ro, 0.045, pool);
			spec = mix(0.5, 0.75, pool);
			vec3 flat_n = wn;
			if (detail > 0.5 && sl_rain > 0.05 && dist < 16.0) {
				vec2 rp = ripples(wpos.xz, TIME) * 0.22 * sl_rain * (1.0 - dist / 16.0);
				flat_n = normalize(wn + vec3(rp.x, 0.0, rp.y));
			}
			n = normalize(mix(n, flat_n, pool));
			// Standing water mirrors the sky, most of all at a low angle.
			float fres = pow(1.0 - clamp(dot(normalize(eye - wpos), n), 0.0, 1.0), 3.0);
			em += sl_sky.rgb * pool * (0.06 + 0.75 * fres);
		}
	}
	n_out = normalize((view * vec4(n, 0.0)).xyz);
	alb = c;
}
