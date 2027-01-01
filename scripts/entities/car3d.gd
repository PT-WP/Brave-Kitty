class_name Car3D
extends Node3D
## Car driving in a loop on one lane of the ring road; rounds the corners,
## brakes behind other cars and honks at the cat.

const CRUISE := 8.5  # m/s
const HALF_LEN := 2.0
const HALF_WID := 0.85

var entity_id := 0
var points: Array[Vector3] = []  # world space loop
var dist := 0.0
var speed := CRUISE
var player: Player3D
var others: Array = []
var loop := true  ## false: drive the route once, then restart (through traffic)
static var pedestrians: Array = []
## Zebra crossings (map centres) with pedestrian lights; cycle in seconds.
const CROSSINGS := [Vector2(30, 11), Vector2(30, 49), Vector2(11, 30), Vector2(49, 30)]
## Signal cycle (German order): green -> yellow -> red (pedestrians walk) -> red+yellow.
enum Phase { GREEN, YELLOW, RED, RED_YELLOW }
const CYCLE := 18.0
const GREEN_END := 9.0
const YELLOW_END := 11.0
const RED_END := 17.0
## Car centre stops this far before the crossing centre (stop line 4.4 m + half car).
const STOP_AT := 6.6
## Pedestrians get green this long after the cars' red starts (clearance time).
const PED_CLEARANCE := 1.0
var _engine: AudioStreamPlayer3D


static func cycle_time() -> float:
	return fmod(Time.get_ticks_msec() / 1000.0, CYCLE)


static func phase() -> Phase:
	var t := cycle_time()
	if t < GREEN_END:
		return Phase.GREEN
	if t < YELLOW_END:
		return Phase.YELLOW
	if t < RED_END:
		return Phase.RED
	return Phase.RED_YELLOW


## True while cars may drive (not red); pedestrians wait.
static func cars_green() -> bool:
	return phase() != Phase.RED


## Pedestrians have green only during the cars' red phase (after the clearance time).
static func peds_walk() -> bool:
	return phase() == Phase.RED and cycle_time() >= YELLOW_END + PED_CLEARANCE
var honk_cd := 0.0
var _total := 0.0
var _model: ToyCar
var _want := CRUISE
var _think_cd := randf() * 0.16
var _near_d := 0.0  ## distance to the cat, updated with every "think"
var _skipped := 0.0
var _frame := randi() % 3


func setup(map_points: Array[Vector2], start_frac: float, model_index: int, p: Player3D, is_loop := true) -> void:
	player = p
	loop = is_loop
	points.clear()
	for m in map_points:
		points.append(Map3D.to_world(m, CityWorld.ROAD_Y))
	_total = 0.0
	for i in (points.size() if loop else points.size() - 1):
		_total += points[i].distance_to(points[(i + 1) % points.size()])
	dist = _total * start_frac
	_model = ToyCar.create(model_index)
	add_child(_model)
	_update(0.0)


func _ready() -> void:
	entity_id = GameState.new_id()
	_engine = AudioStreamPlayer3D.new()
	var wav: AudioStreamWAV = load("res://assets/sfx/engine.wav")
	if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_engine.stream = wav
	_engine.max_distance = 28.0
	_engine.unit_size = 4.0
	_engine.volume_db = -8.0
	_engine.autoplay = true
	add_child(_engine)


func _process(delta: float) -> void:
	# looking around (all cars, lights, people) is the costly part: near the cat
	# ~12x, far away ~6x per second is plenty; driving itself stays per frame
	_skipped += delta
	_frame += 1
	if _near_d > 60.0 and _frame % 3 != 0:
		return  # far away: move every third frame only
	delta = _skipped
	_skipped = 0.0
	_think_cd -= delta
	if _think_cd <= 0.0:
		_near_d = global_position.distance_to(player.global_position)
		_think_cd = 0.08 if _near_d < 45.0 else 0.16
		if _engine:
			_engine.stream_paused = _near_d > 30.0
		if GameState.mobile:
			visible = _near_d < 110.0  # gone in the haze
		_want = _wanted_speed()
	var want := _want
	var fwd := -global_basis.z
	speed = move_toward(speed, want, (12.0 if want < speed else 4.0) * delta)
	dist += speed * delta
	if dist >= _total:
		if loop:
			dist = fmod(dist, _total)
		elif player.global_position.distance_to(points[0]) > 25.0:
			dist = 0.0
			_update(0.0)
			return
		else:
			dist = _total - 0.01
			speed = 0.0
	_update(delta)
	if _near_d < 35.0:
		_engine.pitch_scale = 0.7 + speed / CRUISE * 0.6
		for w in _model.wheels:
			w.rotate_object_local(Vector3.RIGHT, -speed * delta / ToyCar.WHEEL_R)
	honk_cd -= delta
	if honk_cd <= 0.0 and player.alive:
		var rel := player.global_position - global_position
		var ahead := rel.dot(fwd)
		if ahead > 2.0 and ahead < 9.0 and absf(rel.dot(global_basis.x)) < 1.0:
			Sfx.play("honk", 0.05, -4.0)
			honk_cd = 3.0


## Speed this car wants to drive, given traffic, lights and people ahead.
func _wanted_speed() -> float:
	# keep distance to the car ahead and stop for a cat right in front
	var want := CRUISE
	var fwd := -global_basis.z
	for o in others:
		if o == self:
			continue
		var rel: Vector3 = o.global_position - global_position
		if rel.dot(fwd) > 0 and rel.dot(fwd) < 9.0 and absf(rel.dot(global_basis.x)) < 1.2:
			want = minf(want, maxf(0.0, (rel.dot(fwd) - 5.5) * 2.0))
	# traffic lights at the zebra crossings: stop at the line on red / red+yellow,
	# and on yellow if there is still room to brake comfortably
	var ph := phase()
	if ph != Phase.GREEN:
		for cr in CROSSINGS:
			var rc: Vector3 = Map3D.to_world(cr) - global_position
			var ahead_c := rc.dot(fwd)
			var to_line := ahead_c - STOP_AT
			if to_line < -0.8 or ahead_c > 30.0 or absf(rc.dot(global_basis.x)) > 4.0:
				continue  # already past the line, far away or another road
			if ph == Phase.YELLOW and to_line < speed * (YELLOW_END - cycle_time()):
				continue  # reaches the line while still yellow: drive on
			want = minf(want, maxf(0.0, to_line * 1.2))
	# stop for people on the road (zebra crossings)
	for p in pedestrians:
		if not is_instance_valid(p):
			continue
		var rp: Vector3 = p.global_position - global_position
		var ahead_p := rp.dot(fwd)
		if ahead_p > 1.0 and ahead_p < 10.0 and absf(rp.dot(global_basis.x)) < 1.8:
			want = minf(want, maxf(0.0, (ahead_p - 3.5) * 1.6))
	return want


func hits(world_pos: Vector3) -> bool:
	var rel := world_pos - global_position
	return absf(rel.dot(global_basis.z)) < HALF_LEN and absf(rel.dot(global_basis.x)) < HALF_WID and rel.y < 1.2


func _update(delta: float) -> void:
	var d := dist
	var segs := points.size() if loop else points.size() - 1
	for i in segs:
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var l := a.distance_to(b)
		if d <= l:
			var pos := a.lerp(b, d / l)
			var dir := (b - a).normalized()
			# smooth the turn near the corner
			var next_dir := dir
			if loop or i + 2 < points.size():
				next_dir = (points[(i + 2) % points.size()] - b).normalized()
			var t := clampf(1.0 - (l - d) / 4.0, 0.0, 1.0)
			var face := dir.lerp(next_dir, t * 0.5).normalized()
			position = pos
			var yaw := atan2(-face.x, -face.z)
			rotation.y = yaw if delta == 0.0 else lerp_angle(rotation.y, yaw, clampf(delta * 10.0, 0, 1))
			return
		d -= l
