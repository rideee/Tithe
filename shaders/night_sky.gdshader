shader_type sky;
// The night sky of the world (own, GPL-3.0-or-later): a dark gradient with a faint
// horizon, stars, the moon, still clouds lit near it and a jagged line of distant
// forest all round, so the view from behind never ends in empty fog. It does not
// use TIME, so the radiance used for light and reflections is drawn only once.

// Direction towards the moon drawn in the sky (lower than the light itself, so the
// view from behind sees it).
uniform vec3 moon_direction = vec3(0.3, 0.42, -0.86);
uniform vec3 zenith_color : source_color = vec3(0.006, 0.009, 0.02);
uniform vec3 horizon_color : source_color = vec3(0.045, 0.06, 0.09);
uniform vec3 forest_color : source_color = vec3(0.008, 0.011, 0.014);
uniform vec3 moon_color : source_color = vec3(0.95, 0.97, 1.0);
uniform float moon_size = 0.017;
uniform float moon_energy = 1.4;
uniform float star_amount = 0.0025;
uniform float cloud_cover = 0.5;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float hash1(float n) {
	return fract(sin(n) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash1(dot(i, vec2(1.0, 57.0)));
	float b = hash1(dot(i + vec2(1.0, 0.0), vec2(1.0, 57.0)));
	float c = hash1(dot(i + vec2(0.0, 1.0), vec2(1.0, 57.0)));
	float d = hash1(dot(i + vec2(1.0, 1.0), vec2(1.0, 57.0)));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += noise2(p) * weight;
		p = p * 2.03 + vec2(1.7, 9.2);
		weight *= 0.5;
	}
	return sum;
}

// Noise along a closed loop of the given whole period, so it meets itself.
float loop_noise(float x, float period) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash1(mod(i, period)), hash1(mod(i + 1.0, period)), f * f * (3.0 - 2.0 * f));
}

// Height of the distant forest over the horizon round the world (turn 0..1):
// rolling hills with pointed tops of pines.
float forest_line(float turn) {
	float hills = loop_noise(turn * 5.0, 5.0) * 0.035 + loop_noise(turn * 17.0 + 3.0, 17.0) * 0.015;
	float x = turn * 240.0;
	float pines = 1.0 - abs(fract(x + loop_noise(x * 0.5, 120.0) * 0.6) - 0.5) * 2.0;
	float tall = loop_noise(x * 0.75, 180.0);
	return 0.012 + hills + pines * pines * (0.012 + tall * 0.018);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 moon = normalize(moon_direction);
	float toward_moon = dot(dir, moon);
	// The gradient, a little lighter round the moon.
	vec3 color = mix(horizon_color, zenith_color, smoothstep(-0.02, 0.55, up));
	color += vec3(0.02, 0.026, 0.04) * pow(max(toward_moon, 0.0), 6.0);
	color += vec3(0.05, 0.06, 0.08) * pow(max(toward_moon, 0.0), 60.0);
	// Clouds on a flat ceiling, thick near the horizon, edges lit by the moon.
	float cloud = 0.0;
	if (up > 0.0) {
		vec2 ceiling = dir.xz / (up + 0.12) * 1.6;
		cloud = smoothstep(1.0 - cloud_cover, 1.05 - cloud_cover * 0.5, fbm(ceiling + vec2(3.0, 7.0)));
		cloud *= smoothstep(0.0, 0.12, up);
	}
	// Stars only where no cloud is, fainter low in the haze; they do not shimmer
	// because each one is a fixed cell of directions.
	vec3 cell = floor(dir * 260.0);
	// A round point at a random place inside its cell, not the whole square cell.
	vec3 spot = normalize(cell + 0.25 + 0.5 * vec3(hash3(cell + 3.0), hash3(cell + 7.0), hash3(cell + 9.0)));
	float point = 1.0 - smoothstep(0.0, 0.0017, distance(dir, spot));
	float star = step(1.0 - star_amount * 1.6, hash3(cell)) * point;
	float twinkle = 0.15 + 0.85 * pow(hash3(cell + 11.0), 3.0);
	vec3 star_tint = mix(vec3(0.8, 0.85, 1.0), vec3(1.0, 0.92, 0.8), hash3(cell + 5.0));
	color += star * twinkle * star_tint * 0.6 * smoothstep(0.05, 0.35, up) * (1.0 - cloud);
	// The moon: a soft disc with darker seas, then its halo.
	float moon_disc = smoothstep(cos(moon_size), cos(moon_size * 0.92), toward_moon);
	float seas = smoothstep(0.45, 0.7, fbm(dir.xy * 220.0 + 5.0)) * 0.3;
	color = mix(color, moon_color * moon_energy * (1.0 - seas), moon_disc * (1.0 - cloud * 0.85));
	// Clouds: dark grey-blue, silver near the moon.
	vec3 cloud_color = vec3(0.028, 0.032, 0.042) + vec3(0.14, 0.15, 0.17) * pow(max(toward_moon, 0.0), 14.0);
	color = mix(color, cloud_color, cloud * 0.9);
	// The forest far away all round, and dark ground below it.
	float top = forest_line(atan(dir.x, dir.z) / TAU + 0.5);
	float forest = 1.0 - smoothstep(top - 0.002, top + 0.002, up);
	color = mix(color, forest_color, forest);
	COLOR = color;
}
