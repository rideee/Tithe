shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Swirling oval gate.

uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x) / TAU;
	// Two spirals drawn towards the middle at different speeds.
	float first = texture(clouds, vec2(angle * 2.0 + radius * 0.7 - TIME * 0.05, radius * 0.6 + TIME * 0.16)).r;
	float second = texture(clouds, vec2(angle * 3.0 - radius * 0.5 + TIME * 0.04, radius * 0.9 + TIME * 0.25)).r;
	float swirl = first * 0.6 + second * 0.4;
	float edge = radius + (swirl - 0.5) * 0.16;
	float rim = smoothstep(0.7, 0.84, edge) * (1.0 - smoothstep(0.85, 0.93, edge));
	float inside = 1.0 - smoothstep(0.8, 0.9, edge);
	vec3 color = tint.rgb * (0.12 + swirl * swirl * 1.3) * inside + (tint.rgb * 1.9 + vec3(0.04)) * rim;
	ALBEDO = color;
	ALPHA = clamp(inside * 0.88 + rim, 0.0, 1.0);
}
