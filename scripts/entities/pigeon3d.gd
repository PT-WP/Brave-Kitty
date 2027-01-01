class_name Pigeon3D
extends Node3D
## City pigeon: pecks around on squares and sidewalks, flies up when the cat
## comes close (bonus points), lands again somewhere nearby.

signal scared(p: Pigeon3D)

enum S { GROUND, FLY, AWAY }

var layout: CityLayout
var player: Player3D
var home := Vector3.ZERO
var state := S.GROUND
var timer := 0.0
var _vel := Vector3.ZERO
var _walk_target := Vector3.ZERO
var _model: ToyBird
var _t := 0.0


func setup(l: CityLayout, p: Player3D, at: Vector3) -> void:
	layout = l
	player = p
	home = at
	position = at


func _ready() -> void:
	_model = ToyBird.create("dove" if randf() < 0.25 else "pigeon")
	add_child(_model)
	_t = randf() * 10.0
	rotation.y = randf() * TAU
	timer = randf_range(1, 4)
	_walk_target = position


func _process(delta: float) -> void:
	_t += delta
	# hop and nod while walking, peck, flap in flight
	var walking := state == S.GROUND and (_walk_target - position).length() > 0.1
	_model.position.y = absf(sin(_t * 16.0)) * 0.025 if walking else 0.0
	var peck := maxf(sin(_t * 3.0) * 3.0 - 2.0, 0.0) if state == S.GROUND and not walking else 0.0
	_model.rotation.x = -0.35 * peck
	_model.pose(1.45 + sin(_t * 38.0) * 0.65 if state == S.FLY else 0.0, peck, sin(_t * 16.0) * 0.012 if walking else 0.0)
	_model.rotation.z = sin(_t * 30.0) * 0.25 if state == S.FLY else 0.0
	match state:
		S.GROUND:
			var to_cat := global_position - player.global_position
			to_cat.y = 0
			if to_cat.length() < 2.2 and player.alive:
				state = S.FLY
				timer = 2.5
				_vel = to_cat.normalized() * 4.0 + Vector3.UP * 4.0
				scared.emit(self)
				return
			timer -= delta
			if timer <= 0.0:
				timer = randf_range(1.5, 4.0)
				if randf() < 0.5:
					_walk_target = home + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			var to := _walk_target - position
			to.y = 0
			if to.length() > 0.1:
				position += to.normalized() * 0.5 * delta
				rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 8.0)
		S.FLY:
			timer -= delta
			position += _vel * delta
			_vel.y = maxf(_vel.y - 1.0 * delta, 1.0)
			rotation.y = lerp_angle(rotation.y, atan2(-_vel.x, -_vel.z), delta * 6.0)
			if timer <= 0.0:
				state = S.AWAY
				visible = false
				timer = randf_range(6, 12)
		S.AWAY:
			timer -= delta
			if timer <= 0.0:
				state = S.GROUND
				position = home
				visible = true
