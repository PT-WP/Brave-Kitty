class_name Dog3D
extends CharacterBody3D
## Park dog: friendly and playful. When it spots the cat it trots over, hops
## around it and does play bows. Only when the cat scratches or bites at it does
## it get angry for a moment (growls, short chase), then it sulks at a distance
## for a bit and wants to play again. A real scratch / bite (or pee / poop) hits
## it: it yelps, runs away in fear and stays gone for GONE_TIME (3 minutes).

enum S { PATROL, PLAY, WARN, CHASE, REST, FLEE, SULK, GONE }

## Playing with the cat for this long counts as one play session (score, quest).
signal played

const PATROL_SPEED := 1.3
const TROT_SPEED := 2.6
const CHASE_SPEED := 4.0
const SIGHT := 11.0
const PLAY_TIME := 14.0  ## then it gets bored and wanders off for a while
const PLAY_COOLDOWN := 12.0
const PLAY_NEAR := 3.0  ## the cat has to stay this close ...
const PLAY_REWARD_TIME := 4.0  ## ... this long for a play session
const ANGRY_TIME := 3.0  ## short chase, only after being provoked
const WARN_TIME := 0.6
const HIT_DIST := 0.6
const FLEE_TIME := 6.0
const FLEE_SPEED := 5.5
const GONE_TIME := 180.0
const GONE_TIME_QUEST := 20.0  ## at most this long while a quest needs the dog
## Comes back at a park spot at least this far from the cat.
const RETURN_DIST := 20.0
const SULK_TIME := 10.0
const SULK_KEEP_AWAY := 5.0

var entity_id := 0
var layout: CityLayout
var player: Player3D
var state := S.PATROL
var target := Vector3.ZERO
var timer := 0.0
var model: ToyDog  ## animates itself
var _alert: Label3D
var _body: Node3D  ## wrapper around the model for the hops
var _play_cd := 0.0
var _play_near := 0.0
var _rewarded := false
var _orbit := 1.0  ## direction it circles the cat
var _hop := 0.0
var _bow := 0.0
var _next_trick := 0.0
var _sulk_left := 0.0


func setup(l: CityLayout, p: Player3D, start_map: Vector2) -> void:
	layout = l
	player = p
	position = Map3D.to_world(start_map)


func _ready() -> void:
	entity_id = GameState.new_id()
	collision_layer = 4
	collision_mask = 1 | CityWorld.LAYER_FLAT
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 0.7
	cs.shape = shape
	cs.position.y = 0.35
	add_child(cs)
	_body = Node3D.new()
	add_child(_body)
	model = ToyDog.new()
	_body.add_child(model)
	_alert = Label3D.new()
	_alert.font_size = 160
	_alert.pixel_size = 0.004
	_alert.outline_size = 24
	_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert.position.y = 1.2
	_alert.visible = false
	add_child(_alert)
	_pick_target()


func _show(text: String, color: Color) -> void:
	_alert.text = text
	_alert.modulate = color
	_alert.visible = true


## Hit by a scratch / bite (or pee / poop): yelps, runs away in fear and
## disappears for GONE_TIME.
func take_attack(_from: Vector3, kind: String) -> int:
	if state in [S.FLEE, S.GONE]:
		return 0
	state = S.FLEE
	timer = FLEE_TIME
	_show("?!", Color(0.6, 0.8, 1.0))
	Sfx.play("yelp", 0.1)
	_hop = 0.0
	_bow = 0.0
	return {"scratch": 40, "bite": 60}.get(kind, 30)


## The cat swiped at it but missed: annoyed all the same.
func provoke() -> void:
	if state in [S.WARN, S.CHASE, S.FLEE, S.GONE]:
		return
	_get_angry()


func _get_angry() -> void:
	if state != S.CHASE:
		state = S.WARN
		timer = WARN_TIME
	_show("!", Color(1, 0.25, 0.15))
	Sfx.play("bark", 0.1)


func is_scared() -> bool:
	return state in [S.FLEE, S.GONE]


## Off the map while it recovers from the fright.
func is_gone() -> bool:
	return state == S.GONE


func touches_player() -> bool:
	return state == S.CHASE and global_position.distance_to(player.global_position) < HIT_DIST


## Caught the cat once: that's enough, it calms down.
func on_hit_player() -> void:
	state = S.REST
	timer = 1.5
	_alert.visible = false
	_hop = 0.45


func _pick_target() -> void:
	target = Map3D.to_world(layout.random_park_pos())
	timer = 9.0


func _start_sulk() -> void:
	state = S.SULK
	_sulk_left = SULK_TIME
	_alert.visible = false
	_play_cd = SULK_TIME
	_pick_target()


func _physics_process(delta: float) -> void:
	timer -= delta
	_play_cd = maxf(0.0, _play_cd - delta)
	var vel := Vector3.ZERO
	var pm := player.map_pos()
	var to_cat := player.global_position - global_position
	to_cat.y = 0
	var sees := player.alive and layout.in_park(pm) and to_cat.length() < SIGHT
	var tricks := false
	match state:
		S.PATROL:
			if sees and _play_cd <= 0.0:
				state = S.PLAY
				timer = PLAY_TIME
				_play_near = 0.0
				_rewarded = false
				_orbit = 1.0 if randf() < 0.5 else -1.0
				_show("♥", Color(1, 0.55, 0.75))
				Sfx.play("bark", 0.1)
			else:
				vel = _walk_to_target(PATROL_SPEED)
		S.PLAY:
			tricks = true
			var d := to_cat.length()
			if d > 4.5:
				vel = to_cat.normalized() * TROT_SPEED  # trots after the cat
			elif d < 1.1:
				vel = -to_cat.normalized() * PATROL_SPEED  # don't crowd it
			else:
				# bounces around the cat in a loose circle
				var side := to_cat.normalized().cross(Vector3.UP) * _orbit
				vel = (side * 1.4 + to_cat.normalized() * (d - 1.8) * 0.8)
				if _bow > 0.0:
					vel = Vector3.ZERO
			if d < PLAY_NEAR:
				_play_near += delta
				if _play_near >= PLAY_REWARD_TIME and not _rewarded:
					_rewarded = true
					played.emit()
			if timer <= 0.0 or not player.alive or not layout.in_park(pm) or d > SIGHT * 1.5:
				state = S.PATROL
				_play_cd = PLAY_COOLDOWN
				_alert.visible = false
				_pick_target()
		S.WARN:
			_face(to_cat, delta, 10.0)
			if timer <= 0.0:
				state = S.CHASE
				timer = ANGRY_TIME
				Sfx.play("bark", 0.1)
		S.CHASE:
			vel = to_cat.normalized() * CHASE_SPEED
			if timer <= 0.0 or not layout.in_park(pm) or not player.alive:
				state = S.REST
				timer = 1.5
				_alert.visible = false
		S.REST:
			if timer <= 0.0:
				_start_sulk()
		S.FLEE:
			vel = -to_cat.normalized() * FLEE_SPEED
			if timer <= 0.0:
				_vanish()
		S.GONE:
			if QuestManager.is_current("play", "dog"):
				timer = minf(timer, GONE_TIME_QUEST)
			if timer <= 0.0:
				_come_back()
			return
		S.SULK:
			# wanders off, keeps some distance from the cat, then is friendly again
			_sulk_left -= delta
			if to_cat.length() < SULK_KEEP_AWAY:
				vel = -to_cat.normalized() * PATROL_SPEED * 1.6
			else:
				vel = _walk_to_target(PATROL_SPEED)
			if _sulk_left <= 0.0:
				state = S.PATROL
				_pick_target()
	_update_tricks(delta, tricks, vel)
	velocity = vel + Vector3.DOWN * 2.0
	move_and_slide()
	if state == S.PLAY and vel.length() < 0.3:
		_face(to_cat, delta, 6.0)  # stands facing the cat, wagging
	elif vel.length() > 0.1:
		_face(vel, delta, 8.0)
		if get_slide_collision_count() > 0 and state in [S.PATROL, S.SULK] and get_wall_normal() != Vector3.ZERO:
			_pick_target()
	model.speed = vel.length()
	model.airborne = _hop > 0.0
	match state:
		S.PLAY:
			model.mood = ToyDog.Mood.HAPPY
		S.WARN, S.CHASE:
			model.mood = ToyDog.Mood.ANGRY
		S.FLEE:
			model.mood = ToyDog.Mood.SCARED
		_:
			model.mood = ToyDog.Mood.CALM
	_alert.position.y = 1.2 + sin(Time.get_ticks_msec() * 0.012) * 0.05


func _vanish() -> void:
	state = S.GONE
	timer = GONE_TIME
	visible = false
	_alert.visible = false
	collision_layer = 0
	velocity = Vector3.ZERO


func _come_back() -> void:
	var spot := Map3D.to_world(layout.random_park_pos())
	for i in 30:
		if spot.distance_to(player.global_position) >= RETURN_DIST:
			break
		spot = Map3D.to_world(layout.random_park_pos())
	global_position = spot
	visible = true
	collision_layer = 4
	state = S.PATROL
	_play_cd = 3.0
	_pick_target()


func _walk_to_target(speed: float) -> Vector3:
	var to := target - global_position
	to.y = 0
	if to.length() < 0.5 or timer <= 0.0:
		_pick_target()
		return Vector3.ZERO
	return to.normalized() * speed


func _face(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * rate, 0, 1))


## Play moves: little hops,
## play bows (front down, rear up) and turning circles now and then.
func _update_tricks(delta: float, active: bool, _vel: Vector3) -> void:
	_hop = maxf(0.0, _hop - delta)
	_bow = maxf(0.0, _bow - delta)
	if active:
		_next_trick -= delta
		if _next_trick <= 0.0:
			_next_trick = randf_range(1.2, 2.6)
			var r := randf()
			if r < 0.45:
				_hop = 0.45
			elif r < 0.8:
				_bow = 1.1
				if randf() < 0.5:
					Sfx.play("bark", 0.15)
			else:
				_orbit = -_orbit
	var y := CityWorld.ground_y(global_position)
	var bow := 0.0
	if _hop > 0.0:
		y += sin((1.0 - _hop / 0.45) * PI) * 0.22
	if _bow > 0.0:
		bow = sin(minf(1.0, (1.1 - _bow) * 4.0) * PI * 0.5) * minf(1.0, _bow * 4.0)
	_body.position.y = lerpf(_body.position.y, y, clampf(delta * 20.0, 0, 1))
	model.bow = lerpf(model.bow, bow, clampf(delta * 12.0, 0, 1))
	_body.rotation.z = sin(Time.get_ticks_msec() * 0.03) * 0.03 if active else 0.0  # wiggly happy dog
