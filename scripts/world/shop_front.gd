class_name ShopFront
## Toy shop fronts: puffy striped awning, inflated sign board and a little
## figure with a face sitting on it. Everything of one shop is one shared mesh
## (one draw call) plus a quad with the name. Local axes: x along the facade,
## z out of the wall, origin on the pavement in the middle of the shop.

const CREAM := Color("fffaf0")
const DARK := Color("322a42")
const BOARD := Vector2(4.0, 1.3)
const BOARD_Y := 4.22
const LABEL := Vector2(2.55, 0.84)  ## the name has to fit in here
const LABEL_X := -0.5
## Shop (German name or brand) -> [label texture, main colour, figure]
const SHOPS := {
	"Bäckerei": ["baeckerei", Color("e0913c"), "croissant"],
	"Café Luna": ["cafe_luna", Color("a9745a"), "cup"],
	"Kiosk": ["kiosk", Color("45b0a8"), "lollipop"],
	"Pizzeria Roma": ["pizzeria_roma", Color("e5604e"), "pizza"],
	"Apotheke": ["apotheke", Color("57b877"), "pill"],
	"Blumen": ["blumen", Color("ee7fa6"), "flower"],
	"Döner": ["doener", Color("d9803a"), "kebab"],
	"Friseur": ["friseur", Color("8f7fd6"), "comb"],
	"Supermarkt": ["supermarkt", Color("6bb84f"), "apple"],
	"Eis": ["eis", Color("62b6ea"), "ice"],
	"Buchladen": ["buchladen", Color("b0664f"), "book"],
	"Sushi": ["sushi", Color("e8707a"), "sushi"],
	"Bar 24": ["bar_24", Color("7a62c9"), "glass"],
	"datareverse": ["", Color("0062d9"), "drive"],
	"tstreppenlifte": ["", Color("1738b1"), "chair"],
}

static var _label_mats := {}


## Awning colour (sRGB) of a shop.
static func awning_color(shop: String) -> Color:
	return BuildingGen.BRAND_AWNING.get(shop, SHOPS[shop][1])


static func build(shop: String, width: float) -> Node3D:
	var root := Node3D.new()
	var mi := MeshBaker.shared("shop_%s_%d" % [shop, roundi(width * 10.0)], func(n: Node3D) -> void:
		_awning(n, width, awning_color(shop))
		_board(n, SHOPS[shop][1])
		var fig := Node3D.new()
		fig.position = Vector3(BOARD.x * 0.5 - 0.55, BOARD_Y + 0.5, 0.42)
		fig.scale = Vector3.ONE * 1.3
		n.add_child(fig)
		_figure(fig, SHOPS[shop][2]))
	var far := 60.0 if GameState.mobile else 110.0
	mi.visibility_range_end = far
	root.add_child(mi)
	var q := QuadMesh.new()
	var m := _label_material(shop)
	var tex := m.albedo_texture
	var s := minf(LABEL.x / tex.get_width(), LABEL.y / tex.get_height())
	q.size = Vector2(tex.get_width(), tex.get_height()) * s
	var label := MeshInstance3D.new()
	label.mesh = q
	label.material_override = m
	label.position = Vector3(LABEL_X, BOARD_Y, 0.50)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = far
	root.add_child(label)
	return root


static func _label_material(shop: String) -> StandardMaterial3D:
	var file: String = "res://assets/brand/%s_logo.png" % shop
	if SHOPS[shop][0] != "":
		var lang := "en" if TranslationServer.get_locale().begins_with("en") else "de"
		file = "res://assets/signs/%s_%s.png" % [SHOPS[shop][0], lang]
	if not _label_mats.has(file):
		var m := Cartoon.palette_mat(Color.WHITE, false)
		m.albedo_texture = load(file)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_label_mats[file] = m
	return _label_mats[file]


# ------------------------------------------------------------------ parts
static func _add(n: Node3D, mesh: Mesh, pos: Vector3, c: Color, size := Vector3.ONE, rot := Vector3.ZERO) -> void:
	Models.part(n, mesh, pos, ToyCat.mat(c), size).rotation = rot


static func _ball(n: Node3D, pos: Vector3, r: Vector3, c: Color, rot := Vector3.ZERO, seg := 14) -> void:
	ToyCat.blob(n, pos, r, c, seg).rotation = rot


static func _tube(n: Node3D, pos: Vector3, bottom: float, top: float, h: float, c: Color, rot := Vector3.ZERO) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = h
	m.radial_segments = 16
	m.rings = 1
	_add(n, m, pos, c, Vector3.ONE, rot)


## Inflated board (superellipsoid); `round` 1 = ellipse, towards 0 = square.
static func _pillow(n: Node3D, size: Vector3, pos: Vector3, c: Color, round := 0.35, rot := Vector3.ZERO, seg := 20) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 8
	for i in rings + 1:
		var t := PI * i / rings
		var ring := pow(maxf(sin(t), 0.0), 0.45) if i > 0 and i < rings else 0.0
		for j in seg:
			var a := TAU * (j + 0.5) / seg
			st.add_vertex(Vector3(_spow(cos(a), round) * ring * size.x, _spow(sin(a), round) * ring * size.y, cos(t) * size.z) * 0.5)
	for i in rings:
		for j in seg:
			var a := i * seg + j
			var b := i * seg + (j + 1) % seg
			for k: int in [a, b, a + seg, a + seg, b, b + seg]:
				st.add_index(k)
	st.generate_normals()
	_add(n, st.commit(), pos, c, Vector3.ONE, rot)


static func _spow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


static func _awning(n: Node3D, width: float, c: Color) -> void:
	var count := roundi((width - 0.6) / 0.56) | 1  # odd: same colour at both ends
	var step := (width - 0.6) / count
	var m := CapsuleMesh.new()
	m.radius = step * 0.54
	m.height = 1.6
	m.radial_segments = 12
	m.rings = 3
	for i in count:
		_add(n, m, Vector3((i - (count - 1) * 0.5) * step, 3.07, 0.78), c if i % 2 == 0 else CREAM, Vector3(1, 1, 0.55), Vector3(-1.24, 0, 0))


static func _board(n: Node3D, c: Color) -> void:
	_pillow(n, Vector3(BOARD.x, BOARD.y, 0.36), Vector3(0, BOARD_Y, 0.24), c, 0.35, Vector3.ZERO, 36)
	_pillow(n, Vector3(BOARD.x - 0.24, BOARD.y - 0.24, 0.36), Vector3(0, BOARD_Y, 0.30), CREAM, 0.35, Vector3.ZERO, 36)


static func _face(n: Node3D, o: Vector3, s: float) -> void:
	for k: float in [-1.0, 1.0]:
		_ball(n, o + Vector3(k * 0.12, 0, 0) * s, Vector3(0.038, 0.05, 0.02) * s, DARK, Vector3.ZERO, 10)
		_ball(n, o + Vector3(k * 0.12 + 0.012, 0.02, 0.018) * s, Vector3(0.013, 0.015, 0.008) * s, Color.WHITE, Vector3.ZERO, 6)
		_ball(n, o + Vector3(k * 0.21, -0.07, -0.01) * s, Vector3(0.045, 0.03, 0.015) * s, Color("ff9ea8"), Vector3.ZERO, 8)
	for i in 7:
		var a := lerpf(-1.0, 1.0, i / 6.0)
		_ball(n, o + Vector3(a * 0.07, -0.085 + a * a * 0.035, 0.005) * s, Vector3.ONE * 0.014 * s, DARK, Vector3.ZERO, 6)


## Little figures, about 0.8 m tall, centred on the origin, facing +z.
static func _figure(n: Node3D, kind: String) -> void:
	match kind:
		"croissant":
			for i in 7:
				var t := lerpf(-1.0, 1.0, i / 6.0)
				var r := lerpf(0.30, 0.11, absf(t))
				_ball(n, Vector3(sin(t * 1.15) * 0.46, cos(t * 1.15) * 0.5 - 0.42, 0), Vector3(0.15, r, r * 0.9), Color("f7c176") if i % 2 == 0 else Color("eaa24e"), Vector3(0, 0, -t * 1.15))
			_face(n, Vector3(0, 0.12, 0.27), 0.85)
		"cup":
			_tube(n, Vector3(0, -0.02, 0), 0.22, 0.32, 0.5, Color("fff4ea"))
			_ball(n, Vector3(0, -0.26, 0), Vector3(0.22, 0.07, 0.22), Color("fff4ea"))
			_tube(n, Vector3(0, 0.235, 0), 0.28, 0.28, 0.03, Color("8a5a44"))
			for i in 7:
				var a := lerpf(-1.3, 1.3, i / 6.0)
				_ball(n, Vector3(0.28 + cos(a) * 0.15, sin(a) * 0.15, 0), Vector3.ONE * 0.045, Color("fff4ea"), Vector3.ZERO, 8)
			for p: Vector3 in [Vector3(0, 0.3, 0), Vector3(0.1, 0.28, 0.08), Vector3(-0.1, 0.28, 0.06), Vector3(0, 0.4, 0)]:
				_ball(n, p, Vector3(0.11, 0.08, 0.11), Color.WHITE)
			_face(n, Vector3(0, 0.03, 0.28), 0.8)
		"lollipop":
			_tube(n, Vector3(0, -0.28, 0), 0.03, 0.03, 0.5, Color("fff4ea"))
			_ball(n, Vector3(0, 0.15, 0), Vector3(0.34, 0.34, 0.15), Color("ff8fb0"), Vector3.ZERO, 20)
			_ball(n, Vector3(0, 0.15, 0.03), Vector3(0.27, 0.27, 0.14), Color("ffd7e2"), Vector3.ZERO, 20)
			_face(n, Vector3(0, 0.18, 0.165), 0.85)
		"pizza":
			for i in 6:  # slice, tip down
				var k := i / 5.0
				_pillow(n, Vector3(lerpf(0.14, 0.66, k), 0.24, 0.16), Vector3(0, lerpf(-0.34, 0.2, k), 0), Color("ffd257"), 0.7, Vector3.ZERO, 12)
			_pillow(n, Vector3(0.86, 0.2, 0.24), Vector3(0, 0.33, 0), Color("dd9748"), 0.6)
			for p: Vector3 in [Vector3(-0.2, 0.2, 0.08), Vector3(0.21, 0.19, 0.08), Vector3(0.0, -0.24, 0.07)]:
				_ball(n, p, Vector3(0.075, 0.075, 0.03), Color("e5604e"), Vector3.ZERO, 10)
			_face(n, Vector3(0, 0.05, 0.09), 0.75)
		"pill":
			var axis := Vector3(sin(0.5), cos(0.5), 0)
			for s: float in [-1.0, 1.0]:
				var c := Color("57c584") if s > 0.0 else Color("ffffff")
				_ball(n, axis * 0.24 * s, Vector3.ONE * 0.27, c, Vector3.ZERO, 18)
				_tube(n, axis * 0.12 * s, 0.27, 0.27, 0.24, c, Vector3(0, 0, -0.5))
			_face(n, Vector3(0.02, 0.06, 0.27), 0.85)
		"flower":
			_tube(n, Vector3(0, -0.3, 0), 0.035, 0.035, 0.4, Color("6fc07a"))
			_ball(n, Vector3(0.13, -0.3, 0), Vector3(0.14, 0.05, 0.06), Color("6fc07a"), Vector3(0, 0, 0.5))
			for i in 7:
				var a := TAU * i / 7.0 + 0.2
				_ball(n, Vector3(cos(a) * 0.27, 0.12 + sin(a) * 0.27, 0), Vector3(0.16, 0.12, 0.07), Color("ff9dbd"), Vector3(0, 0, a))
			_ball(n, Vector3(0, 0.12, 0.04), Vector3(0.22, 0.22, 0.1), Color("ffdc6b"), Vector3.ZERO, 18)
			_face(n, Vector3(0, 0.15, 0.13), 0.7)
		"kebab":
			_pillow(n, Vector3(0.72, 0.62, 0.34), Vector3(0, -0.06, 0), Color("f2cf96"), 0.7)
			for i in 6:
				var x := lerpf(-0.28, 0.28, i / 5.0)
				_ball(n, Vector3(x, 0.24 + 0.05 * cos(x * 5.0), 0.02), Vector3(0.11, 0.1, 0.12), [Color("8ccf6a"), Color("e5604e"), Color("b9784a")][i % 3], Vector3.ZERO, 10)
			_face(n, Vector3(0, -0.02, 0.18), 0.85)
		"comb":
			_pillow(n, Vector3(0.86, 0.36, 0.2), Vector3(0, 0.14, 0), Color("a996ee"), 0.5)
			for i in 7:
				_pillow(n, Vector3(0.08, 0.44, 0.12), Vector3(-0.33 + i * 0.11, -0.16, 0), Color("a996ee"), 0.6, Vector3.ZERO, 8)
			_face(n, Vector3(0, 0.17, 0.11), 0.75)
		"apple":
			for s: float in [-1.0, 1.0]:
				_ball(n, Vector3(s * 0.11, 0, 0), Vector3(0.27, 0.32, 0.28), Color("f0655f"), Vector3.ZERO, 18)
			_tube(n, Vector3(0, 0.36, 0), 0.025, 0.025, 0.16, Color("8a5a44"))
			_ball(n, Vector3(0.13, 0.4, 0), Vector3(0.14, 0.06, 0.05), Color("7fcb6a"), Vector3(0, 0, 0.4))
			_face(n, Vector3(0, 0.03, 0.275), 0.85)
		"ice":
			_tube(n, Vector3(0, -0.26, 0), 0.03, 0.25, 0.46, Color("eeb269"))
			_ball(n, Vector3(0, 0.08, 0), Vector3(0.31, 0.26, 0.29), Color("ffb3c8"), Vector3.ZERO, 18)
			_ball(n, Vector3(0, 0.32, 0), Vector3(0.22, 0.19, 0.21), Color("fff3d6"), Vector3.ZERO, 16)
			_ball(n, Vector3(0, 0.52, 0), Vector3.ONE * 0.06, Color("e84a5f"), Vector3.ZERO, 10)
			_face(n, Vector3(0, 0.1, 0.28), 0.8)
		"book":
			_pillow(n, Vector3(0.68, 0.84, 0.28), Vector3.ZERO, Color("5f8fe0"), 0.3)
			_pillow(n, Vector3(0.60, 0.76, 0.2), Vector3(0.05, 0, 0), CREAM, 0.25)
			_pillow(n, Vector3(0.66, 0.84, 0.08), Vector3(0, 0, 0.12), Color("6f9ff0"), 0.3)
			_face(n, Vector3(0.02, 0.06, 0.165), 0.9)
		"sushi":
			_pillow(n, Vector3(0.84, 0.42, 0.42), Vector3(0, -0.14, 0), Color("fffaf2"), 0.65)
			_pillow(n, Vector3(0.94, 0.26, 0.46), Vector3(0, 0.13, 0), Color("ff9a6e"), 0.7)
			_pillow(n, Vector3(0.14, 0.6, 0.52), Vector3(0.27, -0.02, 0), Color("3f5a4c"), 0.4)
			_face(n, Vector3(-0.1, -0.1, 0.215), 0.75)
		"glass":
			_tube(n, Vector3(0, 0.0, 0), 0.2, 0.29, 0.58, Color("ffb45a"))
			_ball(n, Vector3(0, -0.29, 0), Vector3(0.2, 0.05, 0.2), Color("ffb45a"))
			_ball(n, Vector3(0, 0.29, 0), Vector3(0.29, 0.06, 0.29), Color("ffd59a"))
			_tube(n, Vector3(0.1, 0.42, 0), 0.025, 0.025, 0.42, Color("f0655f"), Vector3(0, 0, -0.3))
			_ball(n, Vector3(-0.25, 0.32, 0.04), Vector3(0.15, 0.15, 0.04), Color("ffe36e"))
			_face(n, Vector3(0, 0.05, 0.25), 0.75)
		"drive":  # the hard disk with a plaster from the Data Reverse poster
			_pillow(n, Vector3(0.66, 0.8, 0.3), Vector3.ZERO, Color("dfe8f8"), 0.4)
			_ball(n, Vector3(0, 0.07, 0.12), Vector3(0.27, 0.27, 0.05), Color("f9fbff"), Vector3.ZERO, 20)
			_ball(n, Vector3(0.2, -0.28, 0.13), Vector3(0.04, 0.04, 0.03), Color("6fd08c"), Vector3.ZERO, 8)
			_pillow(n, Vector3(0.34, 0.12, 0.08), Vector3(0.24, 0.34, 0.13), Color("ffc896"), 0.5, Vector3(0, 0, -0.7))
			_face(n, Vector3(0, 0.1, 0.17), 0.85)
		"chair":  # the stair-lift chair from the TS poster
			_pillow(n, Vector3(0.56, 0.72, 0.24), Vector3(0, 0.08, 0), Color("ffc41e"), 0.55)
			_pillow(n, Vector3(0.66, 0.22, 0.5), Vector3(0, -0.27, 0.14), Color("ffd65a"), 0.5)
			for s: float in [-1.0, 1.0]:
				_pillow(n, Vector3(0.14, 0.34, 0.42), Vector3(s * 0.36, -0.13, 0.1), Color("ffd65a"), 0.6, Vector3.ZERO, 12)
			_face(n, Vector3(0, 0.17, 0.13), 0.85)


# ------------------------------------------------------------------ street sign
## Traffic-light pole with a round crossing sign (white paw on blue) for both
## directions of travel. The signal heads come from TrafficSignals.
static func crossing_pole() -> Node3D:
	var root := Node3D.new()
	root.add_child(MeshBaker.shared("crossing_pole", func(n: Node3D) -> void:
		_tube(n, Vector3(0, 0.15, 0), 0.17, 0.11, 0.3, ToyProps.POLE)
		_tube(n, Vector3(0, 1.6, 0), 0.075, 0.065, 3.0, ToyProps.POLE)
		_ball(n, Vector3(0, 3.95, 0), Vector3.ONE * 0.08, ToyProps.LAMP)
		_ball(n, Vector3(0, 3.48, 0), Vector3(0.11, 0.46, 0.46), CREAM, Vector3.ZERO, 24)
		for s: float in [-1.0, 1.0]:
			_ball(n, Vector3(s * 0.035, 3.48, 0), Vector3(0.105, 0.40, 0.40), Color("4a90e8"), Vector3.ZERO, 24)
			_ball(n, Vector3(s * 0.13, 3.40, 0), Vector3(0.03, 0.13, 0.16), CREAM)
			for i in 4:
				var a := lerpf(-0.95, 0.95, i / 3.0)
				_ball(n, Vector3(s * 0.12, 3.42 + cos(a) * 0.23, sin(a) * 0.23), Vector3(0.03, 0.065, 0.052), CREAM, Vector3.ZERO, 10)))
	return root
