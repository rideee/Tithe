class_name FireLight
extends Node3D
## Campfire lighting: a strong far light whose shadows dance, plus a hot glow on
## the ground right next to the flames.

const FAR_ENERGY := 13.0
const NEAR_ENERGY := 7.0

var _far: OmniLight3D
var _near: OmniLight3D
var _noise := FastNoiseLite.new()
var _time := 0.0


func _ready() -> void:
	_noise.frequency = 1.0
	_far = _light(Color("ff8030"), 17.0, 1.25)
	_far.shadow_enabled = true
	_far.shadow_blur = 0.6
	_far.light_volumetric_fog_energy = 2.0
	_near = _light(Color("ffa64d"), 5.5, 1.0)


func _process(delta: float) -> void:
	_time += delta
	# Slow breathing of the fire plus quick crackling.
	var flicker := 1.0 + _noise.get_noise_1d(_time * 2.2) * 0.35 + _noise.get_noise_1d(_time * 9.0 + 50.0) * 0.22
	_far.light_energy = FAR_ENERGY * flicker
	_near.light_energy = NEAR_ENERGY * flicker
	_far.position = Vector3(_noise.get_noise_1d(_time * 4.0 + 100.0) * 0.16,
			1.25 + _noise.get_noise_1d(_time * 4.0 + 200.0) * 0.14, _noise.get_noise_1d(_time * 4.0 + 300.0) * 0.16)


func _light(color: Color, reach: float, attenuation: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	# Light from behind makes single glittering pixels on the edges of clothes.
	light.light_specular = 0.0
	light.omni_attenuation = attenuation
	light.position.y = 0.9
	add_child(light)
	return light
