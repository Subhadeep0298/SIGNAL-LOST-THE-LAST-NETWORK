// Light caught in rain and dust under a lamp: brightest near the bulb and
// through the middle, gone at the edges.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.5);
uniform float alpha = 0.07;
void fragment() {
	float side = abs(dot(normalize(NORMAL), VIEW));
	float down = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float near = smoothstep(0.6, 3.0, -VERTEX.z);
	ALBEDO = color;
	ALPHA = alpha * 1.5 * pow(side, 2.2) * pow(down, 1.5) * near;
}
