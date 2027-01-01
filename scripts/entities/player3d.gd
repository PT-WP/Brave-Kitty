class_name Player3D
extends CharacterBody3D
## The cat in 3D. Driven by apply_input() so a network peer could drive it later.

signal pounced
signal attacked(kind: String)
signal woke_up
## Squatted down to pee / poop (kind "pee" or "poop").
signal relieved(kind: String)

const WALK_SPEED := 2.6
const RUN_SPEED := 5.2
const POUNCE_SPEED := 6.5
const POUNCE_UP := 4.2
const GRAVITY := 14.0
## Little hop onto / off low steps (kerbs, the dock, benches).
const HOP_CLEARANCE := 0.14  ## jumps at most this much higher than the step
const HOP_DOWN := 2.0
const STEP_MIN := 0.1
const STEP_MAX := 0.52
const POUNCE_COOLDOWN := 0.8
const INVULN_TIME := 1.6
const TURN_SPEED := 10.0
const ATTACK_COOLDOWN := 0.38
const BITE_COOLDOWN := 0.6  ## a bite hits harder but takes longer
const RELIEF_COOLDOWN := {"pee": 15.0, "poop": 30.0}  ## seconds to recharge
const SQUAT_TIME := 1.0
const ATTACK_TIME := 0.28

var entity_id := 0
var move_input := Vector2.ZERO  ## joystick, x right / y down, length 0..1
var cam_basis := Basis.IDENTITY
var invulnerable := 0.0
var pounce_cd := 0.0
var pouncing := false
var knockback := Vector3.ZERO
var alive := true
var model: ToyCat
var attack_cd := 0.0
var attacking := 0.0
var attack_kind := "scratch"

var _speed := 0.0
var relief_cd := {"pee": 0.0, "poop": 0.0}
var squatting := 0.0
var _squat_pose := 0.0
## Seconds the cat has been standing still (people come over to pet it).
var still_time := 0.0
## Out of energy: lies down and sleeps (no input, nobody can hurt it).
var asleep := false
var sleep_left := 0.0
var _sleep_pose := 0.0
var _ball: SleepingCat
var _zzz: Label3D
## Idle nap: after NAP_DELAY s without input the cat lies down and dozes
## (regains energy); any input wakes it. Unlike `asleep` it can still be hurt.
const NAP_DELAY := 6.0
var napping := false
var _idle := 0.0
signal nap_started
## Meows now and then while awake (seconds between two meows, min / max).
const MEOW_PAUSE := Vector2(15.0, 40.0)
var _next_meow := randf_range(MEOW_PAUSE.x, MEOW_PAUSE.y)


func _ready() -> void:
	entity_id = GameState.new_id()
	collision_layer = 2
	collision_mask = 1 | CityWorld.LAYER_DECK
	floor_snap_length = 0.08  # more would pull the cat into the ground after a teleport
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.2
	shape.height = 0.5
	cs.shape = shape
	cs.position.y = 0.25
	add_child(cs)


## Attach the visual cat (faces -Z, animates itself).
func set_cat(cat: ToyCat) -> void:
	model = cat
	add_child(cat)
	_ball = SleepingCat.new()
	add_child(_ball)


func apply_input(move: Vector2, pounce: bool, basis_for_move: Basis) -> void:
	move_input = move.limit_length(1.0)
	cam_basis = basis_for_move
	if pounce:
		try_pounce()


func try_pounce() -> void:
	_end_nap()
	if pounce_cd > 0.0 or not is_on_floor() or not alive:
		return
	pounce_cd = POUNCE_COOLDOWN
	pouncing = true
	var fwd := -global_basis.z
	velocity = fwd * POUNCE_SPEED + Vector3.UP * POUNCE_UP
	Sfx.play("pounce", 0.15, -4.0)
	pounced.emit()


## Attack: kind is "scratch" (claws) or "bite" (own button).
func try_attack(kind := "scratch") -> bool:
	_end_nap()
	if attack_cd > 0.0 or not alive:
		return false
	attack_kind = kind
	attack_cd = BITE_COOLDOWN if kind == "bite" else ATTACK_COOLDOWN
	attacking = ATTACK_TIME
	if is_on_floor():
		var fwd := -global_basis.z
		var lunge := 4.2 if kind == "bite" else 3.2
		velocity.x = fwd.x * lunge
		velocity.z = fwd.z * lunge
	Sfx.play(attack_kind, 0.12)
	if randf() < 0.3:
		Sfx.play("hiss", 0.1, -6.0)
	attacked.emit(attack_kind)
	return true


## Pee or poop: squats for a moment (can't walk), then the mess is left behind.
func try_relieve(kind: String) -> bool:
	_end_nap()
	if not alive or not is_on_floor() or squatting > 0.0 or relief_cd[kind] > 0.0:
		return false
	relief_cd[kind] = RELIEF_COOLDOWN[kind]
	squatting = SQUAT_TIME
	velocity.x = 0.0
	velocity.z = 0.0
	relieved.emit(kind)
	return true


## How far pee / poop has recharged, 0 to 1 (ready).
func relief_charge(kind: String) -> float:
	return 1.0 - relief_cd[kind] / RELIEF_COOLDOWN[kind]


## Turn instantly towards a target (auto aim for attacks).
func face(point: Vector3) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)


func is_pouncing() -> bool:
	return pouncing


func get_move_speed() -> float:
	return _speed


func map_pos() -> Vector2:
	return Map3D.to_map(global_position)


func hit(from: Vector3) -> bool:
	if invulnerable > 0.0 or not alive:
		return false
	_end_nap()
	invulnerable = INVULN_TIME
	var away := global_position - from
	away.y = 0
	if away.length() < 0.01:
		away = global_basis.z
	knockback = away.normalized() * 7.0
	velocity.y = 3.5
	Sfx.play("hit", 0.05)
	Sfx.play("meow", 0.1, -2.0)
	return true


func _show_zzz(on: bool) -> void:
	if _zzz == null:
		_zzz = Label3D.new()
		_zzz.text = "z Z z"
		_zzz.font_size = 96
		_zzz.pixel_size = 0.0025
		_zzz.outline_size = 18
		_zzz.modulate = Color(0.85, 0.92, 1.0)
		_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(_zzz)
	_zzz.visible = on


func _end_nap() -> void:
	_idle = 0.0
	if napping:
		napping = false
		_show_zzz(asleep)


func fall_asleep(duration: float) -> void:
	if asleep:
		return
	napping = false
	asleep = true
	alive = false
	sleep_left = duration
	attacking = 0.0
	_show_zzz(true)
	Sfx.play("meow", 0.0, -8.0)


func _wake() -> void:
	asleep = false
	alive = true
	invulnerable = 1.0
	_zzz.visible = false
	woke_up.emit()


func _physics_process(delta: float) -> void:
	# idle nap: no input for a while -> lie down; any input -> wake up
	if move_input.length() > 0.1:
		_end_nap()
	elif alive and not asleep and squatting <= 0.0 and is_on_floor():
		_idle += delta
		if _idle >= NAP_DELAY and not napping:
			napping = true
			_show_zzz(true)
			nap_started.emit()
	if asleep or napping:
		_zzz.position = Vector3(0, 0.55 + fmod(Time.get_ticks_msec() * 0.0004, 0.25), 0)
		_zzz.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.004)
	if asleep:
		sleep_left -= delta
		_zzz.position = Vector3(0, 0.55 + fmod(Time.get_ticks_msec() * 0.0004, 0.25), 0)
		_zzz.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.004)
		if sleep_left <= 0.0:
			_wake()
	if alive and not napping:
		_next_meow -= delta
		if _next_meow <= 0.0:
			_next_meow = randf_range(MEOW_PAUSE.x, MEOW_PAUSE.y)
			Sfx.play("meow", 0.12, -6.0)
	pounce_cd = maxf(0.0, pounce_cd - delta)
	attack_cd = maxf(0.0, attack_cd - delta)
	attacking = maxf(0.0, attacking - delta)
	invulnerable = maxf(0.0, invulnerable - delta)
	squatting = maxf(0.0, squatting - delta)
	for k in relief_cd:
		relief_cd[k] = maxf(0.0, relief_cd[k] - delta)
	var on_floor := is_on_floor()
	if not on_floor:
		velocity.y -= GRAVITY * delta
	elif pouncing and velocity.y <= 0.0:
		pouncing = false
	var dir := cam_basis * Vector3(move_input.x, 0, move_input.y)
	var strength := move_input.length() if alive and squatting <= 0.0 else 0.0
	if attacking > ATTACK_TIME - 0.12:
		pass  # keep the lunge velocity for a moment
	elif not pouncing:
		var target_speed := lerpf(WALK_SPEED, RUN_SPEED, clampf((strength - 0.55) / 0.4, 0.0, 1.0)) if strength > 0.1 else 0.0
		var hv := Vector3(velocity.x, 0, velocity.z)
		var want := dir.normalized() * target_speed if strength > 0.1 else Vector3.ZERO
		hv = hv.move_toward(want, (30.0 if strength > 0.1 else 22.0) * delta)
		velocity.x = hv.x
		velocity.z = hv.z
		if strength > 0.1:
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	if on_floor and not pouncing and strength > 0.1 and velocity.y <= 0.0:
		_hop_step(dir.normalized())
	velocity += knockback
	move_and_slide()
	velocity -= knockback
	knockback = knockback.move_toward(Vector3.ZERO, 30.0 * delta)
	_speed = Vector2(velocity.x, velocity.z).length()
	still_time = still_time + delta if _speed < 0.3 and alive and squatting <= 0.0 else 0.0
	_animate()


## Hops when the ground ahead is a low step up or down (dock, bench).
func _hop_step(dir: Vector3) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	# sliding along an edge at a shallow angle: hop straight up it
	if is_on_wall() and dir.dot(-get_wall_normal()) > 0.1:
		var side := -Vector3(get_wall_normal().x, 0, get_wall_normal().z).normalized()
		var edge := _step_height(side * 0.3)
		if edge > STEP_MIN and edge <= STEP_MAX:
			velocity += side * maxf(0.0, 1.2 - velocity.dot(side))
			_hop(sqrt(2.0 * GRAVITY * (edge + minf(HOP_CLEARANCE, edge * 0.6))), edge)
			return
	# look ahead bit by bit: nothing behind a wall or a backrest counts
	var ahead := 0.25
	while ahead < 0.35 + v * 0.18:
		var h := _step_height(dir * ahead)
		if h > STEP_MAX:
			break
		if h > STEP_MIN:
			# jump off just early enough to be up there at the edge
			var extra := minf(HOP_CLEARANCE, h * 0.6)
			var up := sqrt(2.0 * GRAVITY * (h + extra))
			var rise := (up - sqrt(2.0 * GRAVITY * extra)) / GRAVITY
			if ahead <= 0.3 + v * rise:
				_hop(up, h)
			return
		ahead += 0.12
	# step down only right at the edge
	var down := _step_height(dir * (0.1 + v * 0.03))
	if down < -STEP_MIN:
		_hop(HOP_DOWN if down < -0.2 else HOP_DOWN * 0.7, down)


func _hop(up_speed: float, step: float) -> void:
	velocity.y = up_speed
	if absf(step) > 0.2:  # kerbs are too frequent for a sound
		Sfx.play("pounce", 0.15, -14.0)


## Height of the ground at an offset relative to the cat: INF for a wall or the
## lake, 0 where it drops too far for a hop.
func _step_height(offset: Vector3) -> float:
	var from := global_position + offset + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6, collision_mask, [get_rid()])
	q.hit_from_inside = true  # inside a wall or the lake's barrier: normal is zero
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	if hit.normal.y < 0.7:
		return INF
	var h: float = hit.position.y - global_position.y
	return h if h >= -STEP_MAX else 0.0


func _animate() -> void:
	if model == null:
		return
	model.speed = _speed
	model.run_speed = RUN_SPEED
	model.airborne = pouncing or not is_on_floor()
	model.attack = 1.0 - attacking / ATTACK_TIME if attacking > 0.0 else 0.0
	# sleeping: curl up into a ball (smoothly)
	_sleep_pose = move_toward(_sleep_pose, 1.0 if asleep or napping else 0.0, get_physics_process_delta_time() * (2.5 if asleep or napping else 5.0))
	_ball.amount = _sleep_pose
	model.scale = Vector3(1.0 + _sleep_pose * 0.3, 1.0 - _sleep_pose * 0.9, 1.0 - _sleep_pose * 0.5)
	# squatting: rear end down
	_squat_pose = move_toward(_squat_pose, 1.0 if squatting > 0.15 else 0.0, get_physics_process_delta_time() * 6.0)
	# procedural attack motion: duck down, then swipe forward
	if attacking > 0.0:
		var t := 1.0 - attacking / ATTACK_TIME
		model.rotation.x = -sin(t * PI) * 0.35
		model.position.z = -sin(t * PI) * 0.12
	else:
		model.rotation.x = _squat_pose * 0.32
		model.position.z = 0.0
	model.position.y = -_squat_pose * 0.035
	model.visible = _sleep_pose <= 0.5 and (invulnerable <= 0.0 or int(invulnerable * 12.0) % 2 == 1)
