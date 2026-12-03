shader_type canvas_item;
// Glass globe filled with slowly moving liquid, used for life and fury/focus.

uniform float level : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.6, 0.05, 0.05, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float edge = fwidth(radius) * 1.5;
	float inside = 1.0 - smoothstep(0.88 - edge, 0.88, radius);
	float frame = 1.0 - smoothstep(0.99 - edge, 0.99, radius);

	// Two layers of drifting clouds inside the liquid.
	// Each octave is rotated, which hides the square grid of the noise.
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 q = p * 2.2 + vec2(TIME * 0.12, -TIME * 0.2);
	q += 0.6 * vec2(noise(q * 1.3 + 4.0), noise(q * 1.3 - 7.0));
	float clouds = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		clouds += noise(q) * weight;
		q = turn * q * 2.03 + 3.7;
		weight *= 0.5;
	}
	float surface = mix(0.9, -0.9, level) + sin(p.x * 5.0 + TIME * 1.6) * 0.018 + sin(p.x * 9.0 - TIME * 1.1) * 0.01;
	float filled = smoothstep(surface - edge, surface + edge, p.y);
	float depth = sqrt(max(1.0 - radius * radius / 0.78, 0.0));
	vec3 fluid = liquid.rgb * (0.35 + depth * 0.65) * (0.6 + clouds * 0.75);
	// Brighter line where the liquid ends.
	fluid += liquid.rgb * 0.8 * (1.0 - smoothstep(0.0, 0.07, abs(p.y - surface))) * step(0.01, level) * step(level, 0.985);
	vec3 color = mix(vec3(0.025, 0.02, 0.022) + depth * 0.02, fluid, filled);

	// Soft reflection on the upper left of the glass.
	color += vec3(0.16) * smoothstep(0.42, 0.0, length((p - vec2(-0.3, -0.45)) * vec2(1.0, 1.5)));
	color *= mix(0.55, 1.0, smoothstep(0.88, 0.6, radius));

	// Metal ring, lit from above.
	vec3 metal = vec3(0.34, 0.27, 0.17) * (0.65 - p.y * 0.45);
	COLOR = vec4(mix(metal, color, inside), frame);
}
