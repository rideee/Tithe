shader_type spatial;
// Fur of the animals. The low-poly models have no texture coordinates, so the
// fur is projected from three sides in the space of the model (it moves with
// the animal) and measured in metres. Fine hairs, soft clumps, a darker back,
// optional large patches (cows) and a soft sheen at the edges.

uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
// 0: no fur (eyes, horns, hooves keep only a little grain).
uniform float fur = 1.0;
// Hairs per metre.
uniform float density = 90.0;
uniform vec4 patch_color : source_color = vec4(0.9, 0.88, 0.82, 1.0);
// Share of the body covered by patches (0: none).
uniform float patches = 0.0;
uniform float roughness = 1.0;
uniform float specular = 0.15;

varying vec3 body_pos;
varying vec3 body_normal;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	// Metres in the space of the model, whatever scale the file uses.
	body_pos = VERTEX * length(MODEL_MATRIX[0].xyz);
	body_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 color = tint.rgb;
	if (use_vertex_color) {
		color *= COLOR.rgb;
	}
	// Hairs: noise stretched along the body (down and back), so it reads as
	// strands; finer than a pixel it fades out instead of flickering.
	vec3 p = body_pos * density;
	float size = length(fwidth(p));
	float hairs = noise(p * vec3(1.0, 0.3, 1.0)) * 0.6 + noise(p * vec3(2.3, 0.6, 2.3)) * 0.4;
	hairs = mix(0.5, hairs, clamp(1.6 - size * 0.9, 0.0, 1.0));
	float clumps = noise(body_pos * 9.0) * 0.6 + noise(body_pos * 23.0) * 0.4;
	float grain = mix(0.5, hairs, fur) * 0.7 + clumps * 0.3;
	color *= mix(0.65, 1.2, grain);
	if (patches > 0.0) {
		float spots = noise(body_pos * 3.2 + vec3(7.0)) * 0.7 + noise(body_pos * 8.0) * 0.3;
		float edge = smoothstep(1.0 - patches, 1.0 - patches + 0.06, spots);
		color = mix(color, patch_color.rgb * mix(0.75, 1.1, grain), edge * fur);
	}
	// Darker along the back, lighter on the belly, like real fur.
	color *= mix(1.0, mix(1.12, 0.8, body_normal.y * 0.5 + 0.5), fur);
	ALBEDO = color;
	AO = mix(1.0, mix(0.6, 1.0, hairs), fur);
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	// Soft light caught by the hairs at the edges.
	RIM = 0.35 * fur;
	RIM_TINT = 0.6;
}
