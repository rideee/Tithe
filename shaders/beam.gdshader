shader_type spatial;
// Pillar of light above a legendary item. Turns around its axis to face the camera.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec3 tint = vec3(1.0, 0.6, 0.2);

void vertex() {
	vec3 to_camera = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec2 side = normalize(vec2(to_camera.z, -to_camera.x) + vec2(0.0001, 0.0));
	vec3 place = MODEL_MATRIX[3].xyz + vec3(side.x * VERTEX.x, VERTEX.y, side.y * VERTEX.x);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	// pow() of zero is not defined on every graphics card.
	float across = pow(max(sin(clamp(UV.x, 0.001, 0.999) * PI), 0.0001), 4.0);
	float along = pow(max(UV.y, 0.001), 1.6) * (1.0 - smoothstep(0.94, 1.0, UV.y));
	ALBEDO = tint;
	ALPHA = across * along * (0.5 + 0.08 * sin(TIME * 2.5));
}
