shader_type spatial;
// Forest floor: photographed soil and moss mixed by noise, bare around the camp
// and along the trail.

uniform sampler2D soil_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform float camp_radius = 7.0;
uniform vec2 camp_center = vec2(0.0);
// The trail: bright where it runs, a pixel per metre from trail_origin.
uniform sampler2D trail : filter_linear, repeat_disable;
uniform vec2 trail_origin = vec2(0.0);
uniform vec2 trail_size = vec2(1.0);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Two differently rotated and scaled samples hide the repetition.
vec3 spread(sampler2D image, vec2 uv, float blend) {
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.61;
	return mix(texture(image, uv).rgb, texture(image, turned).rgb, blend);
}

void fragment() {
	vec2 uv = world_position.xz * 0.28;
	float large = texture(patches, world_position.xz * 0.021).r;
	float small = texture(patches, world_position.zx * 0.11).r;
	float blend = smoothstep(0.35, 0.65, small);
	float camp = smoothstep(camp_radius + 2.0, camp_radius - 3.0, length(world_position.xz - camp_center));
	// Ragged edges: the noise eats into the trail.
	float path = texture(trail, (world_position.xz - trail_origin) / trail_size).r;
	path = smoothstep(0.25, 0.7, path + (small - 0.5) * 0.45);
	float moss = smoothstep(0.42, 0.62, large * 0.7 + small * 0.3) * (1.0 - camp) * (1.0 - path);
	// Fresh green would glow at night, so the moss is muted and darkened.
	vec3 green = spread(moss_color, uv, blend);
	green = mix(vec3(dot(green, vec3(0.3, 0.6, 0.1))), green, 0.5) * vec3(0.5, 0.48, 0.42);
	vec3 color = mix(spread(soil_color, uv, blend), green, moss);
	// Trodden soil: bare, lighter, a little warmer and smoother.
	color = mix(color, spread(soil_color, uv, blend) * vec3(1.05, 0.95, 0.82), path);
	ALBEDO = color * mix(0.26, 0.46, small * 0.5 + large * 0.5) * (1.0 + path * 0.8);
	NORMAL_MAP = mix(texture(soil_normal, uv).rgb, texture(moss_normal, uv).rgb, moss);
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = mix(mix(0.82, 0.95, moss), 0.72, path);
	SPECULAR = 0.3;
}
