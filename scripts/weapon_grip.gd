class_name WeaponGrip
## How the fists hold a two-handed weapon, worked out from the shape of the
## closed hand instead of tuned angles. The numbers were measured on the
## closed right fist of the character (hand bone space); the left hand is its
## mirror image along X.
## The haft runs through the fist along the line of the knuckles (pinky to
## index), and the edge of the weapon faces the way the knuckles do.

## Line of the knuckles, from the little finger to the index finger.
const KNUCKLES := Vector3(-0.005, 0.256, 0.967)
## From the wrist to the middle knuckle.
const FINGERS := Vector3(-0.062, 0.996, 0.062)
## Middle of the closed fist, where the haft passes.
const FIST := Vector3(-0.031, 0.111, -0.005)
## Where the fists hold the haft (right, left), along the weapon from its
## origin, before the weapon size is applied. A fist is about 0.09 wide.
const HEIGHTS := {"sword": [-0.05, -0.15], "axe": [0.06, -0.055]}


## Axes of a hand as a basis: X along the knuckles, Y towards the knuckles'
## front (the fingers straightened from the knuckle line), Z the third.
static func _hand_axes(left: bool) -> Basis:
	var mirror := Vector3(-1.0 if left else 1.0, 1.0, 1.0)
	var knuckles := (KNUCKLES * mirror).normalized()
	var front := FINGERS * mirror
	front = (front - knuckles * front.dot(knuckles)).normalized()
	return Basis(knuckles, front, knuckles.cross(front))


static func _fist(left: bool) -> Vector3:
	return FIST * Vector3(-1.0 if left else 1.0, 1.0, 1.0)


## Pose of a hand in the space of the weapon. The weapon models have the blade
## along +Y and the edge (the axe head) towards -X; the hand at `height` along Y.
static func hand_on_weapon(left: bool, height: float) -> Transform3D:
	var weapon_axes := Basis(Vector3.UP, Vector3.LEFT, Vector3.UP.cross(Vector3.LEFT))
	var turn := weapon_axes * _hand_axes(left).transposed()
	return Transform3D(turn, Vector3(0, height, 0) - turn * _fist(left))


static func _height(kind: String, left: bool, size: float) -> float:
	var heights: Array = HEIGHTS.get(kind, HEIGHTS.sword)
	return float(heights[1 if left else 0]) * size


## Weapon in the space of the right hand bone.
static func weapon_in_hand(kind: String, size: float) -> Transform3D:
	return hand_on_weapon(false, _height(kind, false, size)).affine_inverse()


## Left hand bone in the space of the right hand bone.
static func off_hand(kind: String, size: float) -> Transform3D:
	return weapon_in_hand(kind, size) * hand_on_weapon(true, _height(kind, true, size))
