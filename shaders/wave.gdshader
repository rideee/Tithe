shader_type spatial;
// Soft, uneven wave spreading over the ground. UV runs across the whole square.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec3 tint = vec3(0.9, 0.72, 0.31);
uniform float strength = 0.5;
// 0 = the wave starts, 1 = it is gone.
uniform float progress = 0.0;
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// atan() of (0, 0) is not defined on every graphics card.
	float a = r > 0.001 ? atan(p.y, p.x) : 0.0;
	float wobble = 0.07 * sin(a * 5.0 + seed) + 0.045 * sin(a * 9.0 - seed * 1.7) + 0.03 * sin(a * 14.0 + seed * 2.3);
	float front = progress * (0.88 + wobble);
	float width = 0.06 + 0.3 * progress;
	float band = smoothstep(front - width, front, r) * (1.0 - smoothstep(front, front + 0.05, r));
	// Brighter and weaker patches along the wave.
	float patches = 0.55 + 0.45 * sin(a * 3.0 + seed * 3.1 + r * 7.0);
	ALBEDO = tint;
	ALPHA = clamp(band * patches * (1.0 - progress) * strength, 0.0, 1.0);
}
