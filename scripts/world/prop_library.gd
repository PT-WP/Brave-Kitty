class_name PropLibrary
## Places the layout's props in 3D: CC0 models (assets/models, see CREDITS.md),
## procedural buildings (BuildingGen) and a procedural fountain.
## Layout rotation: 0 = front towards +z; models face +z after MODEL rot offset.

const T := Map3D.TILE

## prop type -> [model paths], scale, extra yaw
## Everything else comes from ToyProps (built in code).
const MODELS := {
}

static var _scene_cache := {}


static func build_props(world: CityWorld, layout: CityLayout, root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "PropCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var buildings := BuildingGen.new(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for p in layout.props:
		var pos := Map3D.to_world(p.pos)
		if p.type == "building":
			buildings.add_building(p)
			_add_collision(body, p, pos)
			continue
		var node := ToyProps.make(p.type, int(p.variant))
		if node == null and MODELS.has(p.type):
			node = _model(MODELS[p.type], int(p.variant))
		if node == null:
			node = _fallback(world, p)
		node.position = pos
		node.rotation.y = float(p.rot) + float(MODELS.get(p.type, {}).get("yaw", 0.0))
		if p.type in ["tree", "pine", "bush"]:
			node.rotation.y = rng.randf() * TAU
			node.scale *= rng.randf_range(0.85, 1.15)
		_set_range(node, RANGES.get(p.type, 45.0), p.type in ["tree", "pine", "bush"] or GameState.quality >= 2)
		root.add_child(node)
		_add_collision(body, p, pos)
	_skyline(buildings, rng)
	buildings.commit(root)


## Rows of buildings outside the playable map so the city seems to go on.
static func _skyline(buildings: BuildingGen, rng: RandomNumberGenerator) -> void:
	var lo := CityLayout.LO
	var hi := CityLayout.HI
	for ring in [[1, 3, 4, 7], [7, 5, 8, 16]]:  # [distance, depth, min floors, max floors]
		var dist: int = ring[0]
		var depth: int = ring[1]
		var x := lo - dist - depth
		while x < hi + dist + depth:
			var w := rng.randi_range(3, 5)
			for side in [0, 1]:
				var cy := lo - dist - depth * 0.5 if side == 0 else hi + dist + depth * 0.5
				buildings.add_building({"pos": Vector2(x + w * 0.5, cy), "size": Vector2(w, depth), "floors": rng.randi_range(ring[2], ring[3]),
					"style": rng.randi() % 5, "rot": PI if side == 0 else 0.0, "shop": false, "name": "", "far": true})
				var cx := lo - dist - depth * 0.5 if side == 0 else hi + dist + depth * 0.5
				if x >= lo - dist and x + w <= hi + dist:
					buildings.add_building({"pos": Vector2(cx, x + w * 0.5), "size": Vector2(depth, w), "floors": rng.randi_range(ring[2], ring[3]),
						"style": rng.randi() % 5, "rot": -PI / 2 if side == 0 else PI / 2, "shop": false, "name": "", "far": true})
			x += w


## Visibility distance per prop type (metres) - keeps phones fast; fog hides the cut.
const RANGES := {"tree": 130.0, "pine": 130.0, "bush": 40.0, "bench": 35.0, "lamp": 55.0, "streetlight": 60.0,
	"hydrant": 30.0, "trashcan": 30.0, "traffic_light": 70.0, "fountain": 120.0}


static func _set_range(n: Node, end: float, shadows: bool) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		g.visibility_range_end = end
		g.visibility_range_end_margin = 5.0
		if not GameState.mobile:  # fading needs blending and breaks up the instancing
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not shadows:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_set_range(c, end, shadows)


static func scene(path: String) -> PackedScene:
	var full := path if path.begins_with("res://") else "res://assets/models/%s.glb" % path
	if not _scene_cache.has(full):
		_scene_cache[full] = load(full) if ResourceLoader.exists(full) else null
	return _scene_cache[full]


static func _model(def: Dictionary, variant: int) -> Node3D:
	var paths: Array = def.paths
	var ps := scene(paths[variant % paths.size()])
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	var wrap := Node3D.new()
	n.scale = Vector3.ONE * float(def.get("scale", 1.0))
	wrap.add_child(n)
	return wrap


static func _add_collision(body: StaticBody3D, p: Dictionary, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	match p.type:
		"building":
			var b := BoxShape3D.new()
			var size: Vector2 = p.size
			b.size = Vector3(size.x * T - 0.3, 40.0, size.y * T - 0.3)
			cs.shape = b
			cs.position = pos + Vector3(0, 20, 0)
		"tree", "pine":
			var c := CylinderShape3D.new()
			c.radius = 0.35
			c.height = 4.0
			cs.shape = c
			cs.position = pos + Vector3(0, 2, 0)
		"bush":
			var c := CylinderShape3D.new()
			c.radius = 0.7
			c.height = 1.2
			cs.shape = c
			cs.position = pos + Vector3(0, 0.6, 0)
		"lamp", "streetlight", "traffic_light":
			var c := CylinderShape3D.new()
			c.radius = 0.15
			c.height = 4.0
			cs.shape = c
			cs.position = pos + Vector3(0, 2, 0)
		"hydrant", "trashcan":
			var c := CylinderShape3D.new()
			c.radius = 0.3
			c.height = 1.0
			cs.shape = c
			cs.position = pos + Vector3(0, 0.5, 0)
		"bench":
			# seat the cat can hop onto, and the backrest (sizes as in ToyProps)
			var turn := Basis(Vector3.UP, float(p.rot))
			var seat := BoxShape3D.new()
			seat.size = Vector3(1.7, 0.485, 0.5)
			cs.shape = seat
			cs.transform = Transform3D(turn, pos + Vector3(0, 0.2425, 0))
			var back := CollisionShape3D.new()
			var bb := BoxShape3D.new()
			bb.size = Vector3(1.7, 1.06, 0.15)  # a bit too high for the automatic hop from the seat
			back.shape = bb
			back.transform = Transform3D(turn, pos + turn * Vector3(0, 0.53, -0.325))
			body.add_child(back)
		"fountain":
			# basin floor just under the water (the cat wades in), rim the cat can
			# jump onto, column in the middle
			var floor_c := CylinderShape3D.new()
			floor_c.radius = 4.0
			floor_c.height = 0.46
			cs.shape = floor_c
			cs.position = pos + Vector3(0, 0.23, 0)
			var col := CollisionShape3D.new()
			var cc := CylinderShape3D.new()
			cc.radius = 0.5
			cc.height = 2.5
			col.shape = cc
			col.position = pos + Vector3(0, 1.25, 0)
			body.add_child(col)
			for k in 28:
				var a := TAU * k / 28.0
				var rim := CollisionShape3D.new()
				var b := BoxShape3D.new()
				b.size = Vector3(0.5, 0.72, 1.0)
				rim.shape = b
				rim.position = pos + Vector3(cos(a) * 4.22, 0.36, sin(a) * 4.22)
				rim.rotation.y = -a
				body.add_child(rim)
		_:
			cs.free()
			return
	body.add_child(cs)


# ------------------------------------------------------------------ fallbacks
static func _fallback(world: CityWorld, p: Dictionary) -> Node3D:
	var n := Node3D.new()
	match p.type:
		"fountain":
			_fountain(world, n)
		_:
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.5, 1, 0.5)
			mi.mesh = b
			mi.position.y = 0.5
			n.add_child(mi)
	return n


static func _fountain(world: CityWorld, n: Node3D) -> void:
	var stone: BaseMaterial3D = world.mat("curb", Color(1.3, 1.25, 1.18)).duplicate()
	# lathe profiles (radius, height), from outside/bottom inwards: hollow basins
	var basin := [Vector2(4.55, 0.0), Vector2(4.45, 0.62), Vector2(4.4, 0.72), Vector2(4.05, 0.72),
		Vector2(4.0, 0.62), Vector2(3.95, 0.08), Vector2(0.0, 0.08)]
	var column := [Vector2(0.62, 0.08), Vector2(0.55, 0.3), Vector2(0.36, 0.45), Vector2(0.3, 1.6),
		Vector2(0.42, 1.95), Vector2(0.0, 1.95)]
	var bowl := [Vector2(0.3, 1.95), Vector2(0.9, 2.12), Vector2(1.3, 2.3), Vector2(1.34, 2.44),
		Vector2(1.2, 2.46), Vector2(1.16, 2.3), Vector2(0.0, 2.24)]
	var spout := [Vector2(0.16, 2.24), Vector2(0.12, 2.6), Vector2(0.2, 2.72), Vector2(0.09, 2.82), Vector2(0.0, 2.84)]
	for prof in [basin, column, bowl, spout]:
		var mi := MeshInstance3D.new()
		mi.mesh = _lathe(prof, 40)
		mi.material_override = stone
		n.add_child(mi)
	# still water in both basins
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://assets/shaders/water.gdshader")
	for w in [[3.98, 0.52], [1.18, 2.4]]:
		var water := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = w[0]
		wm.bottom_radius = w[0]
		wm.height = 0.02
		wm.radial_segments = 40
		wm.rings = 1
		wm.cap_bottom = false
		water.mesh = wm
		water.position.y = w[1]
		water.material_override = wmat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(water)
	# water spilling over the upper bowl rim down into the basin
	var curtain := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.36
	cm.bottom_radius = 1.5
	cm.height = 2.42 - 0.52
	cm.radial_segments = 40
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	curtain.mesh = cm
	curtain.position.y = (2.42 + 0.52) * 0.5
	var fall := ShaderMaterial.new()
	fall.shader = load("res://assets/shaders/fountain_fall.gdshader")
	curtain.material_override = fall
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(curtain)
	# jet from the spout
	var spray := GPUParticles3D.new()
	spray.amount = 160 if GameState.quality >= 2 else 90
	spray.lifetime = 0.9
	spray.position.y = 2.84
	spray.visibility_aabb = AABB(Vector3(-2, -3, -2), Vector3(4, 5, 4))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 2.6
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	spray.process_material = pm
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.09
	drop.radial_segments = 6  # many droplets: keep them cheap
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.88, 0.95, 1.0, 0.6)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.05
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	spray.draw_pass_1 = drop
	n.add_child(spray)


## Revolves a (radius, height) profile around the Y axis into a mesh.
static func _lathe(profile: Array, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var p := [Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x), Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x),
				Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x), Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)]
			st.set_uv(Vector2(float(k) / segs, a.y))
			st.add_vertex(p[0])  # clockwise seen from outside = front face in Godot
			st.add_vertex(p[1])
			st.add_vertex(p[2])
			st.add_vertex(p[0])
			st.add_vertex(p[2])
			st.add_vertex(p[3])
	st.index()
	st.generate_normals()
	return st.commit()
