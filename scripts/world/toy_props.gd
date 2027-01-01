class_name ToyProps
## Rounded cartoon props and plants built in code. Every prop is one mesh with
## vertex colours and one shared material = one draw call each.

const LEAVES := [Color("7fcb84"), Color("f5a0ba"), Color("a3d86c")]
const BARK := Color("b5825f")
const POLE := Color("6fa8b5")
const LAMP := Color("fff0b8")
const WOOD := Color("e6ad7c")
const PETALS := [Color("ffffff"), Color("ffd95a"), Color("ff97b6"), Color("bda4ff")]
const KINDS := ["tree", "pine", "bush", "bench", "lamp", "streetlight", "hydrant", "trashcan"]

static var _meshes := {}
static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = Cartoon.palette_mat(Color.WHITE)
		_mat.vertex_color_is_srgb = false
	return _mat


static func make(type: String, variant: int) -> Node3D:
	if type == "traffic_light":
		return ShopFront.crossing_pole()
	if type not in KINDS:
		return null
	var v := variant % 4 if type in ["tree", "pine", "bush"] else 0
	var k := "%s%d" % [type, v]
	if not _meshes.has(k):
		_meshes[k] = _build(type, v)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[k]
	mi.material_override = material()
	var n := Node3D.new()
	n.add_child(mi)
	return n


static func _build(type: String, v: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = hash(type) + v * 31
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf: Color = LEAVES[v % 3]
	match type:
		"tree":
			_cone(st, Vector3.ZERO, 0.28, 0.16, 2.9, BARK, 10)
			_ball(st, Vector3(0, 4.0, 0), 1.55, leaf, r)
			for i in 7:
				var a := TAU * i / 7.0 + r.randf()
				_ball(st, Vector3(cos(a) * 1.15, r.randf_range(3.1, 4.7), sin(a) * 1.15), r.randf_range(0.75, 1.1), leaf * r.randf_range(0.95, 1.05), r)
		"pine":
			_cone(st, Vector3.ZERO, 0.24, 0.16, 1.6, BARK, 10)
			for i in 4:
				_cone(st, Vector3(0, 1.1 + i * 1.05, 0), 1.75 - i * 0.37, 0.06, 1.8, Color("74c09a") * (0.94 + i * 0.05), 18)
		"bush":
			for i in 5:
				_ball(st, Vector3(r.randf_range(-0.45, 0.45), r.randf_range(0.22, 0.45), r.randf_range(-0.45, 0.45)), r.randf_range(0.34, 0.46), LEAVES[v % 3], r)
		"lamp", "streetlight":
			var h := 3.3 if type == "lamp" else 4.4
			_cone(st, Vector3.ZERO, 0.2, 0.13, 0.35, POLE, 12)
			_cone(st, Vector3(0, 0.35, 0), 0.07, 0.055, h - 0.35, POLE, 10)
			_cone(st, Vector3(0, h, 0), 0.1, 0.17, 0.1, POLE, 12)
			_ball(st, Vector3(0, h + 0.3, 0), 0.26, LAMP, null)
			_cone(st, Vector3(0, h + 0.47, 0), 0.24, 0.03, 0.17, POLE, 12)
		"bench":
			for i in 3:
				_box(st, Vector3(0, 0.45, -0.17 + i * 0.17), Vector3(1.7, 0.07, 0.14), WOOD)
			for i in 2:
				_box(st, Vector3(0, 0.68 + i * 0.2, -0.3), Vector3(1.7, 0.15, 0.07), WOOD)
			for x: float in [-0.68, 0.68]:
				_box(st, Vector3(x, 0.21, 0), Vector3(0.1, 0.42, 0.42), POLE)
				_box(st, Vector3(x, 0.68, -0.35), Vector3(0.08, 0.6, 0.05), POLE)
		"hydrant":
			var red := Color("f47c7c")
			_cone(st, Vector3.ZERO, 0.19, 0.19, 0.08, red, 14)
			_cone(st, Vector3(0, 0.08, 0), 0.14, 0.13, 0.45, red, 14)
			_cone(st, Vector3(0, 0.53, 0), 0.17, 0.17, 0.05, red, 14)
			_ball(st, Vector3(0, 0.58, 0), 0.13, red, null)
			_ball(st, Vector3(0, 0.72, 0), 0.04, LAMP, null)
			for d: Vector3 in [Vector3(0.15, 0.38, 0), Vector3(-0.15, 0.38, 0), Vector3(0, 0.34, 0.15)]:
				_ball(st, d, 0.065, LAMP, null)
		"trashcan":
			var c := Color("86c5a4")
			_cone(st, Vector3.ZERO, 0.22, 0.28, 0.75, c, 16)
			_cone(st, Vector3(0, 0.75, 0), 0.31, 0.31, 0.06, c * 0.9, 16)
			_cone(st, Vector3(0, 0.81, 0), 0.28, 0.1, 0.12, c * 0.9, 16)
			_ball(st, Vector3(0, 0.95, 0), 0.05, LAMP, null)
	st.index()
	st.generate_normals()
	var arr := st.commit_to_arrays()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], MeshBaker.lod_table(arr))
	return mesh


## Lumpy ball (smooth and plain when r == null).
static func _ball(st: SurfaceTool, c: Vector3, rad: float, col: Color, r: RandomNumberGenerator, seg := 14, rings := 9) -> void:
	var n := FastNoiseLite.new()
	n.seed = r.randi() if r else 0
	n.frequency = 1.3
	var amp := 0.2 if r else 0.0
	var p := PackedVector3Array()
	for j in rings + 1:
		for i in seg:
			var th := PI * j / rings
			var ph := TAU * i / seg
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			if j == 0 or j == rings:
				d = Vector3(0, 1 if j == 0 else -1, 0)
			p.append(c + d * rad * (1.0 + n.get_noise_3dv(d * 1.6) * amp))
	st.set_color(col.srgb_to_linear())
	for j in rings:
		for i in seg:
			var i1 := (i + 1) % seg
			var a := p[j * seg + i]
			var b := p[j * seg + i1]
			var e := p[(j + 1) * seg + i1]
			var f := p[(j + 1) * seg + i]
			if j > 0:
				for q: Vector3 in [a, e, b]: st.add_vertex(q)
			if j < rings - 1:
				for q: Vector3 in [a, f, e]: st.add_vertex(q)


## Truncated cone from `at` upwards (bottom radius r0, top radius r1), with caps.
static func _cone(st: SurfaceTool, at: Vector3, r0: float, r1: float, h: float, col: Color, seg: int) -> void:
	st.set_color(col.srgb_to_linear())
	var top := at + Vector3(0, h, 0)
	for i in seg:
		var d0 := Vector3(cos(TAU * i / seg), 0, sin(TAU * i / seg))
		var d1 := Vector3(cos(TAU * (i + 1) / seg), 0, sin(TAU * (i + 1) / seg))
		var a := at + d0 * r0
		var b := at + d1 * r0
		var c := top + d0 * r1
		var d := top + d1 * r1
		for q: Vector3 in [a, b, d, a, d, c, a, at, b, c, d, top]:
			st.add_vertex(q)


static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	st.set_color(col.srgb_to_linear())
	var bm := BoxMesh.new()
	bm.size = s
	var f := bm.get_faces()
	for i in range(0, f.size(), 3):
		# separate smoothing per face keeps the edges crisp
		st.set_smooth_group(-1)
		for k in 3:
			st.add_vertex(c + f[i + k])
	st.set_smooth_group(0)


## Rounded rectangle plate, front at z = depth, back at z = 0.
static func rounded_slab(size: Vector2, depth: float, radius: float) -> ArrayMesh:
	var rim: Array[Vector2] = []
	var h := size * 0.5 - Vector2(radius, radius)
	for c in 4:
		var mid := Vector2(h.x if c in [0, 3] else -h.x, h.y if c < 2 else -h.y)
		for k in 7:
			rim.append(mid + Vector2.from_angle(PI / 2 * (c + k / 6.0)) * radius)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var n := Vector3(a.x + b.x, a.y + b.y, 0).normalized()
		st.set_normal(Vector3.BACK)
		for q: Vector3 in [Vector3(0, 0, depth), Vector3(b.x, b.y, depth), Vector3(a.x, a.y, depth)]:
			st.add_vertex(q)
		st.set_normal(n)
		for q: Vector3 in [Vector3(a.x, a.y, depth), Vector3(b.x, b.y, depth), Vector3(b.x, b.y, 0),
				Vector3(a.x, a.y, depth), Vector3(b.x, b.y, 0), Vector3(a.x, a.y, 0)]:
			st.add_vertex(q)
	st.index()  # indexed like the built-in meshes, so that SurfaceTool can merge them
	return st.commit()


# ------------------------------------------------------------------ flowers
const CHUNK := 8  ## cells per side

## Flowers and grass tufts on the lawns, one MultiMesh per chunk so that only
## the nearby ones are drawn.
static func plant_meadow(world: Node3D, layout: CityLayout) -> void:
	var G := CityLayout.G
	var q := GameState.quality
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var flower := _flower_mesh()
	var tuft := _tuft_mesh()
	var chunks := {}
	for y in range(CityLayout.LO, CityLayout.HI):
		for x in range(CityLayout.LO, CityLayout.HI):
			var k := layout.kind(Vector2i(x, y))
			if not k in [G.GRASS, G.GRASS2, G.FLOWERS, G.YARD]:
				continue
			var key := Vector2i(floori(float(x) / CHUNK), floori(float(y) / CHUNK))
			if not chunks.has(key):
				chunks[key] = [[], []]
			var flowers := 12 if k == G.FLOWERS else (0 if k == G.YARD else 2)
			for i in flowers:
				chunks[key][0].append(_spot(r, x, y))
			for i in [2, 4, 6, 8][q]:
				chunks[key][1].append(_spot(r, x, y))
	for key in chunks:
		for kind in 2:
			var spots: Array = chunks[key][kind]
			if spots.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = flower if kind == 0 else tuft
			mm.instance_count = spots.size()
			var mid := Vector3((key.x + 0.5) * CHUNK * 3.0, 0, (key.y + 0.5) * CHUNK * 3.0)
			for i in spots.size():
				var t: Transform3D = spots[i]
				t.origin -= mid
				mm.set_instance_transform(i, t)
				var c: Color = PETALS[r.randi() % 4] if kind == 0 else Color("8fd070") * r.randf_range(0.92, 1.05)
				mm.set_instance_color(i, c.srgb_to_linear())
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = mid
			mi.material_override = material()
			mi.visibility_range_end = [26.0, 32.0, 42.0, 55.0][q]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(mi)


static func _spot(r: RandomNumberGenerator, x: int, y: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.15)),
		Vector3((x + r.randf_range(0.06, 0.94)) * 3.0, 0, (y + r.randf_range(0.06, 0.94)) * 3.0))


static func _flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 5 if GameState.mobile else 6  # thousands of them: every triangle counts
	var rings := 2 if GameState.mobile else 4
	_cone(st, Vector3.ZERO, 0.006, 0.005, 0.11, Color("6fb35c"), 3)
	for i in 5:
		var a := TAU * i / 5.0
		_ball(st, Vector3(cos(a) * 0.026, 0.115, sin(a) * 0.026), 0.018, Color.WHITE, null, seg, rings)
	_ball(st, Vector3(0, 0.122, 0), 0.014, Color("ffe9a0"), null, seg, rings)
	st.index()
	st.generate_normals()
	return st.commit()


static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := TAU * i / 5.0
		var base := Vector3(cos(a), 0, sin(a)) * 0.022
		var tip := base * 3.0 + Vector3(0, 0.05 + 0.02 * (i % 2), 0)
		st.set_color(Color.WHITE)
		for k in 3:
			var d0 := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0)) * 0.012
			var d1 := Vector3(cos(TAU * (k + 1) / 3.0), 0, sin(TAU * (k + 1) / 3.0)) * 0.012
			for q: Vector3 in [base + d0, base + d1, tip]:
				st.add_vertex(q)
	st.index()
	st.generate_normals()
	return st.commit()
