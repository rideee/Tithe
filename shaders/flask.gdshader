shader_type canvas_item;
// Round glass flask with a cork, filled according to the number of potions left.

uniform float level : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.7, 0.06, 0.05, 1.0);

float box(vec2 p, vec2 half_size, float rounding) {
	vec2 d = abs(p) - half_size + rounding;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - rounding;
}

float join(float a, float b, float softness) {
	float h = clamp(0.5 + 0.5 * (b - a) / softness, 0.0, 1.0);
	return mix(b, a, h) - softness * h * (1.0 - h);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = fwidth(p.x) * 0.9;
	float belly = length(p - vec2(0.0, 0.3)) - 0.56;
	float neck = box(p - vec2(0.0, -0.4), vec2(0.17, 0.3), 0.04);
	float flask = join(belly, neck, 0.22);
	float lip = box(p - vec2(0.0, -0.66), vec2(0.25, 0.055), 0.05);
	float cork = box(p - vec2(0.0, -0.82), vec2(0.14, 0.13), 0.05);

	// Liquid inside the glass walls.
	float inner = flask + 0.075;
	float top = mix(0.86, -0.28, level);
	float wave = top + sin(p.x * 7.0 + TIME * 1.8) * 0.015;
	float fill = (1.0 - smoothstep(-edge, edge, inner)) * smoothstep(wave - edge, wave + edge, p.y) * step(0.001, level);
	float round_shade = clamp(1.0 - length((p - vec2(-0.12, 0.2)) * 1.15), 0.0, 1.0);

	vec4 color = vec4(0.0);
	float glass = 1.0 - smoothstep(-edge, edge, flask);
	color = mix(color, vec4(0.1, 0.11, 0.12, 0.85), glass);
	color.rgb = mix(color.rgb, liquid.rgb * (0.35 + round_shade * 1.15), fill);
	color.rgb += liquid.rgb * 0.5 * fill * (1.0 - smoothstep(0.0, 0.06, p.y - wave));
	// Light rim of the glass and a curved reflection on the left.
	float rim = 1.0 - smoothstep(0.0, 0.045, abs(flask + 0.035));
	color.rgb += vec3(0.5, 0.52, 0.55) * rim * 0.55 * glass;
	float ring = abs(length(p - vec2(0.0, 0.3)) - 0.4);
	color.rgb += vec3(0.75) * (1.0 - smoothstep(0.015, 0.05, ring)) * smoothstep(-0.05, -0.2, p.x) * smoothstep(0.35, 0.1, p.y) * glass;

	float cork_mask = 1.0 - smoothstep(-edge, edge, cork);
	color = mix(color, vec4(vec3(0.44, 0.29, 0.16) * (0.75 - p.x * 1.2), 1.0), cork_mask);
	float lip_mask = 1.0 - smoothstep(-edge, edge, lip);
	color = mix(color, vec4(vec3(0.5, 0.53, 0.55) * (0.8 - p.x), 1.0), lip_mask);
	COLOR = color;
}
