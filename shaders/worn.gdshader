shader_type spatial;
// Own models of the legendary items have plain colours and no texture
// coordinates. This draws their surface in the space of the model, measured in
// metres: scratched and stained metal, grained wood, creased leather or cloth,
// mottled bone. Kinds: 0 metal, 1 wood, 2 leather or cloth, 3 bone, 4 plain.

uniform vec4 tint : source_color = vec4(1.0);
uniform int kind = 0;
uniform float metallic = 0.0;
uniform float roughness = 0.6;
// Faint glow and edge light of legendary items.
uniform vec4 glow : source_color = vec4(0.0);
uniform float rim = 0.0;

varying vec3 body_pos;

// Height of the relief in metres (patterns run from 0 to 1).
const float BUMP = 0.0012;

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

// Detail finer than a pixel fades to its average instead of flickering.
float fine(float value, vec3 p) {
	return mix(0.5, value, clamp(1.5 - length(fwidth(p)) * 1.2, 0.0, 1.0));
}

// Noise that fades out where its cells get smaller than a pixel (small icons).
float soft(vec3 p) {
	return fine(noise(p), p);
}

void vertex() {
	body_pos = VERTEX * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 p = body_pos;
	vec3 color = tint.rgb;
	float rough = roughness;
	float metal = metallic;
	float bump = 0.5;
	if (kind == 0) {
		// Brushed along the length (Y), scratches across, dark stains and wear.
		vec3 brush_p = p * vec3(900.0, 8.0, 900.0);
		float brush = fine(noise(brush_p), brush_p);
		vec3 scratch_p = p * vec3(60.0, 900.0, 60.0);
		float scratch = fine(noise(scratch_p), scratch_p);
		scratch = smoothstep(0.72, 0.9, scratch);
		float stain = soft(p * 14.0) * 0.6 + soft(p * 40.0) * 0.4;
		color *= mix(0.9, 1.06, brush);
		color = mix(color, color * 0.55 + vec3(0.03, 0.02, 0.01), smoothstep(0.6, 0.85, stain) * 0.4);
		color = mix(color, vec3(1.0) * dot(tint.rgb, vec3(0.4)) + 0.2, scratch * 0.2);
		rough = clamp(roughness + (stain - 0.5) * 0.35 - scratch * 0.15, 0.15, 0.95);
		bump = brush * 0.6 + scratch * 0.4;
	} else if (kind == 1) {
		// Rings of the grain along the length, warped by knots.
		vec3 warp_p = p * vec3(30.0, 4.0, 30.0);
		float warp = soft(warp_p) * 2.0;
		float rings = sin((length(p.xz) * 260.0 + warp * 3.0 + soft(p * 70.0)) * 3.14159);
		rings = fine(rings * 0.5 + 0.5, p * 260.0);
		vec3 fibre_p = p * vec3(600.0, 25.0, 600.0);
		float fibre = fine(noise(fibre_p), fibre_p);
		color *= mix(0.7, 1.15, rings * 0.6 + fibre * 0.4);
		rough = clamp(roughness + (0.5 - fibre) * 0.2, 0.4, 1.0);
		bump = rings * 0.5 + fibre * 0.5;
	} else if (kind == 2) {
		// Grain of leather or weave of cloth, worn lighter where it rubs. The
		// grain is lost on a hero seen from the camera of the game, so darker
		// oiled and paler dried patches carry the look from afar.
		vec3 grain_p = p * 320.0;
		float grain = fine(noise(grain_p) * 0.6 + noise(grain_p * 2.7) * 0.4, grain_p);
		float mottle = soft(p * 18.0) * 0.6 + soft(p * 45.0) * 0.4;
		float crease = soft(p * vec3(25.0, 70.0, 25.0));
		float rub = soft(p * 11.0);
		color *= mix(0.8, 1.08, grain);
		color *= mix(0.7, 1.15, mottle);
		color *= mix(0.78, 1.0, smoothstep(0.3, 0.6, crease));
		color = mix(color, color * 1.25, smoothstep(0.65, 0.9, rub) * 0.35);
		rough = clamp(roughness + (grain - 0.5) * 0.2, 0.5, 1.0);
		bump = grain * 0.6 + crease * 0.4;
	} else if (kind == 3) {
		// Old bone or antler: yellowed, mottled, with fine cracks.
		float mottle = soft(p * 35.0) * 0.6 + soft(p * 110.0) * 0.4;
		vec3 crack_p = p * vec3(80.0, 500.0, 80.0);
		float crack = smoothstep(0.78, 0.92, fine(noise(crack_p), crack_p));
		color *= mix(vec3(0.72, 0.66, 0.55), vec3(1.0, 0.97, 0.9), mottle);
		color *= 1.0 - crack * 0.45;
		bump = mottle * 0.6 + (1.0 - crack) * 0.4;
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	// Relief from the same patterns (bump mapping from screen derivatives).
	vec3 sigma_s = dFdx(VERTEX);
	vec3 sigma_t = dFdy(VERTEX);
	vec3 r1 = cross(sigma_t, NORMAL);
	vec3 r2 = cross(NORMAL, sigma_s);
	float det = dot(sigma_s, r1);
	vec3 surface_grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	// Only up close: seen small, the screen derivatives turn into square blocks.
	float pixel = length(fwidth(p));
	float strength = BUMP * clamp(1.0 - pixel * 300.0, 0.0, 1.0);
	NORMAL = normalize(abs(det) * NORMAL - surface_grad * strength);
	EMISSION = glow.rgb * glow.a;
	RIM = rim;
	RIM_TINT = 0.5;
}
