class_name Duck3D
extends Node3D
## Lake duck: swims and waddles near the lake, flees from the cat,
## flies off when startled (cat comes close, runs or jumps at it) and comes back later.

signal scared(duck: Duck3D)

enum S { IDLE, MOVE, FLEE, FLY, GONE }

const SPEED := 0.7
const FLEE_SPEED := 1.6  ## slower than the walking cat
const FLEE_RANGE := 3.2
## How close the cat has to get to startle a duck. Jumping and swiping reach
## further than FLEE_RANGE so ducks on the water can be scared from the bank.
const SCARE_WALK := 1.6
const SCARE_RUN := 2.6
const SCARE_ATTACK := 3.4
const SCARE_POUNCE := 3.6
const RESPAWN_TIME := 9.0

var entity_id := 0
var layout: CityLayout
var player: Player3D
var state := S.IDLE
var target := Vector3.ZERO
var timer := 0.0
var _model: ToyBird
var _bob := 0.0
var _fly_dir := Vector3.ZERO


func setup(l: CityLayout, p: Player3D, start_map: Vector2) -> void:
	layout = l
	player = p
	position = Map3D.to_world(start_map)


func _ready() -> void:
	entity_id = GameState.new_id()
	_model = ToyBird.create(["drake", "hen", "drake", "white"][entity_id % 4])
	add_child(_model)
	timer = randf_range(0.5, 2.5)
	_bob = randf() * TAU
	rotation.y = randf() * TAU


func is_catchable() -> bool:
	return state in [S.IDLE, S.MOVE, S.FLEE]


## The cat at this distance (along the ground) makes the duck fly off.
func is_startled(dist: float) -> bool:
	if not is_catchable() or not player.alive:
		return false
	if player.is_pouncing():
		return dist < SCARE_POUNCE
	var v := player.get_move_speed()
	if v < 0.5:
		return false  # a cat that sits still is not scary
	return dist < (SCARE_RUN if v > Player3D.WALK_SPEED + 0.8 else SCARE_WALK)


func on_water() -> bool:
	return layout.kind_at(Map3D.to_map(position)) == CityLayout.G.WATER


func scare() -> void:
	if not is_catchable():
		return
	state = S.FLY
	timer = 2.0
	var away := position - player.global_position
	away.y = 0
	_fly_dir = (away.normalized() if away.length() > 0.01 else Vector3.FORWARD) * 5.0 + Vector3.UP * 3.0
	Sfx.play("quack", 0.15)
	scared.emit(self)


func _process(delta: float) -> void:
	match state:
		S.GONE:
			timer -= delta
			if timer <= 0.0:
				_respawn()
			return
		S.FLY:
			timer -= delta
			position += _fly_dir * delta
			_face(_fly_dir, delta)
			_model.rotation.z = sin(Time.get_ticks_msec() * 0.04) * 0.4  # flapping wobble
			_model.pose(1.45 + sin(Time.get_ticks_msec() * 0.035) * 0.6)
			if timer <= 0.0:
				state = S.GONE
				visible = false
				timer = RESPAWN_TIME
			return
	var to_cat := position - player.global_position
	to_cat.y = 0
	if to_cat.length() < FLEE_RANGE and player.alive:
		state = S.FLEE
		_step(to_cat.normalized(), FLEE_SPEED * delta, true)
	else:
		if state == S.FLEE:
			state = S.IDLE
			timer = randf_range(0.5, 1.5)
		timer -= delta
		if state == S.IDLE and timer <= 0.0:
			state = S.MOVE
			# half of the trips go ashore, where the cat can get at the duck
			target = Map3D.to_world(layout.random_water_pos() if randf() < 0.5 else _near_shore_pos())
			timer = 20.0
		elif state == S.MOVE:
			var to := target - position
			to.y = 0
			if to.length() < 0.3 or timer <= 0.0:
				state = S.IDLE
				timer = randf_range(1.0, 4.0) if on_water() else randf_range(5.0, 10.0)
			else:
				_step(to.normalized(), SPEED * delta, false)
	# float on the water / stand on the shore
	_bob += delta * 2.0
	_model.pose(0.35 + absf(sin(_bob * 9.0)) * 0.6 if state == S.FLEE else 0.0, 0.0, sin(_bob * 3.0) * 0.012 if state == S.MOVE else 0.0)
	var ground := CityWorld.WATER_Y - 0.05 if on_water() else 0.0
	position.y = lerpf(position.y, ground + (sin(_bob) * 0.015 if on_water() else 0.0), clampf(delta * 8.0, 0, 1))
	_model.rotation.z = sin(_bob * 3.0) * 0.08 if state == S.MOVE and not on_water() else 0.0


## A spot on the bank not too far away (the lake is wide, ducks are slow).
func _near_shore_pos() -> Vector2:
	var here := Map3D.to_map(position)
	var best := layout.random_shore_pos()
	for i in 5:
		var p := layout.random_shore_pos()
		if p.distance_squared_to(here) < best.distance_squared_to(here):
			best = p
	return best


func _step(dir: Vector3, dist: float, fleeing: bool) -> void:
	for angle in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0]:
		var d := dir.rotated(Vector3.UP, angle)
		var next := position + d * dist
		if layout.duck_can_be(Map3D.to_map(next)):
			position.x = next.x
			position.z = next.z
			_face(d, 1.0 / 60.0)
			return
	if not fleeing:
		state = S.IDLE
		timer = randf_range(0.5, 1.5)


func _face(dir: Vector3, delta: float) -> void:
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 10.0, 0, 1))


func _respawn() -> void:
	position = Map3D.to_world(layout.random_water_pos(), CityWorld.WATER_Y)
	_model.rotation = Vector3.ZERO
	visible = true
	state = S.IDLE
	timer = 1.0
