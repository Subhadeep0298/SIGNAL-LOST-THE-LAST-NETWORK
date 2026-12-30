// People. Vertex colour rgb is paint, alpha is how far the paint replaces the
// part's base colour. UV.x holds baked ambient occlusion.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform vec3 base : source_color = vec3(0.5);
uniform float rough = 0.8;
uniform float weave = 0.0;       // cloth thread pattern strength
uniform float rim = 0.25;
uniform float skin = 0.0;        // warms the shadow side of faces and hands
uniform float wet = 0.0;
varying float dist;

void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 paint = COLOR.rgb;
	vec3 c = mix(base * paint, pow(paint, vec3(2.2)), COLOR.a);
	float ao = UV.x;
	float near = 1.0 - smoothstep(1.6, 3.6, dist);
	float th = sin(UV2.x * 2600.0) * sin(UV2.y * 1100.0);
	c *= 1.0 + th * weave * 0.6 * near * (1.0 - COLOR.a);
	c *= mix(vec3(ao * 0.55 + 0.45), vec3(1.0, ao * 0.35 + 0.65, ao * 0.4 + 0.6) * (ao * 0.3 + 0.7), skin);
	c *= 1.0 - wet * 0.22 * (1.0 - skin);
	ALBEDO = c;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(rough, rough * 0.55, wet);
	SPECULAR = 0.35 + 0.2 * wet;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	EMISSION = c * f * rim * ao + vec3(0.05, 0.075, 0.11) * f * rim * ao;
}
