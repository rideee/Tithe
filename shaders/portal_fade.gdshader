shader_type canvas_item;
// Darkness after a portal: the edges stay dark a little longer than the middle.

uniform float amount = 0.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float dark = clamp(amount * (0.8 + 0.35 * r), 0.0, 1.0);
	COLOR = vec4(mix(vec3(0.02, 0.0, 0.05), vec3(0.18, 0.08, 0.3), amount * (1.0 - r * 0.6)), dark);
}
