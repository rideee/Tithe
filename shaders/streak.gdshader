shader_type spatial;
// Soft trail of a blow. UV.x runs along the movement, UV.y across the trail.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tint = vec3(0.8, 0.86, 1.0);
uniform float strength = 0.2;
// 0 = the blow begins, 1 = the trail is gone.
uniform float progress = 0.0;
uniform float tail = 0.8;
// A straight trail fades to both sides, a curved one is brightest near the blade tip.
uniform bool straight = false;

void fragment() {
	float head = progress * (1.0 + tail);
	float along = smoothstep(head - tail, head, UV.x) * (1.0 - smoothstep(head, head + 0.06, UV.x));
	along *= smoothstep(0.0, 0.15, UV.x) * (1.0 - smoothstep(0.85, 1.0, UV.x));
	// pow() of zero or of a tiny negative number is not defined on every graphics card.
	float v = clamp(UV.y, 0.001, 0.999);
	float across = straight ? pow(max(sin(v * PI), 0.0001), 3.0)
			: pow(v, 2.5) * (1.0 - smoothstep(0.82, 1.0, v));
	ALBEDO = tint;
	ALPHA = along * across * strength;
}
