// Leaves and grass: sway in the wind and glow a little when lit from behind.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
global uniform float sl_wind;
global uniform float sl_wet;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = smoothstep(0.15, 3.0, w.y) * (0.03 + 0.09 * sl_wind) + smoothstep(0.0, 0.5, w.y) * 0.012;
	VERTEX.x += sin(TIME * (1.3 + sl_wind) + w.x * 0.7 + w.z * 0.9) * a + sin(TIME * 4.7 + w.x * 5.0 + w.y * 3.0) * a * 0.3;
	VERTEX.z += cos(TIME * 1.1 + w.z * 0.8) * a * 0.6;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = COLOR.rgb * mix(1.15, 0.85, sl_wet);
	ROUGHNESS = mix(0.8, 0.38, sl_wet);
	SPECULAR = 0.3;
	BACKLIGHT = COLOR.rgb * 0.5;
}
