shader_type spatial;
// Own models of the legendary items have plain colours and no usable texture
// coordinates. This lays photographed materials (scratched steel, old wood,
// worn leather, cloth, porous stone for bone) over them from three sides in the
// space of the model, measured in metres, and keeps the colour of each part:
// the photo gives the light and dark of the surface, its relief and where it is
// rough. Kinds: 0 metal, 1 wood, 2 leather, 3 bone, 4 plain, 5 cloth.

uniform vec4 tint : source_color = vec4(1.0);
uniform int kind = 0;
uniform float metallic = 0.0;
uniform float roughness = 0.6;
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool has_maps = false;
// Repeats of the photo per metre.
uniform float tiles = 3.0;
// How much of the photo's light and dark shows (0: plain colour).
uniform float detail = 1.0;
// Strength of the relief from the normal map.
uniform float relief = 1.0;
// Faint glow and edge light of legendary items lying on the ground.
uniform vec4 glow : source_color = vec4(0.0);
uniform float rim = 0.0;
// Clothes bent by a skeleton: the shape moves under a projection from three
// sides and the photo would swim, so they use their texture coordinates.
uniform bool use_uv = false;
// Repeats of the photo across the texture coordinates.
uniform float uv_tiles = 6.0;

varying vec3 body_pos;
varying vec3 body_normal;

void vertex() {
	body_pos = VERTEX * length(MODEL_MATRIX[0].xyz);
	body_normal = NORMAL;
}

// Weights of the three projections: sharp, so the seams are short.
vec3 blend_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

// Offsets keep the three projections from showing the same spot.
vec4 triplanar(sampler2D map, vec3 p, vec3 w) {
	return texture(map, p.zy) * w.x + texture(map, p.xz + vec2(0.37, 0.61)) * w.y
			+ texture(map, p.xy + vec2(0.71, 0.13)) * w.z;
}

vec3 unpack(vec4 packed, float strength) {
	vec2 xy = (packed.rg * 2.0 - 1.0) * strength;
	return vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

// Normal with the photo's relief, in the space of the model (whiteout blend).
vec3 triplanar_normal(vec3 p, vec3 n, vec3 w, float strength) {
	vec3 tx = unpack(texture(normal_map, p.zy), strength);
	vec3 ty = unpack(texture(normal_map, p.xz + vec2(0.37, 0.61)), strength);
	vec3 tz = unpack(texture(normal_map, p.xy + vec2(0.71, 0.13)), strength);
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	return normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
}

void fragment() {
	vec3 color = tint.rgb;
	float rough = roughness;
	if (has_maps && use_uv) {
		vec2 at = UV * uv_tiles;
		vec3 photo = texture(color_map, at).rgb;
		vec3 average = textureLod(color_map, vec2(0.5), 12.0).rgb;
		vec3 hue = clamp(photo / max(average, vec3(0.02)), vec3(0.15), vec3(2.5));
		float light = dot(photo, vec3(0.3, 0.59, 0.11)) / max(dot(average, vec3(0.3, 0.59, 0.11)), 0.02);
		vec3 shade = mix(vec3(clamp(light, 0.15, 2.5)), hue, 0.3);
		color *= mix(vec3(1.0), shade, detail);
		float average_rough = textureLod(rough_map, vec2(0.5), 12.0).r;
		rough = clamp(roughness + (texture(rough_map, at).r - average_rough) * 1.2, 0.08, 1.0);
		NORMAL_MAP = texture(normal_map, at).rgb;
		NORMAL_MAP_DEPTH = relief;
	} else if (has_maps) {
		vec3 n = normalize(body_normal);
		vec3 w = blend_weights(n);
		vec3 p = body_pos * tiles;
		// Light and dark of the photo around its own average, laid on the colour
		// of the part: dark leather stays dark, gold stays gold.
		vec3 photo = triplanar(color_map, p, w).rgb;
		vec3 average = textureLod(color_map, vec2(0.5), 12.0).rgb;
		// Mostly its light and dark; only a little of its own hue, or the orange
		// of the leather photo would gild every boot.
		vec3 hue = clamp(photo / max(average, vec3(0.02)), vec3(0.15), vec3(2.5));
		float light = dot(photo, vec3(0.3, 0.59, 0.11)) / max(dot(average, vec3(0.3, 0.59, 0.11)), 0.02);
		vec3 shade = mix(vec3(clamp(light, 0.15, 2.5)), hue, 0.3);
		color *= mix(vec3(1.0), shade, detail);
		float photo_rough = triplanar(rough_map, p, w).r;
		float average_rough = textureLod(rough_map, vec2(0.5), 12.0).r;
		rough = clamp(roughness + (photo_rough - average_rough) * 1.2, 0.08, 1.0);
		vec3 bent = triplanar_normal(p, n, w, relief);
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	}
	ALBEDO = color;
	METALLIC = metallic;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = glow.rgb * glow.a;
	if (kind == 0) {
		// The night has no sky to reflect, so metal gets a made-up one: dark
		// ground, a faint warm horizon and a cool sky, sharper where the metal
		// is polished, so scratches and worn spots show.
		vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		vec3 sky = mix(vec3(0.015, 0.012, 0.01), vec3(0.11, 0.12, 0.15), smoothstep(-0.25, 0.7, bounce.y));
		sky += vec3(0.16, 0.1, 0.05) * exp(-abs(bounce.y - 0.05) * 9.0);
		float shine = pow(1.0 - rough, 2.0);
		float edge = 0.6 + 0.4 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION += sky * mix(vec3(0.04), color, metallic) * shine * edge * 4.0;
	}
	RIM = rim;
	RIM_TINT = 0.5;
}
