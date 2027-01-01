class_name Pickup3D
extends Node3D
## Collectible in 3D (fish, snack = can of cat food): spins, bobs, glows; respawns.

const RESPAWN := {"fish": 18.0, "snack": 22.0}

var entity_id := 0
var kind := "fish"
var active := true
var one_shot := false  ## dropped items vanish instead of respawning
var _timer := 0.0
var _vis: Node3D
var _t := 0.0
static var _ring_mesh: CylinderMesh
static var _ring_mat: StandardMaterial3D


func setup(k: String, at_map: Vector2) -> void:
	kind = k
	position = Map3D.to_world(at_map)
	position.y = CityWorld.ground_y(position)


func _ready() -> void:
	entity_id = GameState.new_id()
	_vis = Node3D.new()
	add_child(_vis)
	match kind:
		"fish":
			var m := Models.mat(Color(0.55, 0.7, 0.85), 0.25, 0.7)
			m.emission_enabled = true
			m.emission = Color(0.2, 0.35, 0.5)
			Models.part(_vis, Models.sphere(0.1), Vector3.ZERO, m, Vector3(0.7, 1.0, 2.2))
			var tail := Models.part(_vis, PrismMesh.new(), Vector3(0, 0, 0.27), m, Vector3(0.03, 0.18, 0.14))
			tail.rotation.x = -PI / 2
			Models.part(_vis, Models.sphere(0.02), Vector3(0.05, 0.03, -0.15), Models.mat(Color(0.05, 0.05, 0.05)))
			Models.part(_vis, Models.sphere(0.02), Vector3(-0.05, 0.03, -0.15), Models.mat(Color(0.05, 0.05, 0.05)))
		"snack":
			var can := CylinderMesh.new()
			can.top_radius = 0.09
			can.bottom_radius = 0.09
			can.height = 0.16
			var lm := Models.mat(Color(0.9, 0.2, 0.25), 0.35, 0.3)
			lm.emission_enabled = true
			lm.emission = Color(0.35, 0.05, 0.05)
			Models.part(_vis, can, Vector3.ZERO, lm)
			var lid := CylinderMesh.new()
			lid.top_radius = 0.085
			lid.bottom_radius = 0.09
			lid.height = 0.02
			Models.part(_vis, lid, Vector3(0, 0.09, 0), Models.mat(Color(0.85, 0.85, 0.88), 0.2, 0.9))
	MeshBaker.bake(_vis, [], "pickup_" + kind).visibility_range_end = 45.0
	_vis.position.y = 0.3
	_t = randf() * TAU
	# soft glow ring on the ground so pickups are visible from afar
	if _ring_mesh == null:
		_ring_mesh = CylinderMesh.new()
		_ring_mesh.top_radius = 0.3
		_ring_mesh.bottom_radius = 0.3
		_ring_mesh.height = 0.01
		_ring_mesh.radial_segments = 24
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_color = Color(1, 0.9, 0.4, 0.35)
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.material_override = _ring_mat
	ring.visibility_range_end = 45.0
	ring.position.y = 0.02
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func collect() -> void:
	active = false
	visible = false
	_timer = RESPAWN[kind]


func _process(delta: float) -> void:
	if not active:
		_timer -= delta
		if _timer <= 0.0:
			active = true
			visible = true
			scale = Vector3.ONE * 0.1
			create_tween().tween_property(self, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	_t += delta
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 2100.0:
		return  # too small to see
	_vis.rotation.y = _t * 2.0
	_vis.position.y = 0.3 + sin(_t * 3.0) * 0.06
