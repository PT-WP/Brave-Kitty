class_name CameraRig
extends Node3D
## Third-person camera behind the cat. Drag on the right half of the screen
## (or move the mouse with the right button) to look around.

const SENSITIVITY := 0.006
const MIN_PITCH := -0.75
const MAX_PITCH := 0.25

var target: Node3D
var yaw := 0.0
var pitch := -0.4
var distance := 1.5
var height := 0.3

var camera: Camera3D
var _arm: SpringArm3D
var _pitch_node: Node3D
var _finger := -1
var _last := Vector2.ZERO
var _auto_follow := 0.0
var _excluded := false


func _ready() -> void:
	top_level = true
	_pitch_node = Node3D.new()
	add_child(_pitch_node)
	_arm = SpringArm3D.new()
	_arm.spring_length = distance
	_arm.margin = 0.15
	var sphere := SphereShape3D.new()
	sphere.radius = 0.18
	_arm.shape = sphere
	_arm.collision_mask = 1 | CityWorld.LAYER_DECK
	_pitch_node.add_child(_arm)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 260.0
	_arm.add_child(camera)
	camera.make_current()


func _physics_process(delta: float) -> void:
	if target == null:
		return
	if not _excluded and target is CollisionObject3D:
		_arm.add_excluded_object((target as CollisionObject3D).get_rid())  # don't collide with the cat itself
		_excluded = true
	var goal := target.global_position + Vector3.UP * height
	global_position = global_position.lerp(goal, clampf(delta * 12.0, 0.0, 1.0))
	# gently swing behind the cat while it walks and the player is not looking around
	_auto_follow -= delta
	if _auto_follow <= 0.0 and target.has_method("get_move_speed") and target.get_move_speed() > 0.5:
		var behind := target.global_rotation.y  # player faces -Z, camera sits at +Z
		yaw = lerp_angle(yaw, behind, delta * 0.9)
	rotation.y = yaw
	_pitch_node.rotation.x = pitch


func _unhandled_input(event: InputEvent) -> void:
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and event.position.x > vp.x * 0.45:
			_finger = event.index
			_last = event.position
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_rotate(event.position - _last)
		_last = event.position
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_rotate(event.relative)


func _rotate(d: Vector2) -> void:
	yaw -= d.x * SENSITIVITY
	pitch = clampf(pitch - d.y * SENSITIVITY, MIN_PITCH, MAX_PITCH)
	_auto_follow = 2.5


## Direction the camera looks along the ground (for camera-relative movement).
func ground_basis() -> Basis:
	return Basis(Vector3.UP, yaw)
