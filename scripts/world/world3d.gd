class_name CityWorld
extends Node3D
## Builds the 3D city + park from CityLayout: pastel ground meshes, lake,
## road markings, collisions, sky and sun. Props come from PropLibrary.

const T := Map3D.TILE
const WATER_Y := -0.18
const LAKE_BED_Y := -0.9
const ROAD_Y := -0.14  ## roads lie this much below the sidewalks (0)
const DECK_Y := 0.24  ## top of the dock: the cat hops up there
const KERB_TOP := 0.012
const DECK_MARGIN := 0.1  ## the deck is this much narrower than its cells (each side)
## Collision layer of the ground with its steps (roads, sidewalks, dock). Only
## the cat and the camera use it. The dog runs on one flat plane (LAYER_FLAT);
## the dog, people and things take their visible height from ground_y().
const LAYER_DECK := 8
const LAYER_FLAT := 16

static var _ground_layout: CityLayout  ## for ground_y()

var layout := CityLayout.new()
var props_root: Node3D
var _mats := {}
var sun: DirectionalLight3D
var env: Environment
func build() -> void:
	GameState.arm_crash_guard()
	add_child(Cartoon.new())  # restyles everything added from here on
	layout.build()
	_ground_layout = layout
	_environment()
	_ground()
	_lake()
	_road_markings()
	_curbs()
	_collisions()
	props_root = Node3D.new()
	props_root.name = "Props"
	add_child(props_root)
	PropLibrary.build_props(self, layout, props_root)
	var signals := TrafficSignals.new()
	signals.name = "TrafficSignals"
	add_child(signals)
	signals.setup(layout)
	ToyProps.plant_meadow(self, layout)


# ------------------------------------------------------------------ materials
func mat(tex_name: String, _tint := Color.WHITE, _roughness := 1.0) -> BaseMaterial3D:
	if not _mats.has(tex_name):
		var m := Cartoon.palette_mat(Cartoon.PALETTE.get(tex_name, Color.WHITE))
		m.set_meta("grid", Cartoon.GRID.get(tex_name, 0.0))
		_mats[tex_name] = m
	return _mats[tex_name]


func color_mat(c: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	return m


# ------------------------------------------------------------------ environment
func _environment() -> void:
	var q := GameState.quality
	var mob := GameState.mobile
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/toon_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32  # nothing reflects the sky
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.82, 0.98)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# soft contact shadows only where there is GPU time to spare
	env.ssao_enabled = q >= 2 and not mob
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.5
	env.ssao_light_affect = 0.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("f1e6ea")
	env.fog_depth_begin = 35.0
	env.fog_depth_end = 240.0
	env.fog_density = 0.65
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	RenderingServer.directional_shadow_atlas_set_size(4096 if q >= 2 and not mob else 2048, true)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -96, 0)  # fixed late-morning sun (no day/night cycle)
	sun.light_energy = 0.68
	sun.light_color = Color(1.0, 0.92, 0.82)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q]
	sun.directional_shadow_max_distance = [30.0, 50.0, 80.0, 120.0][q]
	if mob:
		sun.shadow_blur = 0.7
		# every split draws the scene once more
		sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_ORTHOGONAL,
			DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS][q]
		sun.directional_shadow_max_distance = [22.0, 30.0, 45.0, 60.0][q]
	add_child(sun)


# ------------------------------------------------------------------ ground
func _ground() -> void:
	var G := CityLayout.G
	var groups := {
		"grass": {"kinds": [G.GRASS, G.GRASS2, G.FLOWERS, G.YARD], "tex": "grass", "size": 3.0, "tint": Color(0.92, 1.0, 0.86)},
		"gravel": {"kinds": [G.PATH], "tex": "gravel", "size": 2.5, "tint": Color(1.0, 0.95, 0.85)},
		"sand": {"kinds": [G.SAND], "tex": "sand", "size": 3.0, "tint": Color(1.05, 0.98, 0.85)},
		"asphalt": {"kinds": [G.ROAD, G.ROAD_X, G.ROAD_Y, G.ZEBRA_X, G.ZEBRA_Y], "tex": "asphalt", "size": 4.0, "tint": Color(0.85, 0.85, 0.88)},
		"concrete": {"kinds": [G.SIDEWALK], "tex": "sidewalk", "size": 2.0, "tint": Color(0.62, 0.61, 0.6)},
		"paving": {"kinds": [G.PLAZA], "tex": "paving", "size": 2.5, "tint": Color(0.85, 0.82, 0.8)},
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for gname in groups:
		var g: Dictionary = groups[gname]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count := 0
		for y in range(CityLayout.LO, CityLayout.HI):
			for x in range(CityLayout.LO, CityLayout.HI):
				if layout.kind(Vector2i(x, y)) in g.kinds:
					var shade := 1.0
					if gname == "grass":
						shade = rng.randf_range(0.9, 1.06)
						if layout.kind(Vector2i(x, y)) == G.YARD:
							shade *= 0.95
					_quad(st, x * T, y * T, T, T, ROAD_Y if gname == "asphalt" else 0.0, g.size, Color(shade, shade, shade))
					count += 1
		if count == 0:
			continue
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.name = "Ground_" + gname
		mi.mesh = st.commit()
		mi.material_override = lawn_material() if gname == "grass" else mat(g.tex, g.tint)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# a big grass field around the map so the horizon is not empty
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var A := CityLayout.LO * T
	var W := CityLayout.SIZE * T
	var pad := 120.0
	for r in [[A - pad, A - pad, W + 2 * pad, pad], [A - pad, A + W, W + 2 * pad, pad], [A - pad, A, pad, W], [A + W, A, pad, W]]:
		_quad(st2, r[0], r[1], r[2], r[3], -0.02, 6.0, Color(0.8, 0.85, 0.8))
	st2.generate_tangents()
	var outer := MeshInstance3D.new()
	outer.mesh = st2.commit()
	outer.material_override = lawn_material()
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outer)


func _quad(st: SurfaceTool, x: float, z: float, w: float, d: float, y: float, uv_size: float, col: Color) -> void:
	var p := [Vector3(x, y, z), Vector3(x + w, y, z), Vector3(x + w, y, z + d), Vector3(x, y, z + d)]
	var order := [0, 1, 2, 0, 2, 3]
	for i in order:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p[i].x, p[i].z) / uv_size)
		st.add_vertex(p[i])


# ------------------------------------------------------------------ lake
func _lake() -> void:
	var G := CityLayout.G
	var bed := SurfaceTool.new()
	bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in layout.water_cells + _dock_cells():
		_quad(bed, c.x * T, c.y * T, T, T, LAKE_BED_Y, 3.0, Color(0.55, 0.5, 0.4))
		_quad(water, c.x * T, c.y * T, T, T, WATER_Y, 3.0, Color.WHITE)
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var k := layout.kind(c + n)
			if k != G.WATER and k != G.DOCK:
				_wall(walls, c, n)
	for st in [bed, walls]:
		st.generate_normals()
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat("sand", Color(0.7, 0.65, 0.55))
		add_child(mi)
	var wm := MeshInstance3D.new()
	wm.mesh = water.commit()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/water.gdshader")
	wm.material_override = sm
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wm)
	# dock: wooden planks on posts
	var dock_cells := _dock_cells()
	var x0 := dock_cells[0].x * T
	var x1 := (dock_cells[-1].x + 1) * T
	var z := 22 * T + T * 0.5
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(x1 - x0 + 0.6, 0.14, T - DECK_MARGIN * 2.0)
	deck.mesh = bm
	deck.position = Vector3((x0 + x1) * 0.5 - 0.3, DECK_Y - 0.07, z)
	deck.material_override = mat("planks", Color(0.9, 0.8, 0.7))
	add_child(deck)
	for i in range(0, int((x1 - x0) / 1.5) + 1):
		for side in [-1.3, 1.3]:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = 0.08
			cm.height = 1.1
			post.mesh = cm
			post.position = Vector3(x0 + i * 1.5, DECK_Y - 0.6, z + side)
			post.material_override = mat("planks", Color(0.5, 0.42, 0.35))
			add_child(post)


## Height of the walkable ground at a world position (the dock is
## raised, the roads lie lower).
static func ground_y(p: Vector3) -> float:
	var r := Rect2(CityLayout.DOCK)
	var on_deck := p.x > r.position.x * T and p.x < r.end.x * T \
		and p.z > r.position.y * T + DECK_MARGIN and p.z < r.end.y * T - DECK_MARGIN
	if on_deck:
		return DECK_Y
	return ROAD_Y if _ground_layout and _ground_layout.is_road(_ground_layout.kind_at(Map3D.to_map(p))) else 0.0


func _dock_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in CityLayout.N:
		if layout.kind(Vector2i(x, 22)) == CityLayout.G.DOCK:
			out.append(Vector2i(x, 22))
	return out


func _wall(st: SurfaceTool, c: Vector2i, n: Vector2i) -> void:
	# vertical bank between a lake cell and its dry neighbour
	var cx := (c.x + 0.5) * T
	var cz := (c.y + 0.5) * T
	var h := T * 0.5
	var nn := Vector3(n.x, 0, n.y)
	var side := Vector3(-n.y, 0, n.x)
	var mid := Vector3(cx, 0, cz) + nn * h
	var a := mid - side * h
	var b := mid + side * h
	var pts := [Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z), Vector3(b.x, LAKE_BED_Y, b.z), Vector3(a.x, LAKE_BED_Y, a.z)]
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_color(Color.WHITE)
		var p: Vector3 = pts[i]
		st.set_uv(Vector2(p.x + p.z, p.y) / 3.0)
		st.add_vertex(p)


# ------------------------------------------------------------------ markings
func _road_markings() -> void:
	var G := CityLayout.G
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := ROAD_Y + 0.012
	for cy in range(CityLayout.LO, CityLayout.HI):
		for cx in range(CityLayout.LO, CityLayout.HI):
			var k := layout.kind(Vector2i(cx, cy))
			var x0 := cx * T
			var z0 := cy * T
			match k:
				G.ROAD_X:  # dashes on the edge to the next row (lane divider along x)
					_quad(st, x0 + 0.4, z0 + T - 0.06, 1.2, 0.12, y, 1.0, Color.WHITE)
				G.ROAD_Y:
					_quad(st, x0 + T - 0.06, z0 + 0.4, 0.12, 1.2, y, 1.0, Color.WHITE)
				G.ZEBRA_Y:  # road runs along x, stripes long along x
					for i in 5:
						_quad(st, x0 + 0.3, z0 + 0.15 + i * 0.6, T - 0.6, 0.32, y, 1.0, Color.WHITE)
				G.ZEBRA_X:
					for i in 5:
						_quad(st, x0 + 0.15 + i * 0.6, z0 + 0.3, 0.32, T - 0.6, y, 1.0, Color.WHITE)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Cartoon.palette_mat(Color("fffaf0"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ collisions
func _collisions() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_ground_collision()
	var A := CityLayout.LO * T
	var W := CityLayout.SIZE * T
	var M := A + W * 0.5
	for r in [[M, A - 0.5, W, 1.0], [M, A + W + 0.5, W, 1.0], [A - 0.5, M, 1.0, W], [A + W + 0.5, M, 1.0, W]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(r[2], 6.0, r[3])
		cs.shape = b
		cs.position = Vector3(r[0], 3.0, r[1])
		body.add_child(cs)
	# the lake blocks walking (except the dock)
	for c in layout.water_cells:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(T, 2.0, T)
		cs.shape = b
		cs.position = Vector3((c.x + 0.5) * T, 1.0 + WATER_Y, (c.y + 0.5) * T)
		body.add_child(cs)

	# the dock is solid and higher than the shore
	var deck := StaticBody3D.new()
	deck.collision_layer = LAYER_DECK
	deck.collision_mask = 0
	add_child(deck)
	var dr := Rect2(CityLayout.DOCK)
	var dcs := CollisionShape3D.new()
	var db := BoxShape3D.new()
	# full cell width: no gap between the deck and the lake's barrier
	db.size = Vector3(dr.size.x * T, 1.0, dr.size.y * T)
	dcs.shape = db
	dcs.position = Vector3(dr.get_center().x * T, DECK_Y - 0.5, dr.get_center().y * T)
	deck.add_child(dcs)


## Ground the cat walks on: one box per area of equal height (few big rectangles
## instead of thousands of cells). Nothing may lie just below another surface,
## or the cat's floor snapping pulls it through.
func _ground_collision() -> void:
	var flat := StaticBody3D.new()
	flat.collision_layer = LAYER_FLAT
	flat.collision_mask = 0
	add_child(flat)
	var fs := CollisionShape3D.new()
	fs.shape = WorldBoundaryShape3D.new()
	flat.add_child(fs)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_DECK
	body.collision_mask = 0
	add_child(body)
	var done := {}
	for y in range(CityLayout.LO, CityLayout.HI):
		for x in range(CityLayout.LO, CityLayout.HI):
			var c := Vector2i(x, y)
			if done.has(c):
				continue
			var road := layout.is_road(layout.kind(c))
			var fits := func(n: Vector2i) -> bool:
				return layout.in_bounds(n) and not done.has(n) and layout.is_road(layout.kind(n)) == road
			var w := 1
			while fits.call(Vector2i(x + w, y)):
				w += 1
			var h := 1
			while range(w).all(func(i: int) -> bool: return fits.call(Vector2i(x + i, y + h))):
				h += 1
			for j in h:
				for i in w:
					done[Vector2i(x + i, y + j)] = true
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(w * T, 2.0, h * T)
			cs.shape = b
			cs.position = Vector3((x + w * 0.5) * T, (ROAD_Y if road else 0.0) - 1.0, (y + h * 0.5) * T)
			body.add_child(cs)


# ------------------------------------------------------------------ grass
var _lawn_mat: ShaderMaterial


func lawn_material() -> ShaderMaterial:
	if _lawn_mat == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.012
		var img := noise.get_seamless_image(256, 256)
		img.convert(Image.FORMAT_L8)
		img.generate_mipmaps()
		_lawn_mat = ShaderMaterial.new()
		_lawn_mat.shader = load("res://assets/shaders/toon_lawn.gdshader")
		_lawn_mat.set_shader_parameter("macro_noise", ImageTexture.create_from_image(img))
	return _lawn_mat


# ------------------------------------------------------------------ curbs
## Kerb stones: the step between sidewalks and the lower roads.
func _curbs() -> void:
	var G := CityLayout.G
	var xfs: Array[Transform3D] = []
	for cy in range(CityLayout.LO, CityLayout.HI):
		for cx in range(CityLayout.LO, CityLayout.HI):
			var c := Vector2i(cx, cy)
			if not layout.kind(c) in [G.SIDEWALK, G.PLAZA]:
				continue
			for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var n: Vector2i = c + d
				if not layout.in_bounds(n) or not layout.is_road(layout.kind(n)):
					continue
				var centre := Vector3((cx + 0.5 + d.x * 0.5) * T, (ROAD_Y + KERB_TOP) * 0.5, (cy + 0.5 + d.y * 0.5) * T) - Vector3(d.x, 0, d.y) * 0.09
				var b := Basis.IDENTITY if d.y != 0 else Basis(Vector3.UP, PI / 2)
				xfs.append(Transform3D(b, centre))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(T, KERB_TOP - ROAD_Y, 0.18)
	mm.mesh = box
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat("curb", Color(0.8, 0.8, 0.8), 0.9)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
