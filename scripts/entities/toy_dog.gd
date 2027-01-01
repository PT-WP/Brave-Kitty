class_name ToyDog
extends Node3D
## The park dog in the soft round style of ToyCat. Faces -Z, feet at y = 0.
## Dog3D sets speed / mood / bow; gait, wagging tail, floppy ears, tongue and
## blinking are procedural.

enum Mood { CALM, HAPPY, ANGRY, SCARED }

const FUR := Color("f2c48a")
const PATCH := Color("d99a5b")
const LIGHT := Color("fff3e0")
const COLLAR := Color("f26d78")
const DARK := Color("2d2233")
const TONGUE := Color("ff8fa0")
const WALK_STRIDE := 0.85  ## metres per gait cycle
const RUN_STRIDE := 1.9
const TORSO_Y := 0.43
const TAIL_N := 24
## phase offsets [walk, gallop] and hip position per leg
const LEGS := {
	"LF": [0.25, 0.55, Vector3(-0.085, 0.345, -0.155)], "RF": [0.75, 0.65, Vector3(0.085, 0.345, -0.155)],
	"LH": [0.0, 0.0, Vector3(-0.085, 0.345, 0.165)], "RH": [0.5, 0.1, Vector3(0.085, 0.345, 0.165)],
}

var speed := 0.0
var mood := Mood.CALM
var bow := 0.0  ## 0..1 play bow: chest down, rear up
var airborne := false

var _torso: Node3D
var _head: Node3D
var _open: Node3D
var _closed: Node3D
var _tongue: Node3D
var _ears: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _legs := {}
var _tail: BeadChain
var _phase := 0.0
var _move := 0.0
var _run := 0.0
var _air := 0.0
var _happy := 0.0
var _angry := 0.0
var _scared := 0.0
var _wag := 0.0
var _t := randf() * 10.0
var _blink := 2.0


func _ready() -> void:
	_torso = Node3D.new()
	_torso.position.y = TORSO_Y
	add_child(_torso)
	ToyCat.blob(_torso, Vector3(0, 0, 0.01), Vector3(0.138, 0.132, 0.25), FUR, 32)
	ToyCat.blob(_torso, Vector3(0, 0.0, -0.14), Vector3(0.146, 0.150, 0.135), FUR)  # chest
	ToyCat.blob(_torso, Vector3(0, 0.008, 0.155), Vector3(0.140, 0.136, 0.130), FUR)  # rump
	ToyCat.blob(_torso, Vector3(0, -0.028, 0.0), Vector3(0.118, 0.115, 0.215), LIGHT)  # belly
	ToyCat.blob(_torso, Vector3(0, -0.015, -0.175), Vector3(0.100, 0.115, 0.112), LIGHT)  # bib
	ToyCat.blob(_torso, Vector3(0.045, 0.088, 0.085), Vector3(0.085, 0.052, 0.095), PATCH)  # back patch
	var neck := ToyCat.blob(_torso, Vector3(0, 0.115, -0.205), Vector3(0.090, 0.130, 0.090), FUR)
	neck.rotation.x = -0.45
	var collar := TorusMesh.new()
	collar.inner_radius = 0.074
	collar.outer_radius = 0.106
	collar.rings = 28
	collar.ring_segments = 12
	Models.part(_torso, collar, Vector3(0, 0.118, -0.212), ToyCat.mat(COLLAR)).rotation.x = -0.45
	ToyCat.blob(_torso, Vector3(0, 0.052, -0.302), Vector3(0.023, 0.025, 0.010), Color("ffd363"), 16)  # tag
	_build_head()
	for key: String in LEGS:
		var hip := Node3D.new()
		hip.position = LEGS[key][2]
		add_child(hip)
		var cm := CapsuleMesh.new()
		cm.radius = 0.047
		cm.height = 0.36
		cm.radial_segments = 20
		Models.part(hip, cm, Vector3(0, -0.13, 0), ToyCat.mat(FUR))
		ToyCat.blob(hip, Vector3(0, -0.308, -0.016), Vector3(0.054, 0.037, 0.070), LIGHT)
		_legs[key] = hip
		MeshBaker.bake(hip)
	var moving: Array = [_open, _closed, _tongue]
	moving.append_array(_ears)
	moving.append_array(_brows)
	for n: Node3D in moving:
		if n != _tongue:
			MeshBaker.bake(n)
	MeshBaker.bake(_head, moving)
	MeshBaker.bake(_torso, [_head])
	var sizes := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in TAIL_N:
		var k := i / float(TAIL_N - 1)
		sizes.append(lerpf(0.040, 0.030, k))
		cols.append(LIGHT if k > 0.75 else FUR)
	_tail = BeadChain.new(sizes, cols)
	add_child(_tail)


## Built facing +Z, then turned around.
func _build_head() -> void:
	_head = Node3D.new()
	_head.position = Vector3(0, 0.265, -0.285)
	_head.rotation.y = PI
	_torso.add_child(_head)
	var r := Vector3(0.132, 0.122, 0.120)
	ToyCat.blob(_head, Vector3.ZERO, r, FUR, 32)
	ToyCat.blob(_head, Vector3(0, -0.040, 0.092), Vector3(0.072, 0.054, 0.082), LIGHT)  # muzzle
	ToyCat.blob(_head, Vector3(0, -0.010, 0.165), Vector3(0.028, 0.021, 0.018), DARK, 16)
	_tongue = ToyCat.blob(_head, Vector3(0, -0.088, 0.134), Vector3(0.024, 0.036, 0.012), TONGUE, 16)
	_open = Node3D.new()
	_closed = Node3D.new()
	_head.add_child(_open)
	_head.add_child(_closed)
	for s: float in [-1.0, 1.0]:
		for i in 15:  # smile along the muzzle
			var k := i / 14.0
			var p := Vector3(s * k * 0.046, -0.058 - sin(k * PI) * 0.010 + k * 0.010, 0.0)
			var q := 1.0 - pow(p.x / 0.072, 2.0) - pow((p.y + 0.040) / 0.054, 2.0)
			ToyCat.blob(_head, Vector3(p.x, p.y, 0.092 + 0.082 * sqrt(maxf(q, 0.0))), Vector3.ONE * 0.0042, DARK, 8)
		var eye := Node3D.new()
		eye.position = _on(r, Vector2(s * 0.054, 0.026)) * 0.97
		eye.rotation = Vector3(-0.15, s * 0.42, 0)
		_open.add_child(eye)
		ToyCat.blob(eye, Vector3.ZERO, Vector3(0.0215, 0.0265, 0.011), DARK)
		ToyCat.blob(eye, Vector3(0.006, 0.010, 0.0085), Vector3(0.0072, 0.0080, 0.0035), Color.WHITE, 12)
		ToyCat.blob(eye, Vector3(-0.006, -0.009, 0.0088), Vector3(0.0036, 0.0038, 0.0022), Color.WHITE, 10)
		for i in 9:
			var x := lerpf(-1.0, 1.0, i / 8.0)
			ToyCat.blob(_closed, _on(r, Vector2(s * 0.054 + x * 0.021, 0.020 + (1.0 - x * x) * 0.010)), Vector3.ONE * 0.0042, DARK, 8)
		var brow := Node3D.new()
		brow.position = _on(r, Vector2(s * 0.054, 0.066))
		_head.add_child(brow)
		ToyCat.blob(brow, Vector3.ZERO, Vector3(0.024, 0.0085, 0.010), PATCH.darkened(0.25), 12)
		_brows.append(brow)
		var ear := Node3D.new()  # floppy, hanging from the top of the head
		ear.position = Vector3(s * 0.096, 0.082, -0.012)
		_head.add_child(ear)
		ToyCat.blob(ear, Vector3(s * 0.020, -0.070, 0.0), Vector3(0.026, 0.094, 0.056), PATCH)
		_ears.append(ear)
	_closed.visible = false


static func _on(r: Vector3, p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, r.z * sqrt(maxf(0.0, 1.0 - pow(p.x / r.x, 2.0) - pow(p.y / r.y, 2.0))))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_move = move_toward(_move, 0.0 if airborne else clampf(speed / 1.0, 0.0, 1.0), delta * 6.0)
	_run = move_toward(_run, clampf((speed - 2.7) / 1.3, 0.0, 1.0), delta * 4.0)
	_air = move_toward(_air, 1.0 if airborne else 0.0, delta * 9.0)
	_happy = move_toward(_happy, 1.0 if mood == Mood.HAPPY else 0.0, delta * 4.0)
	_angry = move_toward(_angry, 1.0 if mood == Mood.ANGRY else 0.0, delta * 6.0)
	_scared = move_toward(_scared, 1.0 if mood == Mood.SCARED else 0.0, delta * 6.0)
	_phase = fposmod(_phase + delta * clampf(speed / lerpf(WALK_STRIDE, RUN_STRIDE, _run), 0.0, 4.0), 1.0)
	var idle := 1.0 - _move
	var breath := sin(_t * 2.6) * idle
	var beat := sin(_phase * TAU * 2.0)
	var rock := sin(_phase * TAU) * _run * _move

	# body first: the legs hang from it while it bows
	var sink := bow * 0.085
	_torso.position = Vector3(0, TORSO_Y + beat * 0.008 * _move * (1.0 - _run) + absf(rock) * 0.03 - sink, 0)
	_torso.rotation = Vector3(rock * 0.11 + _air * 0.10 - bow * 0.42, 0, sin(_phase * TAU) * 0.03 * _move + sin(_wag) * 0.05 * _happy)
	_torso.scale = Vector3(1.0 + breath * 0.008, 1.0 + breath * 0.014, 1.0 + _run * _move * 0.05)

	var amp := lerpf(0.42, 0.75, _run)
	var duty := lerpf(0.6, 0.42, _run)
	for key: String in LEGS:
		var d: Array = LEGS[key]
		var ph := fposmod(_phase + lerpf(d[0], d[1], _run), 1.0)
		var swing := 0.0  # +1 = forward
		var lift := 0.0
		if ph < duty:
			swing = lerpf(1.0, -1.0, ph / duty)
		else:
			var s := (ph - duty) / (1.0 - duty)
			swing = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, s))
			lift = sin(s * PI)
		var front := key.ends_with("F")
		var hip: Node3D = _legs[key]
		hip.position = d[2] + Vector3(0, lift * 0.05 * _move, 0)
		hip.rotation.x = swing * amp * _move + _air * (0.9 if front else -0.9)
		if front:  # play bow: front legs stretched out on the ground
			hip.position += Vector3(0, -0.175, -0.03) * bow
			hip.rotation.x += 1.0 * bow

	# head: level while walking, up and tilting when playful, low when angry
	_head.rotation = Vector3(
		rock * 0.08 + beat * 0.02 * _move - bow * 0.45 + _angry * 0.16 + _scared * 0.12,
		PI + sin(_t * 0.6) * sin(_t * 0.27) * 0.3 * idle * (1.0 - _angry),
		sin(_t * 1.5) * 0.14 * _happy * idle)
	_head.position.y = 0.265 - _angry * 0.05 - _scared * 0.04
	_tongue.visible = _angry < 0.3 and _scared < 0.3 and (_happy > 0.3 or _run > 0.3)
	_tongue.position.y = -0.088 + sin(_t * 11.0) * 0.004
	var flap := beat * 0.10 * _move + absf(rock) * 0.45 + _air * 0.5
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_ears[i].rotation = Vector3(-_scared * 0.5 - _run * _move * 0.3, 0, s * (0.16 + flap + _angry * 0.25 - _scared * 0.08))
		_brows[i].rotation.z = s * (_angry * 0.7 - _scared * 0.5)
		_brows[i].position.y = 0.066 - _angry * 0.020 + _happy * 0.006
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(1.8, 4.5)
	_open.visible = _blink >= 0.0
	_closed.visible = _blink < 0.0

	# tail: wags from side to side, stiff when angry, tucked in when scared
	_wag += delta * lerpf(5.0, 17.0, _happy)
	var width := lerpf(0.30, 0.85, _happy) * (1.0 - _angry * 0.85) * (1.0 - _scared)
	var p := _torso.transform * Vector3(0, 0.060, 0.265)
	for i in TAIL_N:
		var k := i / float(TAIL_N - 1)
		_tail.place(i, p)
		var up := lerpf(0.55, 1.35, k) + bow * 0.3
		up = lerpf(up, 0.95, _angry)
		up = lerpf(up, lerpf(-1.1, -2.3, k), _scared)
		var side := sin(_wag - k * 0.8) * width * (0.35 + 0.65 * k)
		p += Vector3(sin(side), sin(up) * cos(side), cos(up) * cos(side)) * 0.0125
