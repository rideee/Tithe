shader_type spatial;
// Outfits: the painted texture plus a photographed weave, which breaks up the
// smooth, cartoonish surfaces. Metal parts stay clean.

uniform sampler2D base_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D base_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D base_orm : filter_linear_mipmap_anisotropic;
uniform sampler2D weave_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float weave_scale = 14.0;
uniform float weave_strength = 0.75;

void fragment() {
	vec3 orm = texture(base_orm, UV).rgb;
	float strength = weave_strength * (1.0 - orm.b);
	vec3 weave = texture(weave_color, UV * weave_scale).rgb;
	vec3 color = texture(base_color, UV).rgb * tint.rgb;
	float grain = dot(weave, vec3(0.333)) * 1.5;
	// Large soft stains, so clothes look worn.
	float stains = dot(texture(weave_color, UV * 1.3).rgb, vec3(0.333));
	color *= mix(1.0, grain * mix(0.75, 1.1, stains), strength);
	ALBEDO = color;
	vec3 normal = texture(base_normal, UV).rgb;
	normal.xy += (texture(weave_normal, UV * weave_scale).rg - 0.5) * strength;
	NORMAL_MAP = normal;
	AO = orm.r;
	ROUGHNESS = mix(orm.g, 0.92, strength * 0.6);
	METALLIC = orm.b * 0.45;
	SPECULAR = 0.3;
}
