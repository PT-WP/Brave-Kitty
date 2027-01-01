class_name ToyPerson
## Soft, round people in the style of ToyCat. Keeps the skeleton and the clips
## of the imported character and replaces its faceted meshes by one smooth
## skinned mesh per outfit, tinted per person through vertex colours.
## Build space = the rig's T-pose in metres: face towards -Y, up +Z, .L = +X.

const CLOTHES := [Color("ff9db0"), Color("7cc7f0"), Color("ffd363"), Color("8fd6a0"), Color("bda6f0"), Color("ffb07f"), Color("f6f0ff"), Color("6fcfc4")]
const TROUSERS := [Color("6f8fd0"), Color("8f7fc4"), Color("5fa8a8"), Color("c79a78"), Color("e59aa8"), Color("7c89b8")]
const HAIR := [Color("7a4a35"), Color("b9774a"), Color("f0c060"), Color("4a3a48"), Color("d9694f"), Color("9a6a90")]
const SKIN := [Color("ffd9bd"), Color("f6c39c"), Color("dca078"), Color("b67a56"), Color("8a5a42")]
const SHOES := [Color("ffffff"), Color("f47c7c"), Color("5f6fa8")]
const UNIT := 0.01  ## the rigs are modelled in 1/100 m

const HEAD_SCALE := 1.35  ## toy proportions, around the head bone
const HEAD_C := Vector3(0, -0.055, 1.705)
const HEAD_R := Vector3(0.130, 0.120, 0.128)

static var _geo := {}  ## outfit -> {"arrays", "spans"}
static var _mat: StandardMaterial3D

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _idx := PackedInt32Array()
var _spans: Array = []  ## [role, vertex count]
var _bind := {}  ## bone name -> index in the skin
var _at := {}  ## bone name -> position in the T-pose (m)
var _spine: Array = []  ## [bone index, z of the middle of its segment]
var _cuffs := false  ## long sleeves end in a contrasting cuff
var _body: Array = []  ## torso profile: [z, half width, half depth]


# ------------------------------------------------------------------ public
static func apply(model: Node3D, outfit: String) -> void:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return
	var skin: Skin = null
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			skin = mi.skin
			mi.queue_free()
			mi.visible = false
	if skin == null:
		return
	if not _geo.has(outfit):
		_geo[outfit] = ToyPerson.new()._build(sk, skin, outfit)
	var g: Dictionary = _geo[outfit]
	var col := _colours(outfit)
	var cols := PackedColorArray()
	for s: Array in g.spans:
		var part := PackedColorArray()
		part.resize(s[1])
		part.fill((col[s[0]] as Color).srgb_to_linear())
		cols.append_array(part)
	var a: Array = (g.arrays as Array).duplicate()
	a[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], g.lods)
	if _mat == null:
		_mat = Cartoon.palette_mat(Color.WHITE, true)
	var out := MeshInstance3D.new()
	out.name = "ToyPerson"
	out.mesh = mesh
	out.skin = skin
	out.material_override = _mat
	sk.add_child(out)
	out.skeleton = out.get_path_to(sk)


static func _colours(outfit: String) -> Dictionary:
	var skin: Color = SKIN.pick_random()
	var hair: Color = HAIR.pick_random()
	var shirt: Color = CLOTHES.pick_random()
	while absf(shirt.get_luminance() - skin.get_luminance()) < 0.06 and absf(shirt.h - skin.h) < 0.08:
		shirt = CLOTHES.pick_random()
	var second: Color = CLOTHES.pick_random()
	while second == shirt or (outfit == "suit" and second == CLOTHES[6]):
		second = CLOTHES.pick_random()
	var c := {
		"skin": skin, "nose": skin.lerp(Color("f08070"), 0.22), "blush": skin.lerp(Color("ff7f86"), 0.42), "hair": hair, "brow": hair.darkened(0.25),
		"shirt": shirt, "second": second, "legs": TROUSERS.pick_random(), "shoes": SHOES.pick_random(), "sole": Color("fff6ea"),
		"white": Color("fffaf2"), "dark": Color("2d2233"), "mouth": skin.lerp(Color("a03048"), 0.7), "straw": Color("ffe2a0"), "gold": Color("ffd363"),
	}
	if outfit == "suit":
		c.legs = c.shirt.darkened(0.12)
	elif outfit == "catcher":
		c.merge({"skin": SKIN[1], "nose": SKIN[1].lerp(Color("f08070"), 0.3), "shirt": Color("ff8a3c"), "second": Color("fff3a0"),
			"legs": Color("4a5682"), "shoes": Color("3d3a4c"), "hair": Color("5a3d33"), "brow": Color("3c2823"), "mouth": Color("8a3a3a")}, true)
	return c


## Mitten hands: drops the finger tracks (two thirds of every clip) from the
## shared animations of this character.
static func strip_fingers(player: AnimationPlayer) -> void:
	for n in player.get_animation_list():
		var a := player.get_animation(n)
		if a.has_meta("stripped"):
			continue
		a.set_meta("stripped", true)
		for t in range(a.get_track_count() - 1, -1, -1):
			var bone := String(a.track_get_path(t).get_concatenated_subnames())
			for f: String in ["Index", "Middle", "Ring", "Pinky", "Thumb", "PT."]:
				if bone.begins_with(f):
					a.remove_track(t)
					break


# ------------------------------------------------------------------ geometry helpers
## Lofted surface through rings of equal size, closed at both ends.
## `w`: Callable(Vector3) -> [bone a, bone b, share of b].
func _loft(role: String, rings: Array, w: Callable) -> void:
	var base := _v.size()
	var seg: int = (rings[0] as PackedVector3Array).size()
	var pts := PackedVector3Array()
	var mids := PackedVector3Array()
	for r: PackedVector3Array in rings:
		var mid := Vector3.ZERO
		for p in r:
			mid += p / seg
		mids.append(mid)
		pts.append_array(r)
	var last := rings.size() - 1
	pts.append(mids[0])
	pts.append(mids[last])
	var tri := PackedInt32Array()
	for i in last:
		for k in seg:
			var a := i * seg + k
			var b := i * seg + (k + 1) % seg
			tri.append_array([a, b, a + seg, b, b + seg, a + seg])
	for k in seg:
		tri.append_array([pts.size() - 2, (k + 1) % seg, k])
		tri.append_array([pts.size() - 1, last * seg + k, last * seg + (k + 1) % seg])
	var nrm := PackedVector3Array()
	nrm.resize(pts.size())
	for t in range(0, tri.size(), 3):
		var f := (pts[tri[t + 2]] - pts[tri[t]]).cross(pts[tri[t + 1]] - pts[tri[t]])
		for j in 3:
			nrm[tri[t + j]] += f
	# outwards = away from the ring centres; flip the whole part if needed
	var side := 0.0
	for i in rings.size():
		for k in seg:
			side += nrm[i * seg + k].dot(pts[i * seg + k] - mids[i])
	if side < 0.0:
		for t in range(0, tri.size(), 3):
			var q := tri[t]
			tri[t] = tri[t + 1]
			tri[t + 1] = q
	for i in pts.size():
		var n := nrm[i] * 1000.0
		_n.append((n if side >= 0.0 else -n).normalized() if n.length() > 0.0 else Vector3.BACK)
		var b: Array = w.call(pts[i])
		var at := pts[i]
		if b[0] == _bind["Head"]:
			at = _at["Head"] + (at - _at["Head"]) * HEAD_SCALE
		_v.append(at * UNIT)
		_bones.append_array([b[0], b[1], 0, 0])
		_weights.append_array([1.0 - b[2], b[2], 0.0, 0.0])
	for t in tri:
		_idx.append(base + t)
	_spans.append([role, pts.size()])


func _rigid(bone: String) -> Callable:
	var b: int = _bind[bone]
	return func(_p: Vector3) -> Array: return [b, b, 0.0]


## Ellipsoid. `shape`: optional Callable(Vector3) -> Vector3 to deform it.
func _ball(role: String, c: Vector3, r: Vector3, w: Callable, seg := 12, turn := Basis.IDENTITY, shape := Callable()) -> void:
	var rings := []
	var rows := maxi(4, seg * 2 / 3)
	for i in range(0, rows + 1):
		# the first / last ring is a tiny circle, closed by the loft
		var a := lerpf(0.06, PI - 0.06, i / float(rows))
		var ring := PackedVector3Array()
		for k in seg:
			var b := TAU * k / seg
			var p := c + turn * (Vector3(sin(a) * cos(b), sin(a) * sin(b), -cos(a)) * r)
			ring.append(shape.call(p) if shape.is_valid() else p)
		rings.append(ring)
	_loft(role, rings, w)


## Tube with round ends through `st` = [[centre, radius u, radius v], ...].
func _tube(role: String, st: Array, u: Vector3, v: Vector3, w: Callable, seg := 12, round0 := 0.6, round1 := 0.6) -> void:
	var rings := []
	var n := st.size()
	var dir0 := ((st[0][0] as Vector3) - (st[1][0] as Vector3)).normalized()
	var dir1 := ((st[n - 1][0] as Vector3) - (st[n - 2][0] as Vector3)).normalized()
	for k: float in [0.15, 0.5, 0.8]:  # ring radius share, from the tip
		rings.append(_ring(st[0][0] + dir0 * sqrt(1.0 - k * k) * minf(st[0][1], st[0][2]) * round0, st[0][1] * k, st[0][2] * k, u, v, seg))
	for s: Array in st:
		rings.append(_ring(s[0], s[1], s[2], u, v, seg))
	for k: float in [0.8, 0.5, 0.15]:
		rings.append(_ring(st[n - 1][0] + dir1 * sqrt(1.0 - k * k) * minf(st[n - 1][1], st[n - 1][2]) * round1, st[n - 1][1] * k, st[n - 1][2] * k, u, v, seg))
	_loft(role, rings, w)


func _ring(c: Vector3, ru: float, rv: float, u: Vector3, v: Vector3, seg: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in seg:
		out.append(c + u * cos(TAU * k / seg) * ru + v * sin(TAU * k / seg) * rv)
	return out


# ------------------------------------------------------------------ body
func _w_spine(p: Vector3) -> Array:
	for i in range(1, _spine.size()):
		if p.z < _spine[i][1]:
			return [_spine[i - 1][0], _spine[i][0], clampf(inverse_lerp(_spine[i - 1][1], _spine[i][1], p.z), 0.0, 1.0)]
	return [_spine[-1][0], _spine[-1][0], 0.0]


## Half width / half depth of the torso at height z.
func _girth(z: float) -> Vector2:
	for i in range(1, _body.size()):
		if z < _body[i][0]:
			var k := smoothstep(0.0, 1.0, clampf(inverse_lerp(_body[i - 1][0], _body[i][0], z), 0.0, 1.0))
			return Vector2(lerpf(_body[i - 1][1], _body[i][1], k), lerpf(_body[i - 1][2], _body[i][2], k))
	return Vector2(_body[-1][1], _body[-1][2])


func _torso(role: String, z0: float, z1: float, extra: float, rows: int, soft := 0.5) -> void:
	var st := []
	for i in rows + 1:
		var z := lerpf(z0, z1, i / float(rows))
		var g := _girth(z)
		st.append([Vector3(0, -0.045, z), g.x + extra, g.y + extra])
	_tube(role, st, Vector3.RIGHT, Vector3(0, 1, 0), _w_spine, 18, soft, soft)


## Flat puffy patch on the chest / belly.
func _patch(role: String, x: float, z: float, rx: float, rz: float, thick := 0.014, sink := 0.0) -> void:
	_ball(role, Vector3(x, 0, z), Vector3(rx, thick, rz), _w_spine, 14, Basis.IDENTITY, func(p: Vector3) -> Vector3:
		var gg := _girth(p.z)
		var k := clampf(p.x / gg.x, -0.95, 0.95)
		return Vector3(p.x, -0.045 - gg.y * sqrt(1.0 - k * k) + p.y + sink - 0.007, p.z))


func _arm(s: float, sleeve: String) -> void:
	var side := ".L" if s > 0.0 else ".R"
	var sh: Vector3 = _at["UpperArm" + side]
	var el: Vector3 = _at["LowerArm" + side]
	var wr: Vector3 = _at["Wrist" + side]
	var ua: int = _bind["UpperArm" + side]
	var la: int = _bind["LowerArm" + side]
	var w := func(p: Vector3) -> Array: return [ua, la, smoothstep(-0.055, 0.055, (p.x - el.x) * s)]
	var line := func(k: float) -> Vector3: return sh.lerp(el, k) if k <= 1.0 else el.lerp(wr, k - 1.0)
	var run := func(role: String, k0: float, k1: float, r0: float, r1: float, rows: int) -> void:
		var st := []
		for i in rows + 1:
			var t := i / float(rows)
			var r := lerpf(r0, r1, t)
			st.append([line.call(lerpf(k0, k1, t)), r, r])
		_tube(role, st, Vector3(0, 1, 0), Vector3.BACK, w, 10, 1.0, 0.5)
	if sleeve != "long":
		run.call("skin", 0.16, 1.95, 0.050, 0.040, 8)
	match sleeve:
		"long":
			run.call("shirt", 0.14, 1.86, 0.060, 0.052, 8)
			run.call("second" if _cuffs else "shirt", 1.78, 1.9, 0.055, 0.055, 2)
		"short":
			run.call("shirt", 0.14, 0.80, 0.060, 0.063, 4)
	# mitten hand with a thumb
	var hand := _rigid("Wrist" + side)
	_ball("skin", wr + Vector3(s * 0.062, 0.0, 0.0), Vector3(0.068, 0.048, 0.036), hand, 12)
	_ball("skin", wr + Vector3(s * 0.045, -0.046, -0.002), Vector3(0.036, 0.020, 0.019), hand, 8, Basis(Vector3.BACK, -s * 0.7))


func _leg(s: float, kind: String) -> void:
	var side := ".L" if s > 0.0 else ".R"
	var hip: Vector3 = _at["UpperLeg" + side]
	var kn: Vector3 = _at["LowerLeg" + side]
	var ft: Vector3 = _at["Foot" + side]
	var ul: int = _bind["UpperLeg" + side]
	var ll: int = _bind["LowerLeg" + side]
	var w := func(p: Vector3) -> Array: return [ul, ll, smoothstep(0.07, -0.07, p.z - kn.z)]
	var ankle := Vector3(ft.x, ft.y, 0.10)
	var line := func(z: float) -> Vector3:
		var q := hip.lerp(kn, inverse_lerp(hip.z, kn.z, z)) if z > kn.z else kn.lerp(ankle, inverse_lerp(kn.z, 0.10, z))
		return Vector3(q.x * lerpf(1.0, 0.78, smoothstep(kn.z, hip.z, z)), q.y, z)
	var run := func(role: String, z0: float, z1: float, r0: float, r1: float, rows: int) -> void:
		var st := []
		for i in rows + 1:
			var t := i / float(rows)
			var r := lerpf(r0, r1, t)
			st.append([line.call(lerpf(z0, z1, t)), r, r])
		_tube(role, st, Vector3.RIGHT, Vector3(0, 1, 0), w, 12)
	match kind:
		"long":
			run.call("legs", hip.z - 0.03, 0.12, 0.084, 0.068, 9)
		"shorts":
			run.call("skin", hip.z - 0.08, 0.10, 0.066, 0.050, 10)
			run.call("legs", hip.z - 0.03, kn.z + 0.10, 0.092, 0.090, 4)
		"skirt":
			run.call("skin", hip.z - 0.08, 0.10, 0.062, 0.046, 10)
		"boots":
			run.call("legs", hip.z - 0.03, 0.30, 0.084, 0.062, 8)
			run.call("shoes", 0.34, 0.10, 0.072, 0.066, 4)
	# rounded shoe with a light sole
	var foot := _rigid("Foot" + side)
	var c := Vector3(ft.x, ft.y - 0.050, 0.052)
	_ball("shoes", c, Vector3(0.070, 0.135, 0.068), foot, 14, Basis.IDENTITY, func(p: Vector3) -> Vector3: return Vector3(p.x, p.y, maxf(p.z, 0.004)))
	_ball("sole", c, Vector3(0.076, 0.142, 0.060), foot, 14, Basis.IDENTITY, func(p: Vector3) -> Vector3: return Vector3(p.x, p.y, clampf(p.z, 0.0, 0.026)))


func _skirt(role: String, top: float, hem: float, flare: float) -> void:
	var hips: int = _bind["Hips"]
	var legs := [_bind["UpperLeg.L"], _bind["UpperLeg.R"]]
	var w := func(p: Vector3) -> Array:
		return [hips, legs[0] if p.x > 0.0 else legs[1], smoothstep(top - 0.12, hem, p.z) * 0.75 * smoothstep(0.0, 0.09, absf(p.x))]
	var st := []
	for i in 8:
		var t := i / 7.0
		var g := _girth(maxf(lerpf(top, hem, t), _body[0][0]))
		st.append([Vector3(0, -0.05, lerpf(top, hem, t)), g.x + 0.008 + flare * t, g.y + 0.012 + flare * t])
	_tube(role, st, Vector3.RIGHT, Vector3.UP, w, 20, 0.2, 0.08)


# ------------------------------------------------------------------ head
## Point on the front of the head at (x, dz), and a basis lying on the surface.
func _face(x: float, dz: float) -> Transform3D:
	var k := 1.0 - pow(x / HEAD_R.x, 2.0) - pow(dz / HEAD_R.z, 2.0)
	var p := Vector3(x, -HEAD_R.y * sqrt(maxf(k, 0.0)), dz)
	var n := (p / (HEAD_R * HEAD_R)).normalized()
	var rx := Vector3.BACK.cross(n).normalized() * -1.0
	return Transform3D(Basis(rx, -n, rx.cross(-n)), HEAD_C + p)


func _spot(role: String, x: float, dz: float, r: Vector3, lift := 0.0, seg := 10) -> void:
	var t := _face(x, dz)
	_ball(role, t.origin - t.basis.y * lift, r, _rigid("Head"), seg, t.basis)


## Curved stroke on the face (bow < 0 = smile), a thin tube with round ends.
func _stroke(role: String, x: float, dz: float, half: float, bow: float, r: float, slope := 0.0) -> void:
	var st := []
	for i in 7:
		var k := lerpf(-1.0, 1.0, i / 6.0)
		var t := _face(x + k * half, dz + (1.0 - k * k) * bow + k * slope)
		var q := r * lerpf(1.0, 0.7, k * k)
		st.append([t.origin - t.basis.y * 0.001, q, q])
	_tube(role, st, Vector3(0, 1, 0), Vector3.BACK, _rigid("Head"), 6, 1.0, 1.0)


func _head(hair: String, grim: bool) -> void:
	var w := _rigid("Head")
	var neck: int = _bind["Neck"]
	var chest: int = _bind["Chest"]
	_tube("skin", [[Vector3(0, -0.043, 1.42), 0.058, 0.055], [Vector3(0, -0.043, 1.50), 0.050, 0.048], [Vector3(0, -0.045, 1.62), 0.050, 0.048]],
		Vector3.RIGHT, Vector3.UP, func(p: Vector3) -> Array: return [chest, neck, smoothstep(1.44, 1.54, p.z)], 12)
	_ball("skin", HEAD_C, HEAD_R, w, 22)
	for s: float in [-1.0, 1.0]:
		_ball("skin", HEAD_C + Vector3(s * 0.128, 0.008, -0.012), Vector3(0.018, 0.022, 0.030), w, 10)
		_spot("dark", s * 0.047, -0.002, Vector3(0.0175, 0.007, 0.0245), 0.0, 14)
		_spot("white", s * 0.047 + 0.0055, 0.008, Vector3(0.0062, 0.003, 0.0072), 0.006, 8)
		_spot("white", s * 0.047 - 0.005, -0.010, Vector3(0.0032, 0.002, 0.0036), 0.006, 6)
		if grim:
			_stroke("brow", s * 0.047, 0.034, 0.024, 0.001, 0.0065, s * 0.011)
		else:
			_stroke("brow", s * 0.049, 0.040, 0.018, 0.007, 0.0042)
			_spot("blush", s * 0.078, -0.038, Vector3(0.019, 0.0035, 0.012))
	_spot("nose", 0.0, -0.024, Vector3(0.0135, 0.012, 0.0115))
	if grim:
		for s: float in [-1.0, 1.0]:
			_spot("hair", s * 0.022, -0.046, Vector3(0.027, 0.014, 0.012), 0.002)
		_stroke("mouth", 0.0, -0.072, 0.018, 0.007, 0.0042)
	else:
		_stroke("mouth", 0.0, -0.050, 0.030, -0.015, 0.0045)
	_hair(hair)


## Thick hair shell: full at the back, drawn into the head where the face is.
func _cap(low: float, front: float, puff: float, widen := 0.0) -> void:
	var c := HEAD_C + Vector3(0, 0.010, 0.010)
	_ball("hair", c, HEAD_R * puff, _rigid("Head"), 26, Basis.IDENTITY, func(p: Vector3) -> Vector3:
		var d := p - HEAD_C
		var a := clampf((-d.y / HEAD_R.y + 0.12) / 0.45, 0.0, 1.0)  # 0 = back and sides, 1 = face
		var edge := lerpf(low, front + 0.25 * absf(d.x) * 0.3, a)
		var keep := smoothstep(edge - 0.012, edge + 0.010, d.z)
		var side := clampf(-d.z / HEAD_R.z, 0.0, 1.0) * widen
		return HEAD_C + d * lerpf(0.80, 1.0 + side, keep))


func _lock(dir: Vector3, r: Vector3, turn := 0.0, seg := 11) -> void:
	_ball("hair", HEAD_C + dir, r, _rigid("Head"), seg, Basis(Vector3.BACK, turn))


func _hair(style: String) -> void:
	var w := _rigid("Head")
	match style:
		"parted":
			_cap(-0.078, 0.062, 1.10)
			_lock(Vector3(0.030, -0.092, 0.092), Vector3(0.078, 0.036, 0.030), 0.30)
			_lock(Vector3(-0.060, -0.082, 0.090), Vector3(0.046, 0.032, 0.026), -0.45)
		"bob":
			_cap(-0.115, 0.060, 1.13, 0.16)
			for x: float in [-0.066, -0.022, 0.022, 0.066]:
				_lock(Vector3(x, -0.100 + absf(x) * 0.35, 0.076), Vector3(0.030, 0.026, 0.034))
		"curly":
			_cap(-0.070, 0.066, 1.06)
			for i in 15:
				var a := i * 2.39996
				var h := 1.0 - i / 15.0 * 0.72
				var q := sqrt(1.0 - h * h)
				var d := Vector3(cos(a) * q * HEAD_R.x, sin(a) * q * HEAD_R.y, h * HEAD_R.z) * 1.03
				if d.y < -0.05 and d.z < 0.065:
					d.z = 0.072
				_lock(d, Vector3.ONE * 0.044, 0.0, 9)
		"bun":
			_cap(-0.085, 0.058, 1.09)
			_lock(Vector3(0, 0.030, 0.172), Vector3(0.060, 0.060, 0.054))
			_ball("second", HEAD_C + Vector3(0, 0.022, 0.132), Vector3(0.046, 0.046, 0.014), w, 14)
			_lock(Vector3(0.038, -0.092, 0.084), Vector3(0.058, 0.030, 0.028), 0.45)
			_lock(Vector3(-0.038, -0.092, 0.084), Vector3(0.058, 0.030, 0.028), -0.45)
		"tousled":
			_cap(-0.078, 0.064, 1.10)
			for q: Array in [[-0.07, -0.07, 0.10, -0.5], [-0.02, -0.088, 0.108, -0.2], [0.035, -0.086, 0.106, 0.3], [0.08, -0.06, 0.092, 0.6], [0.02, -0.01, 0.142, 0.2], [-0.045, 0.02, 0.136, -0.3]]:
				_lock(Vector3(q[0], q[1], q[2]), Vector3(0.034, 0.036, 0.042), q[3])
		"quiff":
			_cap(-0.070, 0.066, 1.07)
			for i in 4:
				_lock(Vector3(-0.054 + i * 0.036, -0.078 + 0.006 * absf(i - 1.5), 0.118 + 0.010 * sin(i * 1.1)), Vector3(0.034, 0.046, 0.040), 0.15)
		"mohawk":
			_cap(-0.070, 0.072, 1.03)
			for i in 7:
				var a := lerpf(-0.95, 1.75, i / 6.0)
				_ball("second", HEAD_C + Vector3(0, sin(a) * HEAD_R.y, cos(a) * HEAD_R.z) * 1.14, Vector3(0.026, 0.040, 0.044), w, 12)
		"straw_hat":
			_cap(-0.085, 0.036, 1.06)
			var tilt := Basis(Vector3.RIGHT, -0.10)
			_ball("straw", HEAD_C + Vector3(0, 0.004, 0.072), Vector3(0.222, 0.222, 0.014), w, 24, tilt)
			_ball("straw", HEAD_C + Vector3(0, 0.010, 0.100), Vector3(0.128, 0.126, 0.082), w, 20, tilt)
			_ball("second", HEAD_C + Vector3(0, 0.008, 0.090), Vector3(0.134, 0.132, 0.018), w, 20, tilt)
		"work_cap":
			_cap(-0.080, 0.048, 1.04)
			_ball("shirt", HEAD_C + Vector3(0, 0.008, 0.052), Vector3(0.142, 0.134, 0.100), w, 24, Basis.IDENTITY, func(p: Vector3) -> Vector3: return Vector3(p.x, p.y, maxf(p.z, HEAD_C.z + 0.050)))
			_ball("second", HEAD_C + Vector3(0, -0.120, 0.056), Vector3(0.098, 0.078, 0.010), w, 16, Basis(Vector3.RIGHT, 0.16))
			_ball("second", HEAD_C + Vector3(0, 0.008, 0.154), Vector3(0.016, 0.016, 0.010), w, 8)


# ------------------------------------------------------------------ outfits
func _build(sk: Skeleton3D, skin: Skin, outfit: String) -> Dictionary:
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		if n == "":
			n = sk.get_bone_name(skin.get_bind_bone(i))
		_bind[n] = i
		_at[n] = skin.get_bind_pose(i).affine_inverse().origin / UNIT
	var names := ["Hips", "Abdomen", "Torso", "Chest", "Neck"]
	for i in 4:
		_spine.append([_bind[names[i]], (_at[names[i]].z + _at[names[i + 1]].z) * 0.5])
	var hip: float = _at["UpperLeg.L"].z
	var sh: float = _at["UpperArm.L"].x
	var lady := sh < 0.14
	if lady:
		_body = [[hip - 0.12, 0.150, 0.118], [hip + 0.02, 0.160, 0.126], [hip + 0.17, 0.122, 0.102], [1.33, 0.138, 0.114], [1.41, 0.130, 0.094], [1.50, 0.062, 0.060]]
	else:
		_body = [[hip - 0.12, 0.160, 0.126], [hip + 0.05, 0.172, 0.140], [hip + 0.20, 0.172, 0.142], [1.32, 0.172, 0.132], [1.41, 0.160, 0.108], [1.50, 0.072, 0.064]]
	var waist := hip + (0.13 if lady else 0.06)
	var dress := outfit == "dress"
	var legs_kind: String = {"dress": "skirt", "beach": "shorts", "hoodie": "shorts", "punk": "boots"}.get(outfit, "long")
	var sleeve: String = {"suit": "long", "hoodie": "long", "catcher": "long", "beach": "none", "dress": "none", "punk": "none"}.get(outfit, "short")
	_cuffs = outfit in ["hoodie", "catcher"]
	_torso("shirt" if dress else "legs", hip - 0.07, waist, 0.0, 4, 0.7)
	_torso("shirt", waist - 0.03, 1.47, 0.006, 11, 0.35)
	for s: float in [-1.0, 1.0]:
		_arm(s, sleeve)
		_leg(s, legs_kind)
	match outfit:
		"suit":
			_patch("white", 0, 1.35, 0.052, 0.125, 0.012)
			_patch("second", 0, 1.34, 0.019, 0.100, 0.012, -0.010)
			_patch("second", 0, 1.435, 0.021, 0.018, 0.014, -0.012)
			for z: float in [1.17, 1.09]:
				_patch("white", 0.0, z, 0.011, 0.011, 0.010, -0.004)
			_torso("white", 1.465, 1.485, 0.012, 2)
		"casual":
			_torso("second", 1.20, 1.25, 0.011, 2, 0.15)
		"tshirt":
			_torso("second", 1.455, 1.475, 0.012, 2, 0.3)
			_torso("second", 1.20, 1.27, 0.010, 3, 0.15)
		"dress":
			_skirt("shirt", waist, 0.60, 0.10)
			_torso("second", waist - 0.012, waist + 0.022, 0.014, 2, 0.2)
			for z: float in [1.36, 1.30, 1.24]:
				_patch("white", 0, z, 0.011, 0.011, 0.010)
		"hoodie":
			_torso("second", waist - 0.03, waist + 0.005, 0.014, 2, 0.3)
			_ball("shirt", Vector3(0, 0.030, 1.475), Vector3(0.118, 0.072, 0.066), _w_spine, 16)
			_torso("shirt", 1.45, 1.475, 0.030, 2)
			_patch("second", 0, 1.10, 0.090, 0.055, 0.026)
			for s: float in [-1.0, 1.0]:
				_patch("white", s * 0.032, 1.385, 0.007, 0.050, 0.010, -0.006)
		"overalls":
			_torso("legs", hip - 0.04, hip + 0.18, 0.014, 5, 0.25)
			_patch("legs", 0, 1.24, 0.100, 0.110, 0.022)
			for s: float in [-1.0, 1.0]:
				_patch("legs", s * 0.082, 1.37, 0.022, 0.100, 0.016)
				_patch("gold", s * 0.078, 1.315, 0.014, 0.014, 0.012, -0.014)
		"beach":
			_torso("second", 1.14, 1.18, 0.011, 2, 0.15)
			_torso("second", 1.24, 1.28, 0.011, 2, 0.15)
		"punk":
			_torso("second", waist - 0.02, waist + 0.012, 0.014, 2, 0.2)
			_patch("gold", 0, waist - 0.004, 0.020, 0.018, 0.012, -0.014)
		"catcher":
			for z: float in [1.10, 1.26]:
				_torso("second", z, z + 0.045, 0.011, 2, 0.15)
			_torso("dark", waist - 0.025, waist + 0.010, 0.013, 2, 0.2)
			_patch("gold", 0, waist - 0.008, 0.022, 0.020, 0.012, -0.012)
	_head({"suit": "parted", "casual": "bob", "tshirt": "curly", "dress": "bun", "hoodie": "tousled", "overalls": "straw_hat",
		"beach": "quiff", "punk": "mohawk", "catcher": "work_cap"}[outfit], outfit == "catcher")
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_BONES] = _bones
	a[Mesh.ARRAY_WEIGHTS] = _weights
	a[Mesh.ARRAY_INDEX] = _idx
	# simplified index lists for the distance (the vertices stay the same)
	return {"arrays": a, "spans": _spans, "lods": MeshBaker.lod_table(a)}
