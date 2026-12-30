shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "surface.gdshaderinc"
varying vec3 wt;
varying vec3 wb;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = mat3(MODEL_MATRIX) * NORMAL;
	wt = mat3(MODEL_MATRIX) * TANGENT;
	wb = mat3(MODEL_MATRIX) * BINORMAL;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 n; vec3 a; float r; float m; vec3 e; float s;
	shade(UV * uv_scale, wt, wb, COLOR.rgb, VIEW_MATRIX, CAMERA_POSITION_WORLD, n, a, r, m, e, s);
	NORMAL = n; ALBEDO = a; ROUGHNESS = r; METALLIC = m; EMISSION = e; SPECULAR = s;
}
