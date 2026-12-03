shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Irregular wet stain on the ground with smaller drops around it.

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
// Different for every stain, so no two look the same.
instance uniform vec2 offset = vec2(0.0);
instance uniform float spread : hint_range(0.0, 1.0) = 1.0;
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float large = texture(clouds, p * 0.22 + offset).r;
	float small = texture(clouds, p * 0.75 + offset.yx).r;
	// The outline is pushed in and out by noise.
	float outline = radius + (large - 0.5) * 0.85 + (small - 0.5) * 0.35;
	float body = 1.0 - smoothstep(0.50 * spread, 0.50 * spread + 0.05, outline);

	// Loose drops: one per cell, only some cells have any.
	vec2 grid = p * 5.5;
	vec2 cell = floor(grid);
	vec3 random = fract(sin(vec3(dot(cell + offset * 91.0, vec2(127.1, 311.7)), dot(cell + offset * 47.0, vec2(269.5, 183.3)), dot(cell - offset * 63.0, vec2(419.2, 371.9)))) * 43758.5453);
	float drop_size = 0.06 + random.z * 0.16;
	float drop = length(fract(grid) - 0.5 - (random.xy - 0.5) * 0.45);
	float drops = (1.0 - smoothstep(drop_size, drop_size + 0.06, drop)) * step(0.62, random.x) * (1.0 - smoothstep(0.75 * spread, 0.92 * spread, radius));

	float amount = max(body, drops);
	// Thin edges dry lighter and redder, the middle is dark and wet.
	float thick = smoothstep(0.52 * spread, 0.2 * spread, outline);
	ALBEDO = mix(vec3(0.05, 0.004, 0.003), vec3(0.018, 0.001, 0.001), thick);
	ROUGHNESS = mix(0.6, 0.28, thick);
	SPECULAR = 0.3;
	ALPHA = amount * mix(0.78, 0.95, thick) * fade * smoothstep(1.0, 0.94, radius);
}
