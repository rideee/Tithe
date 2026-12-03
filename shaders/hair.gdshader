shader_type spatial;
// Fine strands drawn along the hair (the V direction of its texture) with the
// stretched highlight of real hair.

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
	float detail = clamp(1.5 - fwidth(UV.x) * 420.0, 0.0, 1.0);
	float fine = mix(0.5, strand(UV, 420.0), detail);
	float medium = mix(0.5, strand(UV, 130.0), clamp(1.5 - fwidth(UV.x) * 130.0, 0.0, 1.0));
	float shade = dot(texture(base_color, UV).rgb, vec3(0.333));
	ALBEDO = tint.rgb * 0.78 * mix(0.55, 1.25, shade) * mix(0.55, 1.35, fine * 0.55 + medium * 0.45);
	ROUGHNESS = mix(0.42, 0.62, fine);
	SPECULAR = 0.35;
	ANISOTROPY = 0.75;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
}
