class_name Grazer
extends Node3D
## A peaceful animal in a pen of the village: it walks to a random spot, stands,
## grazes and walks on. Every machine moves its own animals; nobody can touch
## them, so they need no network.

const SPEED := 1.1
const TURN_SPEED := 2.5

var _model: AnimalModel
var _area: Rect2
var _goal := Vector3.ZERO
var _rest := 0.0


func setup(look: Dictionary, area: Rect2, start: Vector3) -> void:
	_area = area.grow(-1.6)
	position = start
	_goal = start
	_rest = randf_range(0.0, 4.0)
	_model = AnimalModel.new()
	add_child(_model)
	_model.build(look)
	_model.rotation.y = randf() * TAU


func _process(delta: float) -> void:
	var moved := Vector3.ZERO
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_goal = Vector3(randf_range(_area.position.x, _area.end.x), 0, randf_range(_area.position.y, _area.end.y))
	else:
		var way := _goal - position
		way.y = 0.0
		if way.length() < 0.3:
			_rest = randf_range(3.0, 9.0)
			if randf() < 0.6:
				_model.graze()
		else:
			var wanted := atan2(-way.x, -way.z)
			_model.rotation.y = rotate_toward(_model.rotation.y, wanted, TURN_SPEED * delta)
			# Walks only roughly where it faces, so turns look natural.
			if absf(angle_difference(_model.rotation.y, wanted)) < 0.6:
				moved = way.normalized() * minf(SPEED * delta, way.length())
				position += moved
	_model.animate(moved, delta, false)
