class_name BuildingGen
extends RefCounted
## Procedural city buildings: textured walls, window frames + glass + sills,
## ground floor shops with awnings and signs, roofs with parapets and AC units.
## Geometry is merged per (chunk, material) to keep draw calls low on phones.

const FLOOR_H := 3.0
const GROUND_H := 3.0
const CHUNK := 20.0  # tiles

var _grp := ""

var world: CityWorld
var _st := {}  # key "chunk|mat" -> SurfaceTool
var _mats := {}
var _rng := RandomNumberGenerator.new()
var _fronts: Array[Dictionary] = []  ## shops: awning, sign and figure (ShopFront)
var _shop_count := 0
## Awning colour per branded shop (sRGB, from the company's web colours).
const LIGHTBOX := preload("res://assets/shaders/lightbox.gdshader")
const BRAND_AWNING := {
	"datareverse": Color8(178, 18, 48),  # red, slightly warmer than #c40049
	"tstreppenlifte": Color8(23, 56, 177),  # logo blue #1738b1
}
## Branded shop parts (lit posters, door), built as separate meshes.
var _brand_items: Array[Dictionary] = []
var _brand := ""
var _far := false  ## skyline building: no window sills and bars

const WALLS := ["brick_dark", "brick_light", "plaster", "plaster2", "concrete"]
const AWNINGS := [Color(0.75, 0.12, 0.1), Color(0.1, 0.35, 0.2), Color(0.12, 0.2, 0.45), Color(0.85, 0.55, 0.1), Color(0.3, 0.3, 0.32)]
const SHOP_NAMES := ["Café Luna", "Kiosk", "Pizzeria Roma", "Apotheke", "Blumen", "Döner", "Friseur", "Supermarkt", "Eis", "Buchladen", "Sushi", "Bar 24"]


func _init(w: CityWorld) -> void:
	world = w
	_rng.seed = 4242


## b: {"pos": map centre, "size": Vector2 tiles, "floors": int, "style": int, "rot": float, "shop": bool, "name": String}
func add_building(b: Dictionary) -> void:
	var T := Map3D.TILE
	var c := Map3D.to_world(b.pos)
	var hw: float = b.size.x * T * 0.5
	var hd: float = b.size.y * T * 0.5
	var x0 := c.x - hw
	var x1 := c.x + hw
	var z0 := c.z - hd
	var z1 := c.z + hd
	var floors: int = b.floors
	var H := GROUND_H + (floors - 1) * FLOOR_H
	var wall: String = WALLS[int(b.style) % WALLS.size()]
	var tint := Color.WHITE
	_brand = b.get("brand", "")
	_far = b.get("far", false)
	if wall.begins_with("plaster"):
		tint = (Cartoon.WALLS[_rng.randi() % Cartoon.WALLS.size()] as Color).srgb_to_linear()
	elif wall == "concrete":
		tint = Color(0.85, 0.85, 0.85)
	var chunk := "%d_%d" % [int(b.pos.x / CHUNK), int(b.pos.y / CHUNK)]
	# front side from rotation: 0 -> +z, PI/2 -> +x, PI -> -z, -PI/2 -> -x
	var front := Vector3(sin(b.rot), 0, cos(b.rot)).round()
	var sides := _sides(x0, x1, z0, z1)
	var awning: Color = AWNINGS[_rng.randi() % AWNINGS.size()]
	var shop_name: String = b.get("name", "") if _brand == "" else _brand
	if b.get("shop", false):
		if shop_name == "":
			shop_name = SHOP_NAMES[_shop_count * 5 % SHOP_NAMES.size()]  # neighbours differ
			_shop_count += 1
		awning = ShopFront.awning_color(shop_name).srgb_to_linear()  # vertex colours are linear
	for i in sides.size():
		var s: Dictionary = sides[i]
		var is_front: bool = s.n.is_equal_approx(front)
		var shop: bool = is_front and b.get("shop", false)
		_facade(chunk, s, H, floors, wall, tint, shop, awning, b.get("name", ""))
		if shop:
			_awning(chunk, s, awning, shop_name)
	_roof(chunk, x0, x1, z0, z1, H)


func _sides(x0: float, x1: float, z0: float, z1: float) -> Array:
	return [
		{"a": Vector3(x0, 0, z1), "u": Vector3(1, 0, 0), "n": Vector3(0, 0, 1), "len": x1 - x0},
		{"a": Vector3(x1, 0, z1), "u": Vector3(0, 0, -1), "n": Vector3(1, 0, 0), "len": z1 - z0},
		{"a": Vector3(x1, 0, z0), "u": Vector3(-1, 0, 0), "n": Vector3(0, 0, -1), "len": x1 - x0},
		{"a": Vector3(x0, 0, z0), "u": Vector3(0, 0, 1), "n": Vector3(-1, 0, 0), "len": z1 - z0},
	]


func _awning(chunk: String, s: Dictionary, col: Color, shop_name: String) -> void:
	var a: Vector3 = s.a
	var u: Vector3 = s.u
	var n: Vector3 = s.n
	var L: float = s.len
	var p0 := a + u * 0.3 + n * 0.2
	var p1 := a + u * (L - 0.3) + n * 0.2
	# flat one inside the puffy awning, seen from far away only
	_slope(chunk, p0, p1, n, 3.22, 1.05, 2.9, col)
	_fronts.append({"shop": shop_name, "width": L, "pos": a + u * (L * 0.5), "u": u, "n": n})


func _facade(chunk: String, s: Dictionary, H: float, floors: int, wall: String, tint: Color, shop: bool, awning: Color, shop_name: String) -> void:
	var a: Vector3 = s.a
	var u: Vector3 = s.u
	var n: Vector3 = s.n
	var L: float = s.len
	# wall
	_quad(chunk, wall, a, a + u * L, 0.0, H, n, tint, 2.5)
	# cornice
	_box_along(chunk, "trim", a, u, n, -0.1, L + 0.2, H - 0.35, H, 0.22, Color(0.92, 0.9, 0.86))
	var bay := 2.4
	var cols := maxi(1, int(L / bay))
	var off := (L - cols * bay) * 0.5
	# plinth (left open where a shop has its door)
	if shop:
		var d0 := off + (cols / 2) * bay
		_box_along(chunk, "trim", a, u, n, 0.0, d0, 0.0, 0.45, 0.06, Color(0.7, 0.7, 0.7))
		_box_along(chunk, "trim", a, u, n, d0 + bay, L - d0 - bay, 0.0, 0.45, 0.06, Color(0.7, 0.7, 0.7))
	else:
		_box_along(chunk, "trim", a, u, n, 0.0, L, 0.0, 0.45, 0.06, Color(0.7, 0.7, 0.7))
	# ground floor
	if shop and _brand != "":
		for i in cols:
			var s0 := off + i * bay + 0.15
			var s1 := off + (i + 1) * bay - 0.15
			var w := s1 - s0 - 0.16
			if i == cols / 2:
				# entrance: glass door + side lights down to the pavement, a step in front
				_quad(chunk, "frame", a + u * s0 + n * 0.015, a + u * s1 + n * 0.015, 0.0, 2.75, n, Color(0.12, 0.12, 0.14), 1.0)
				_brand_items.append({"kind": "door", "brand": _brand, "n": n, "u": u,
					"pos": a + u * ((s0 + s1) * 0.5) + n * 0.03 + Vector3.UP * 1.37, "size": Vector2(w, 2.6)})
				_box_along(chunk, "trim", a, u, n, s0 - 0.1, s1 - s0 + 0.2, 0.0, 0.08, 0.45, Color(0.7, 0.7, 0.72))
			else:
				_quad(chunk, "frame", a + u * s0 + n * 0.015, a + u * s1 + n * 0.015, 0.4, 2.75, n, Color(0.12, 0.12, 0.14), 1.0)
				# logo poster on the left of the door, claim on the right
				_brand_items.append({"kind": "a" if i < cols / 2 else "b", "brand": _brand, "n": n, "u": u,
					"pos": a + u * ((s0 + s1) * 0.5) + n * 0.03 + Vector3.UP * 1.575, "size": Vector2(w, 2.15)})
	elif shop:
		for i in cols:
			var s0 := off + i * bay + 0.15
			var s1 := off + (i + 1) * bay - 0.15
			if i == cols / 2:
				# shop door: glass leaf in a dark frame, down to the pavement
				var mid := (s0 + s1) * 0.5
				_quad(chunk, "frame", a + u * s0 + n * 0.015, a + u * s1 + n * 0.015, 2.2, 2.75, n, Color(0.18, 0.18, 0.2), 1.0)
				_quad(chunk, "frame", a + u * (mid - 0.68) + n * 0.015, a + u * (mid + 0.68) + n * 0.015, 0.0, 2.2, n, Color(0.18, 0.18, 0.2), 1.0)
				_quad(chunk, "glass", a + u * (mid - 0.58) + n * 0.03, a + u * (mid + 0.58) + n * 0.03, 0.08, 2.12, n, Color(1, 1, 1, 1.0), 1.0)
				_quad(chunk, "frame", a + u * (mid - 0.45) + n * 0.04, a + u * (mid + 0.45) + n * 0.04, 1.0, 1.06, n, Color(0.6, 0.62, 0.65), 1.0)
				_box_along(chunk, "trim", a, u, n, mid - 0.85, 1.7, 0.0, 0.08, 0.45, Color(0.7, 0.7, 0.72))
				for side in [[s0, mid - 0.68], [mid + 0.68, s1]]:
					if side[1] - side[0] > 0.25:
						_quad(chunk, "frame", a + u * side[0] + n * 0.015, a + u * side[1] + n * 0.015, 0.4, 2.2, n, Color(0.18, 0.18, 0.2), 1.0)
						_quad(chunk, "glass", a + u * (side[0] + 0.06) + n * 0.03, a + u * (side[1] - 0.06) + n * 0.03, 0.5, 2.12, n, Color(1, 1, 1, 1.0), 1.0)
				continue
			_quad(chunk, "frame", a + u * s0 + n * 0.015, a + u * s1 + n * 0.015, 0.4, 2.75, n, Color(0.18, 0.18, 0.2), 1.0)
			_quad(chunk, "glass", a + u * (s0 + 0.08) + n * 0.03, a + u * (s1 - 0.08) + n * 0.03, 0.5, 2.65, n, Color(1, 1, 1, 1.0 if randf() < 0.7 else 0.0), 1.0)
	else:
		for i in cols:
			var mid := off + (i + 0.5) * bay
			if i == cols / 2:
				# entrance door
				_quad(chunk, "frame", a + u * (mid - 0.7) + n * 0.015, a + u * (mid + 0.7) + n * 0.015, 0.0, 2.6, n, Color(0.85, 0.83, 0.8), 1.0)
				_quad(chunk, "door", a + u * (mid - 0.58) + n * 0.03, a + u * (mid + 0.58) + n * 0.03, 0.0, 2.48, n, Color(0.35, 0.22, 0.14), 1.0)
				_box_along(chunk, "trim", a + u * (mid - 0.9), u, n, 0.0, 1.8, 0.0, 0.15, 0.5, Color(0.75, 0.75, 0.75))
			else:
				_window(chunk, a, u, n, mid, 0.95, 1.3, 1.5)
	# upper floors
	for f in range(1, floors):
		var y := GROUND_H + (f - 1) * FLOOR_H
		for i in cols:
			_window(chunk, a, u, n, off + (i + 0.5) * bay, y + 0.75, 1.15, 1.5)
		# thin floor band
		_box_along(chunk, "trim", a, u, n, 0.0, L, y - 0.08, y + 0.04, 0.05, Color(0.88, 0.86, 0.82))


func _window(chunk: String, a: Vector3, u: Vector3, n: Vector3, mid: float, y: float, w: float, h: float) -> void:
	var hw := w * 0.5
	_quad(chunk, "frame", a + u * (mid - hw - 0.09) + n * 0.012, a + u * (mid + hw + 0.09) + n * 0.012, y - 0.09, y + h + 0.09, n, Color(0.95, 0.94, 0.9), 1.0)
	_quad(chunk, "glass", a + u * (mid - hw) + n * 0.022, a + u * (mid + hw) + n * 0.022, y, y + h, n, Color(1, 1, 1, 1.0 if randf() < 0.38 else 0.0), 1.0)
	if _far:
		return
	# mullion
	_quad(chunk, "mullion", a + u * (mid - 0.03) + n * 0.028, a + u * (mid + 0.03) + n * 0.028, y, y + h, n, Color(0.95, 0.94, 0.9), 1.0)
	# sill
	_box_along(chunk, "sill", a, u, n, mid - hw - 0.15, w + 0.3, y - 0.14, y - 0.06, 0.16, Color(0.9, 0.88, 0.84))


func _roof(chunk: String, x0: float, x1: float, z0: float, z1: float, H: float) -> void:
	var st := _tool(chunk, "roof")
	_add_quad(st, Vector3(x0, H, z1), Vector3(x1, H, z1), Vector3(x1, H, z0), Vector3(x0, H, z0), Vector3.UP, Color(0.75, 0.75, 0.75), 3.0, true)
	# parapet
	var pc := Color(0.82, 0.8, 0.78)
	_box(chunk, "trim", Vector3(x0, H, z0), Vector3(x1, H + 0.6, z0 + 0.25), pc)
	_box(chunk, "trim", Vector3(x0, H, z1 - 0.25), Vector3(x1, H + 0.6, z1), pc)
	_box(chunk, "trim", Vector3(x0, H, z0), Vector3(x0 + 0.25, H + 0.6, z1), pc)
	_box(chunk, "trim", Vector3(x1 - 0.25, H, z0), Vector3(x1, H + 0.6, z1), pc)
	# rooftop units
	for i in _rng.randi_range(1, 3):
		var cx := _rng.randf_range(x0 + 1.2, x1 - 2.2)
		var cz := _rng.randf_range(z0 + 1.2, z1 - 2.2)
		_box(chunk, "metal", Vector3(cx, H, cz), Vector3(cx + _rng.randf_range(0.8, 1.6), H + _rng.randf_range(0.6, 1.2), cz + _rng.randf_range(0.8, 1.4)), Color(0.8, 0.8, 0.82))


# ------------------------------------------------------------------ geometry
func _tool(chunk: String, m: String) -> SurfaceTool:
	var key := chunk + "|" + m
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]


func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, col: Color, uv_size: float, top := false) -> void:
	var pts := [p0, p1, p2, p3]
	# Godot treats clockwise triangles as front faces: make the winding match n
	var order := [0, 1, 2, 0, 2, 3]
	if (p1 - p0).cross(p2 - p0).dot(n) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i in order:
		var p: Vector3 = pts[i]
		st.set_color(col)
		st.set_normal(n)
		if top:
			st.set_uv(Vector2(p.x, p.z) / uv_size)
		else:
			var along := p.x * absf(n.z) + p.z * absf(n.x)
			st.set_uv(Vector2(along, -p.y) / uv_size)
		st.add_vertex(p)


## Vertical quad on a facade from bottom-left p0 to bottom-right p1, y range.
func _quad(chunk: String, m: String, p0: Vector3, p1: Vector3, y0: float, y1: float, n: Vector3, col: Color, uv_size: float) -> void:
	var st := _tool(chunk, m)
	var a := Vector3(p0.x, y0, p0.z)
	var b := Vector3(p1.x, y0, p1.z)
	var c := Vector3(p1.x, y1, p1.z)
	var d := Vector3(p0.x, y1, p0.z)
	_add_quad(st, a, b, c, d, n, col, uv_size)


## Axis-aligned box from min corner to max corner (5 visible faces).
func _box(chunk: String, m: String, mn: Vector3, mx: Vector3, col: Color) -> void:
	var st := _tool(chunk, m)
	_add_quad(st, Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3.UP, col, 2.0, true)
	_add_quad(st, Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(0, 0, 1), col, 2.0)
	_add_quad(st, Vector3(mx.x, mn.y, mn.z), Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(0, 0, -1), col, 2.0)
	_add_quad(st, Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(1, 0, 0), col, 2.0)
	_add_quad(st, Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), Vector3(-1, 0, 0), col, 2.0)


## Ledge lying along a facade: from s0 for length l along u, y0..y1, sticking out
## depth along n. Only the visible top and front faces are generated (cheap).
func _box_along(chunk: String, m: String, a: Vector3, u: Vector3, n: Vector3, s0: float, l: float, y0: float, y1: float, depth: float, col: Color) -> void:
	var st := _tool(chunk, m)
	var p0 := a + u * s0
	var p1 := a + u * (s0 + l)
	var q0 := p0 + n * depth
	var q1 := p1 + n * depth
	# front
	_add_quad(st, Vector3(q0.x, y0, q0.z), Vector3(q1.x, y0, q1.z), Vector3(q1.x, y1, q1.z), Vector3(q0.x, y1, q0.z), n, col, 2.0)
	# top
	_add_quad(st, Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z), Vector3(q1.x, y1, q1.z), Vector3(q0.x, y1, q0.z), Vector3.UP, col, 2.0, true)


## Sloped awning: top edge at the wall (height y_top), bottom edge depth out at y_bot.
func _slope(chunk: String, p0: Vector3, p1: Vector3, n: Vector3, y_top: float, depth: float, y_bot: float, col: Color) -> void:
	var st := _tool(chunk, "awning")
	var a := Vector3(p0.x, y_top, p0.z)
	var b := Vector3(p1.x, y_top, p1.z)
	var c := Vector3(p1.x, y_bot, p1.z) + n * depth
	var d := Vector3(p0.x, y_bot, p0.z) + n * depth
	var nn := (Vector3.UP * depth + n * (y_top - y_bot)).normalized()
	var stripes := 8
	for i in stripes:
		var t0 := float(i) / stripes
		var t1 := float(i + 1) / stripes
		var colr := col if i % 2 == 0 else Color(0.95, 0.93, 0.88)
		var q := [a.lerp(b, t0), a.lerp(b, t1), d.lerp(c, t1), d.lerp(c, t0)]
		_add_quad(st, q[0], q[1], q[2], q[3], nn, colr, 1.0)
	# valance (front flap)
	var e := d + Vector3.DOWN * 0.06
	var f := c + Vector3.DOWN * 0.06
	_add_quad(st, d, c, f, e, n, col, 1.0)


# ------------------------------------------------------------------ output
func material(m: String) -> Material:
	m = {"sill": "trim", "mullion": "frame"}.get(m, m)
	if _mats.has(m):
		return _mats[m]
	var mat: BaseMaterial3D
	match m:
		"glass":
			var sm := ShaderMaterial.new()
			sm.shader = load("res://assets/shaders/window.gdshader")
			_mats[m] = sm
			return sm
		"frame", "door":
			mat = StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.5
		"awning":
			mat = StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.85
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"trim":
			mat = world.mat("curb", Color.WHITE, 0.9).duplicate()
		"interior":
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color(0.04, 0.035, 0.03)
			mat.roughness = 1.0
		"shadow":
			mat = StandardMaterial3D.new()
		_:
			mat = world.mat(m, Color.WHITE, 0.9).duplicate()
	_mats[m] = mat
	return mat


func commit(parent: Node3D) -> void:
	for key in _st:
		var st: SurfaceTool = _st[key]
		var m: String = key.get_slice("|", 1)
		if m not in ["glass", "frame", "door", "awning", "interior", "shadow", "mullion"]:
			st.generate_tangents()
		st.index()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		if m in ["sill", "mullion"] and GameState.mobile:
			mi.visibility_range_end = 75.0  # from the middle of the 60 m block
		mi.material_override = material(m)
		mi.name = "B_" + key.replace("|", "_").replace(":", "_")
		if m in ["frame", "glass", "door", "trim", "sill", "mullion", "awning", "metal", "interior"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m == "shadow":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		parent.add_child(mi)
	for it in _brand_items:
		_build_brand_item(parent, it)
	for f in _fronts:
		var front := ShopFront.build(f.shop, f.width)
		front.transform = Transform3D(Basis(f.u, Vector3.UP, f.n), f.pos)
		parent.add_child(front)


# ------------------------------------------------------------------ branded shop
## Lit shop-window poster or door, behind a faint glass reflection.
func _build_brand_item(parent: Node3D, it: Dictionary) -> void:
	var n: Vector3 = it.n
	var u: Vector3 = it.u
	var size: Vector2 = it.size
	var root := Node3D.new()
	root.basis = Basis(u, Vector3.UP, n)
	root.position = it.pos
	parent.add_child(root)
	var tex_name: String = it.kind if it.kind == "door" else "window_" + it.kind
	var tex: Texture2D = load("res://assets/brand/%s_%s.png" % [it.brand, tex_name])
	# backlit print: unshaded + tonemap-compensated, brand colours stay true
	var lit := ShaderMaterial.new()
	lit.shader = LIGHTBOX
	lit.set_shader_parameter("tex", tex)
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	face.mesh = q
	face.material_override = lit
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(face)
	# glass pane in front: mostly clear, picks up sky reflections
	var glass := MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = size
	glass.mesh = gq
	glass.position.z = 0.025
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.85, 0.9, 1.0, 0.1)
	gm.roughness = 0.03
	gm.metallic = 0.2
	glass.material_override = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	if it.kind == "door":
		# a little light spilling onto the sidewalk
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 0.2, 0.8)
		lamp.light_color = Color(0.85, 0.92, 1.0)
		lamp.light_energy = 0.8
		lamp.omni_range = 4.0
		lamp.shadow_enabled = false
		root.add_child(lamp)
