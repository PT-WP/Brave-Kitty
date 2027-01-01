class_name Models
## Central list of the 3D model files (CC0, see assets/models/CREDITS.md) and
## their animation keyword mapping. Missing files fall back to simple shapes.

## Pedestrians (filled in once models are chosen; empty -> simple fallback figures)
const _PED_ANIMS := {"idle": ["Idle"], "walk": ["Walk"], "run": ["Run"], "hit": ["HitRecieve"], "wave": ["Wave"]}
static var PEDS: Array = [
	{"path": "res://assets/models/people/man_business_suit.glb", "outfit": "suit", "scale": 0.93, "yaw": PI, "anims": _PED_ANIMS, "female": false},
	{"path": "res://assets/models/people/woman_casual.glb", "outfit": "casual", "scale": 0.9, "yaw": PI, "anims": _PED_ANIMS, "female": true},
	{"path": "res://assets/models/people/man_casual_tshirt.glb", "outfit": "tshirt", "scale": 0.95, "yaw": PI, "anims": _PED_ANIMS, "female": false},
	{"path": "res://assets/models/people/woman_green_dress.glb", "outfit": "dress", "scale": 0.89, "yaw": PI, "anims": _PED_ANIMS, "female": true},
	{"path": "res://assets/models/people/man_hoodie.glb", "outfit": "hoodie", "scale": 0.92, "yaw": PI, "anims": _PED_ANIMS, "female": false},
	{"path": "res://assets/models/people/man_farmer_overalls.glb", "outfit": "overalls", "scale": 0.92, "yaw": PI, "anims": _PED_ANIMS, "female": false},
	{"path": "res://assets/models/people/man_beach_tanktop.glb", "outfit": "beach", "scale": 0.94, "yaw": PI, "anims": _PED_ANIMS, "female": false},
	{"path": "res://assets/models/people/woman_punk.glb", "outfit": "punk", "scale": 0.86, "yaw": PI, "anims": _PED_ANIMS, "female": true},
]
static var CATCHER := {"path": "res://assets/models/people/man_worker_hivis.glb", "outfit": "catcher", "scale": 0.97, "yaw": PI, "anims": _PED_ANIMS, "female": false}

static var _cache := {}


## Instantiates the model, wrapped in a pivot node that applies scale + yaw
## so the model faces -Z. Returns null if the file is missing.
static func instance(def: Dictionary) -> Node3D:
	var path: String = def.path
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _cache[path]
	if ps == null:
		return null
	var pivot := Node3D.new()
	var m: Node3D = ps.instantiate()
	var sc := float(def.get("scale", 1.0))
	var yaw := float(def.get("yaw", 0.0))
	m.scale = Vector3.ONE * sc
	m.rotation.y = yaw
	m.position = Basis(Vector3.UP, yaw) * (def.get("offset", Vector3.ZERO) * sc)
	pivot.add_child(m)
	for n in def.get("hide", []):
		var h := m.find_child(n, true, false)
		if h:
			h.queue_free()
	_enable_shadows(m)
	return pivot


static func _enable_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children():
		_enable_shadows(c)


# ------------------------------------------------------------------ fallbacks
static func mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func part(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale
	mi.material_override = m
	parent.add_child(mi)
	return mi


static func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 16
	s.rings = 8
	return s


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func fallback_human(shirt: Color, is_catcher := false) -> Node3D:
	var n := Node3D.new()
	var skin := mat(Color(0.93, 0.76, 0.62))
	var top := mat(Color(1.0, 0.55, 0.1) if is_catcher else shirt)
	var legs := mat(Color(0.2, 0.22, 0.3))
	var cap := CapsuleMesh.new()
	cap.radius = 0.2
	cap.height = 0.7
	part(n, cap, Vector3(0, 1.2, 0), top, Vector3(1, 1, 0.7))
	var leg := CapsuleMesh.new()
	leg.radius = 0.08
	leg.height = 0.85
	part(n, leg, Vector3(-0.1, 0.43, 0), legs)
	part(n, leg, Vector3(0.1, 0.43, 0), legs)
	part(n, sphere(0.12), Vector3(0, 1.68, 0), skin)
	return n
