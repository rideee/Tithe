shader_type canvas_item;
// Glass globe filled with slowly moving liquid, used for life and fury/focus.

uniform float level : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.6, 0.05, 0.05, 1.0);
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;

const float GLASS = 0.945;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float edge = fwidth(radius) * 1.2;
	float inside = 1.0 - smoothstep(GLASS - edge, GLASS + edge, radius);
	float shape = 1.0 - smoothstep(0.985 - edge, 0.985 + edge, radius);

	// Soft smoke: two layers of smooth noise drifting in different directions,
	// bent outwards as if seen through a ball.
	vec2 q = p * (0.75 + radius * radius * 0.3) * 0.2;
	float drift = texture(clouds, q + vec2(TIME * 0.012, -TIME * 0.02)).r;
	float smoke = texture(clouds, q * 1.4 + vec2(drift * 0.25 - TIME * 0.015, TIME * 0.01)).r;
	smoke = smoothstep(0.0, 1.0, smoke);

	float surface = mix(0.97, -0.97, level) + sin(p.x * 4.0 + TIME * 1.4) * 0.016 + sin(p.x * 7.0 - TIME * 1.0) * 0.009;
	float filled = smoothstep(surface - edge, surface + edge, p.y);
	float depth = sqrt(max(1.0 - radius * radius / (GLASS * GLASS), 0.0));
	vec3 fluid = liquid.rgb * (0.4 + depth * 0.6) * (0.82 + smoke * 0.36);
	// Brighter line where the liquid ends.
	fluid += liquid.rgb * 0.55 * (1.0 - smoothstep(0.0, 0.06, abs(p.y - surface))) * step(0.01, level) * step(level, 0.985);
	vec3 color = mix(vec3(0.022, 0.019, 0.021) + depth * 0.02, fluid, filled);

	// Glass: a soft window of light above and a faint glow at the bottom edge.
	color += vec3(0.13) * smoothstep(0.5, 0.0, length((p - vec2(-0.22, -0.55)) * vec2(0.9, 1.7)));
	color += liquid.rgb * 0.25 * filled * smoothstep(0.55, 0.95, radius) * smoothstep(0.1, 0.9, p.y);
	color *= mix(0.5, 1.0, smoothstep(GLASS, 0.72, radius));

	// Thin ring, bright above and fading into the dark below.
	vec3 metal = mix(vec3(0.82, 0.68, 0.43), vec3(0.2, 0.15, 0.09), smoothstep(-0.9, 0.7, p.y));
	metal *= 0.65 + 0.35 * smoothstep(0.985, 0.965, radius);
	COLOR = vec4(mix(metal, color, inside), shape);
}
