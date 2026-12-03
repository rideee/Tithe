shader_type spatial;
render_mode shadows_disabled, depth_draw_never;
// Thin glass: clear in the middle, bright towards the edges.

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = mix(vec3(0.05, 0.06, 0.07), vec3(0.55, 0.62, 0.68), edge);
	ALPHA = mix(0.1, 0.8, edge);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
