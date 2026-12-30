// The same surface for primitives without texture coordinates: the texture is
// laid on from whichever world axis the face looks along.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "surface.gdshaderinc"
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 k = abs(wnorm);
	vec2 uv; vec3 t; vec3 b;
	if (k.y > k.x && k.y > k.z) { uv = wpos.xz; t = vec3(1.0, 0.0, 0.0); b = vec3(0.0, 0.0, -1.0); }
	else if (k.x > k.z) { uv = vec2(wpos.z, -wpos.y); t = vec3(0.0, 0.0, 1.0); b = vec3(0.0, 1.0, 0.0); }
	else { uv = vec2(wpos.x, -wpos.y); t = vec3(1.0, 0.0, 0.0); b = vec3(0.0, 1.0, 0.0); }
	vec3 n; vec3 a; float r; float m; vec3 e; float s;
	shade(uv * uv_scale, t, b, vec3(1.0), VIEW_MATRIX, CAMERA_POSITION_WORLD, n, a, r, m, e, s);
	NORMAL = n; ALBEDO = a; ROUGHNESS = r; METALLIC = m; EMISSION = e; SPECULAR = s;
}
