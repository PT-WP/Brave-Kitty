class_name Mess3D
extends Node3D
## What the cat leaves behind: a pee puddle or a little poop pile. Stays on the
## ground for a while (passers-by can step into it) and then fades away.

const LIFETIME := 45.0
const STEP_RADIUS := 0.32

var kind := "pee"
var age := 0.0
## Pedestrians that already stepped into this one (so they shout only once).
var stepped := {}

static var _pee_mat: StandardMaterial3D
static var _poop_mat: StandardMaterial3D


static func pee_material() -> StandardMaterial3D:
	if _pee_mat == null:
		_pee_mat = StandardMaterial3D.new()
		_pee_mat.albedo_color = Color(0.85, 0.72, 0.12, 0.55)
		_pee_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pee_mat.roughness = 0.05
		_pee_mat.metallic_specular = 0.9
	return _pee_mat


static func poop_material() -> StandardMaterial3D:
	if _poop_mat == null:
		_poop_mat = StandardMaterial3D.new()
		_poop_mat.albedo_color = Color(0.3, 0.18, 0.08)
		_poop_mat.roughness = 0.45
	return _poop_mat


func setup(k: String, at: Vector3) -> void:
	kind = k
	position = Vector3(at.x, CityWorld.ground_y(at), at.z)


func _ready() -> void:
	if kind == "pee":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.2
		disc.bottom_radius = 0.2
		disc.height = 0.004
		disc.radial_segments = 20
		var mi := Models.part(self, disc, Vector3(0, 0.012, 0), pee_material().duplicate(), Vector3(1.0, 1.0, randf_range(0.6, 0.85)))
		mi.rotation.y = randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale *= 0.2
		create_tween().tween_property(mi, "scale", Vector3(1.0, 1.0, mi.scale.z / 0.2), 0.8)
	else:
		# three stacked, shrinking blobs: the classic swirl
		for i in 3:
			var r := 0.055 - i * 0.014
			Models.part(self, Models.sphere(r), Vector3(randf_range(-0.01, 0.01), 0.03 + i * 0.045, randf_range(-0.01, 0.01)), poop_material(), Vector3(1.25, 0.75, 1.15))
		scale = Vector3.ONE * 0.2
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	age += delta
	if age > LIFETIME - 3.0:
		var f := clampf((LIFETIME - age) / 3.0, 0.0, 1.0)
		scale = Vector3.ONE * maxf(f, 0.01)
	if age >= LIFETIME:
		queue_free()


## Short yellow stream from the cat's rear (pee) - a few falling droplets.
static func stream(parent: Node3D, from: Vector3, back_dir: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.35
	p.one_shot = false
	p.emitting = true
	p.direction = back_dir.normalized() + Vector3.DOWN * 0.6
	p.spread = 6.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var drop := SphereMesh.new()
	drop.radius = 0.012
	drop.height = 0.024
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = pee_material()
	p.mesh = drop
	parent.add_child(p)
	p.global_position = from
	var tw := p.create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(0.5)
	tw.tween_callback(p.queue_free)
