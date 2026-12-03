shader_type spatial;
// Matt hair with fine strands drawn along it (the V direction of its texture).
// There is almost no shine: smooth highlights made it look like plastic.

uniform sampler2D base_color : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Smooth noise across the hair, slowly changing along it.
float strand(vec2 uv, float count) {
	float x = uv.x * count + sin(uv.y * 23.0 + floor(uv.x * count * 0.1)) * 0.6;
	float cell = floor(x);
	return mix(hash(cell), hash(cell + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

void fragment() {
	// Strands finer than a pixel fade out instead of flickering.
	float fine = mix(0.5, strand(UV, 420.0), clamp(1.5 - fwidth(UV.x) * 420.0, 0.0, 1.0));
	float medium = mix(0.5, strand(UV, 130.0), clamp(1.5 - fwidth(UV.x) * 130.0, 0.0, 1.0));
	float strands = fine * 0.5 + medium * 0.5;
	float shade = dot(texture(base_color, UV).rgb, vec3(0.333));
	ALBEDO = tint.rgb * mix(0.35, 1.05, shade) * mix(0.35, 1.3, strands);
	// Gaps between strands are dark.
	AO = mix(0.55, 1.0, strands);
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.04;
}
