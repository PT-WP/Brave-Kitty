class_name ToyCat
extends Node3D
## Kitty, built from soft round shapes (same look as SleepingCat). Faces -Z,
## feet at y = 0. Player3D feeds speed / airborne / attack every frame; walking,
## galloping, jumping, paw swipes, tail, ears and blinking are procedural.

const FUR := Color("4b4858")
const WHITE := Color("f7f2f6")
const PINK := Color("f5a3b0")
const DARK := Color("1f1b29")
const IRIS := Color("8fdc6a")

const WALK_STRIDE := 0.55  ## metres per gait cycle
const RUN_STRIDE := 1.15
const HEAD_SCALE := 1.22
const HEAD_POS := Vector3(0, 0.325, -0.165)
const TAIL_N := 20
const TAIL_LEN := 0.30
## phase offsets [walk, gallop] and hip position per leg
const LEGS := {
	"LF": [0.25, 0.55, Vector3(-0.055, 0.175, -0.105)], "RF": [0.75, 0.65, Vector3(0.055, 0.175, -0.105)],
	"LH": [0.0, 0.0, Vector3(-0.06, 0.175, 0.105)], "RH": [0.5, 0.1, Vector3(0.06, 0.175, 0.105)],
}

static var _mats := {}

var speed := 0.0
var run_speed := 5.2
var airborne := false
var attack := 0.0  ## 0..1 progress of a paw swipe, 0 = none

var _torso: Node3D
var _head: Node3D
var _open: Node3D
var _closed: Node3D
var _legs := {}
var _tail: BeadChain
var _phase := 0.0
var _move := 0.0
var _run := 0.0
var _air := 0.0
var _t := 0.0
var _blink := 2.0


# ------------------------------------------------------------------ building
static func mat(c: Color) -> Material:
	if not _mats.has(c):
		_mats[c] = Cartoon.palette_mat(c, false)
	return _mats[c]


static func blob(parent: Node3D, pos: Vector3, radii: Vector3, c: Color, seg := 24) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = seg
	m.rings = seg / 2
	return Models.part(parent, m, pos, mat(c), radii)


## Head facing +Z, centred on its own origin: {"head", "open", "closed"}
## (the last two hold the open and the closed eyes).
static func build_head(parent: Node3D) -> Dictionary:
	var head := Node3D.new()
	parent.add_child(head)
	blob(head, Vector3.ZERO, Vector3(0.092, 0.078, 0.08), FUR, 32)
	blob(head, Vector3(0, -0.026, 0.05), Vector3(0.052, 0.034, 0.038), WHITE)  # muzzle
	blob(head, Vector3(0, -0.006, 0.086), Vector3(0.011, 0.008, 0.007), PINK, 16)
	var open := Node3D.new()
	var closed := Node3D.new()
	head.add_child(open)
	head.add_child(closed)
	for s: float in [-1.0, 1.0]:
		for inner: bool in [false, true]:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.004
			cm.bottom_radius = 0.021 if inner else 0.034
			cm.height = 0.045 if inner else 0.066
			cm.radial_segments = 16
			var e := Models.part(head, cm, Vector3(s * 0.052, 0.078, 0.016 if inner else 0.0), mat(PINK if inner else FUR), Vector3(1, 1, 0.55))
			e.rotation = Vector3(-0.05, 0, -s * 0.28)
		# closed: a little arc of dots, curved downwards
		for i in 9:
			var x := lerpf(-1.0, 1.0, i / 8.0)
			var p := Vector2(s * 0.044 + x * 0.019, 0.010 - (1.0 - x * x) * 0.010)
			blob(closed, _on_head(p), Vector3.ONE * 0.0034, DARK, 8)
		# open: big iris, big pupil, two highlights, lying on the head's surface
		var eye := Node3D.new()
		var c := Vector2(s * 0.042, 0.014)
		eye.position = _on_head(c) * 0.97
		eye.rotation = Vector3(-0.15, s * 0.48, 0)
		open.add_child(eye)
		blob(eye, Vector3.ZERO, Vector3(0.0235, 0.0265, 0.010), IRIS, 24)
		blob(eye, Vector3(-s * 0.002, 0, 0.0045), Vector3(0.0165, 0.0205, 0.0085), DARK, 24)
		blob(eye, Vector3(0.006, 0.009, 0.0115), Vector3(0.0060, 0.0066, 0.003), Color.WHITE, 12)
		blob(eye, Vector3(-0.006, -0.008, 0.0112), Vector3(0.0030, 0.0032, 0.002), Color.WHITE, 10)
	return {"head": head, "open": open, "closed": closed}


static func _on_head(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, 0.08 * sqrt(maxf(0.0, 1.0 - pow(p.x / 0.092, 2.0) - pow(p.y / 0.078, 2.0))))


func _ready() -> void:
	_torso = Node3D.new()
	_torso.position.y = 0.2
	add_child(_torso)
	blob(_torso, Vector3(0, 0.005, 0.01), Vector3(0.102, 0.098, 0.175), FUR, 32)
	blob(_torso, Vector3(0, 0.012, 0.085), Vector3(0.108, 0.102, 0.105), FUR)  # rump
	blob(_torso, Vector3(0, 0.055, -0.105), Vector3(0.072, 0.085, 0.07), FUR)  # neck
	blob(_torso, Vector3(0, 0.005, -0.125), Vector3(0.062, 0.072, 0.062), WHITE)  # bib
	blob(_torso, Vector3(0, -0.032, 0.0), Vector3(0.084, 0.072, 0.145), WHITE)  # belly
	blob(_torso, Vector3(0.02, 0.098, 0.05), Vector3(0.036, 0.014, 0.028), WHITE)  # back patch
	var h := build_head(_torso)
	_head = h.head
	_open = h.open
	_closed = h.closed
	_closed.visible = false
	_head.position = HEAD_POS - _torso.position
	_head.scale = Vector3.ONE * HEAD_SCALE
	_head.rotation.y = PI
	for key: String in LEGS:
		var hip := Node3D.new()
		hip.position = LEGS[key][2]
		add_child(hip)
		var cm := CapsuleMesh.new()
		cm.radius = 0.034
		cm.height = 0.19
		cm.radial_segments = 20
		Models.part(hip, cm, Vector3(0, -0.065, 0), mat(FUR))
		blob(hip, Vector3(0, -0.148, -0.012), Vector3(0.039, 0.028, 0.050), WHITE)
		_legs[key] = hip
		MeshBaker.bake(hip)
	for n: Node3D in [_open, _closed]:
		MeshBaker.bake(n)
	MeshBaker.bake(_head, [_open, _closed])
	MeshBaker.bake(_torso, [_head])
	var sizes := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in TAIL_N:
		var k := i / float(TAIL_N - 1)
		sizes.append(lerpf(0.031, 0.025, k))
		cols.append(WHITE if k > 0.8 else FUR)
	_tail = BeadChain.new(sizes, cols)
	add_child(_tail)


# ------------------------------------------------------------------ animation
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_move = move_toward(_move, 0.0 if airborne else clampf(speed / 1.2, 0.0, 1.0), delta * 6.0)
	_run = move_toward(_run, clampf((speed - 2.6) / (run_speed - 2.6), 0.0, 1.0), delta * 4.0)
	_air = move_toward(_air, 1.0 if airborne else 0.0, delta * 9.0)
	_phase = fposmod(_phase + delta * clampf(speed / lerpf(WALK_STRIDE, RUN_STRIDE, _run), 0.0, 5.0), 1.0)
	var idle := 1.0 - _move
	var breath := sin(_t * 2.2) * idle
	var swipe := sin(attack * PI) if attack > 0.0 else 0.0

	# legs: stance swings back along the ground, then lift and reach forward
	var amp := lerpf(0.5, 0.85, _run)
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
		var a := swing * amp * _move + _air * (1.0 if front else -1.0)
		var hip: Node3D = _legs[key]
		hip.position = d[2] + Vector3(0, lift * 0.035 * _move, 0)
		if key == "RF" and swipe > 0.0:
			a += 1.75 * swipe
			hip.position += Vector3(0, 0.05, -0.03) * swipe
		hip.rotation.x = a

	# body: little bounce while walking, rocking gallop, breathing at rest
	var beat := sin(_phase * TAU * 2.0)
	var rock := sin(_phase * TAU) * _run * _move
	_torso.position.y = 0.2 + beat * 0.006 * _move * (1.0 - _run) + absf(rock) * 0.02 + breath * 0.0015
	_torso.rotation = Vector3(rock * 0.13 + _air * 0.12 + swipe * 0.1, 0, sin(_phase * TAU) * 0.035 * _move * (1.0 - _run))
	_torso.scale = Vector3(1.0 + breath * 0.008, 1.0 + breath * 0.012, 1.0 + _run * _move * 0.05 + _air * 0.06)

	# head stays level and looks around a little while standing
	_head.rotation = Vector3(rock * 0.10 + _air * 0.10 + beat * 0.02 * _move, PI + sin(_t * 0.7) * sin(_t * 0.31) * 0.28 * idle, sin(_t * 0.5) * 0.05 * idle)
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(1.8, 4.5)
	_open.visible = _blink >= 0.0
	_closed.visible = _blink < 0.0

	# tail: an S-curve standing up, streaming back at speed
	var back := clampf(_run * _move + _air, 0.0, 1.0)
	var p := _torso.transform * Vector3(0, 0.055, 0.17)
	var step := TAIL_LEN / (TAIL_N - 1)
	for i in TAIL_N:
		var k := i / float(TAIL_N - 1)
		_tail.place(i, p)
		var up := lerpf(lerpf(0.35, 1.75, minf(1.0, k * 1.8)) - maxf(0.0, k - 0.6) * 2.2, 0.35 + sin(_t * 9.0 - k * 3.0) * 0.18, back)
		var side := sin(_t * lerpf(1.8, 4.0, _move) - k * 2.6) * 0.5 * k
		p += Vector3(sin(side), sin(up) * cos(side), cos(up) * cos(side)) * step
