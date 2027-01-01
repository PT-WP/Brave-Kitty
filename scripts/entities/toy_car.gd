class_name ToyCar
extends Node3D
## Chubby toy cars built from rounded boxes. Faces -Z, wheels on y = 0.
## Body and wheel meshes are shared by all cars of the same look.

enum Kind { SEDAN, BUBBLE, SUV, TAXI, SPORT, POLICE }

const WHEEL_R := 0.34
const GLASS := Color("7fb4dd")
const TYRE := Color("4a4660")
const HUB := Color("f4eef4")
const CHROME := Color("e6e3f0")
const LAMP := Color("fff3c4")
const TAIL := Color("f2606c")
const PAINTS := [Color("f78fa0"), Color("7fc8ec"), Color("93d6a4"), Color("ffab7a"), Color("b9a2ec"), Color("fff3e6"), Color("ffd98a"), Color("7fd3c8")]
## kind -> body radii, body y, cabin centre, cabin radii, taper of the cabin, squareness (1 = ball)
const SHAPES := {
	Kind.SEDAN: [Vector3(0.87, 0.34, 1.97), 0.60, Vector3(0, 1.00, 0.14), Vector3(0.75, 0.40, 1.10), 0.24, 0.48],
	Kind.BUBBLE: [Vector3(0.85, 0.37, 1.72), 0.62, Vector3(0, 1.04, 0.10), Vector3(0.75, 0.48, 1.12), 0.20, 0.70],
	Kind.SUV: [Vector3(0.89, 0.42, 1.93), 0.70, Vector3(0, 1.24, 0.24), Vector3(0.79, 0.46, 1.42), 0.13, 0.42],
	Kind.SPORT: [Vector3(0.89, 0.28, 2.00), 0.52, Vector3(0, 0.82, 0.24), Vector3(0.70, 0.32, 0.95), 0.30, 0.55],
}

var wheels: Array[Node3D] = []


static func create(index: int) -> ToyCar:
	var kind: Kind = (index % 6) as Kind
	# two paints per kind: enough variety, and equal cars are drawn together
	var paint: Color = PAINTS[([0, 1, 2, 0, 3, 0][kind] * 2 + (index / 6) % 2) % PAINTS.size()]
	if kind == Kind.TAXI:
		paint = Color("ffcf4d")
	elif kind == Kind.POLICE:
		paint = Color("fbfaff")
	var car := ToyCar.new()
	car.add_child(MeshBaker.shared("toycar_%d_%s" % [kind, paint.to_html()], func(n: Node3D) -> void: _build(n, kind, paint)))
	var axle: float = _shape(kind)[0].z * 0.64
	for z: float in [-axle, axle]:
		for s: float in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(s * 0.78, WHEEL_R, z)
			var wm := MeshBaker.shared("toywheel", _build_wheel)
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # inside the car's shadow
			if GameState.mobile:
				wm.visibility_range_end = 70.0
			w.add_child(wm)
			car.add_child(w)
			car.wheels.append(w)
	return car


static func _shape(kind: Kind) -> Array:
	return SHAPES.get(kind, SHAPES[Kind.SEDAN])


## Rounded box: `e` from 1 (ellipsoid) down to ~0.3 (box with soft edges);
## `taper` narrows it towards the top.
static func rounded(r: Vector3, e: float, taper := 0.0, seg := 28, rows := 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows + 1:
		var th := PI * j / rows
		var sy := signf(cos(th)) * pow(absf(cos(th)), e)
		var ring := pow(maxf(sin(th), 0.0), e)
		var k := 1.0 - taper * (sy * 0.5 + 0.5)
		for i in seg:
			var ph := TAU * i / seg
			st.add_vertex(Vector3(r.x * k * ring * signf(cos(ph)) * pow(absf(cos(ph)), e), r.y * sy,
				r.z * k * ring * signf(sin(ph)) * pow(absf(sin(ph)), e)))
	for j in rows:
		for i in seg:
			var a := j * seg + i
			var b := j * seg + (i + 1) % seg
			for q: int in [a, a + seg, b, b, a + seg, b + seg]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


static func _box(n: Node3D, c: Vector3, r: Vector3, col: Color, e := 0.5, taper := 0.0, seg := 12, rows := 6) -> MeshInstance3D:
	return Models.part(n, rounded(r, e, taper, seg, rows), c, ToyCat.mat(col))


static func _rod(n: Node3D, a: Vector3, b: Vector3, rad: float, col: Color) -> void:
	var cm := CapsuleMesh.new()
	cm.radius = rad
	cm.height = a.distance_to(b) + rad * 2.0
	cm.radial_segments = 8
	cm.rings = 2
	var mi := Models.part(n, cm, (a + b) * 0.5, ToyCat.mat(col))
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


static func _build(n: Node3D, kind: Kind, paint: Color) -> void:
	var d := _shape(kind)
	var br: Vector3 = d[0]
	var by: float = d[1]
	var cc: Vector3 = d[2]
	var cr: Vector3 = d[3]
	var taper: float = d[4]
	var e: float = d[5]
	_box(n, Vector3(0, by, 0), br, paint, e * 0.85, 0.06, 28, 12)
	_box(n, cc, cr, GLASS, e, taper, 24, 8)
	# roof and pillars
	var top := 1.0 - taper
	var roof_y := cc.y + cr.y * 0.90
	_box(n, Vector3(0, roof_y, cc.z), Vector3(cr.x * top * 1.03, cr.y * 0.20, cr.z * top * 0.97), paint, e, 0.1, 20, 6)
	for s: float in [-1.0, 1.0]:
		for f: float in [-0.72, 0.06, 0.76]:
			# follow the rounded outline of the cabin
			var out := pow(1.0 - pow(absf(f), 2.0 / e), e * 0.5) * 0.97
			_rod(n, Vector3(s * cr.x * out, cc.y - cr.y * 0.15, cc.z + cr.z * f), Vector3(s * cr.x * top * out, roof_y, cc.z + cr.z * top * f), 0.050, paint)
		# wheel arches
		for z: float in [-br.z * 0.64, br.z * 0.64]:
			_box(n, Vector3(s * (br.x - 0.055), WHEEL_R + 0.13, z), Vector3(0.075, 0.38, 0.43), paint.darkened(0.12), 0.95, 0.0, 16, 6)
		# lights, mirrors, door handles
		var nose := br.z - 0.07
		_box(n, Vector3(s * br.x * 0.66, by + br.y * 0.22, -nose), Vector3(0.155, 0.155, 0.10), CHROME, 1.0)
		_box(n, Vector3(s * br.x * 0.66, by + br.y * 0.22, -nose - 0.035), Vector3(0.118, 0.118, 0.09), LAMP, 1.0)
		_box(n, Vector3(s * br.x * 0.68, by + br.y * 0.25, nose), Vector3(0.155, 0.085, 0.09), TAIL, 0.8)
		_box(n, Vector3(s * (br.x + 0.08), cc.y - cr.y * 0.10, cc.z - cr.z * 0.66), Vector3(0.095, 0.075, 0.06), paint, 0.8, 0.0, 12, 6)
		_box(n, Vector3(s * (br.x - 0.005), by + br.y * 0.50, cc.z + 0.20), Vector3(0.022, 0.022, 0.085), CHROME, 0.8, 0.0, 8, 5)
	for z: float in [-1.0, 1.0]:
		var bump := Vector3(br.x * 0.74, by - br.y * 0.60, z * (br.z - 0.03))
		_rod(n, bump, bump * Vector3(-1, 1, 1), 0.095, CHROME)
		_box(n, Vector3(0, by - br.y * 0.58, z * (br.z + 0.065)), Vector3(0.20, 0.06, 0.02), Color.WHITE, 0.4, 0.0, 12, 6)
	_box(n, Vector3(0, by + br.y * 0.02, -br.z + 0.01), Vector3(0.25, 0.055, 0.045), TYRE, 0.7)  # grille
	match kind:
		Kind.TAXI:
			_box(n, Vector3(0, roof_y + 0.17, cc.z - 0.1), Vector3(0.26, 0.10, 0.11), Color("fff8e6"), 0.6)
			for s: float in [-1.0, 1.0]:
				for i in 8:
					_box(n, Vector3(s * (br.x - 0.012), by + br.y * (0.10 if i % 2 else 0.28), -0.52 + i * 0.15), Vector3(0.018, 0.034, 0.072), TYRE, 0.35, 0.0, 8, 4)
		Kind.POLICE:
			_box(n, Vector3(0, by - 0.02, 0.06), Vector3(br.x + 0.012, br.y * 0.52, 0.72), Color("5b8fe0"), 0.35, 0.0, 24, 8)
			_box(n, Vector3(0, roof_y + 0.10, cc.z - 0.1), Vector3(0.44, 0.045, 0.12), CHROME, 0.5)
			_box(n, Vector3(-0.23, roof_y + 0.17, cc.z - 0.1), Vector3(0.18, 0.085, 0.10), Color("5b9bff"), 0.8)
			_box(n, Vector3(0.23, roof_y + 0.17, cc.z - 0.1), Vector3(0.18, 0.085, 0.10), TAIL, 0.8)
		Kind.SPORT:
			_box(n, Vector3(0, by + br.y + 0.20, br.z - 0.28), Vector3(0.80, 0.035, 0.16), paint.darkened(0.1), 0.5)
			for s: float in [-1.0, 1.0]:
				_rod(n, Vector3(s * 0.5, by + br.y * 0.7, br.z - 0.30), Vector3(s * 0.5, by + br.y + 0.19, br.z - 0.26), 0.035, paint.darkened(0.1))
		Kind.SUV:
			for s: float in [-1.0, 1.0]:
				_rod(n, Vector3(s * 0.52, roof_y + 0.13, cc.z - 0.75), Vector3(s * 0.52, roof_y + 0.13, cc.z + 0.75), 0.032, CHROME)


static func _build_wheel(n: Node3D) -> void:
	var tyre := TorusMesh.new()
	tyre.inner_radius = 0.10
	tyre.outer_radius = WHEEL_R
	tyre.rings = 18
	tyre.ring_segments = 8
	Models.part(n, tyre, Vector3.ZERO, ToyCat.mat(TYRE), Vector3(1, 1.15, 1)).rotation.z = PI / 2
	_box(n, Vector3.ZERO, Vector3(0.125, 0.19, 0.19), HUB, 0.9, 0.0, 14, 6)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			var a := TAU * i / 5.0
			_box(n, Vector3(s * 0.108, cos(a) * 0.105, sin(a) * 0.105), Vector3(0.016, 0.026, 0.026), TYRE, 1.0, 0.0, 6, 3)
