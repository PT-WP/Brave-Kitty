class_name ToyBird
extends Node3D
## Round ducks and pigeons: body, head and two wings, the meshes shared by all
## birds of the same look. Faces -Z, feet at y = 0. Posed by Duck3D / Pigeon3D.

const DARK := Color("2d2233")
const ORANGE := Color("ffae4a")

var _head: Node3D
var _wings: Array[Node3D] = []


## look: "drake", "hen", "white" (ducks) or "pigeon", "dove" (pigeons)
static func create(look: String) -> ToyBird:
	var b := ToyBird.new()
	var pigeon := look in ["pigeon", "dove"]
	b.add_child(MeshBaker.shared("bird_%s_body" % look, func(n: Node3D) -> void: _body(n, look)))
	b._head = Node3D.new()
	b._head.position = Vector3(0, 0.155, -0.060) if pigeon else Vector3(0, 0.20, -0.125)
	b._head.add_child(MeshBaker.shared("bird_%s_head" % look, func(n: Node3D) -> void: _head_parts(n, look)))
	b.add_child(b._head)
	for s: float in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(s * 0.058, 0.155, -0.015) if pigeon else Vector3(s * 0.100, 0.195, -0.02)
		w.add_child(MeshBaker.shared("bird_%s_wing%d" % [look, int(s)], func(n: Node3D) -> void: _wing(n, look, s)))
		b.add_child(w)
		b._wings.append(w)
		w.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if GameState.mobile:
		for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 42.0  # a few pixels by then
	return b


## flap: wing angle in radians (0 = folded), peck 0..1: head down to the ground.
func pose(flap: float, peck := 0.0, bob := 0.0) -> void:
	_head.rotation.x = -peck * 1.5
	_head.position.z = (-0.060 if _wings[0].position.x > -0.08 else -0.125) - bob
	# folded wings are short and broad, spread ones long and slim
	var k := clampf(flap, 0.0, 1.0)
	for i in 2:
		_wings[i].rotation.z = flap * (1.0 if i else -1.0)
		_wings[i].scale = Vector3(1.0, 1.0 + k * 1.1, 1.0 - k * 0.35)


static func _palette(look: String) -> Dictionary:
	match look:
		"drake": return {"body": Color("dcd6d8"), "chest": Color("b0785c"), "head": Color("58b98a"), "wing": Color("bdb4bd"), "tip": Color("6f9be0"), "ring": Color.WHITE}
		"hen": return {"body": Color("d8ab7e"), "chest": Color("e3bd93"), "head": Color("c99768"), "wing": Color("bd8c60"), "tip": Color("6f9be0")}
		"white": return {"body": Color("fffaf2"), "chest": Color("fffdf8"), "head": Color("fffaf2"), "wing": Color("f4e9de"), "tip": Color("f4e9de")}
		"dove": return {"body": Color("faf4f2"), "chest": Color("fbe6e2"), "head": Color("faf4f2"), "wing": Color("eee2e4"), "tip": Color("d9c8d2"), "ring": Color("f3c6d2")}
	return {"body": Color("a9b4cf"), "chest": Color("c5b3d6"), "head": Color("8492b8"), "wing": Color("bcc6dd"), "tip": Color("6c7599"), "ring": Color("8fcfb4")}


static func _body(n: Node3D, look: String) -> void:
	var c := _palette(look)
	if look in ["pigeon", "dove"]:
		ToyCat.blob(n, Vector3(0, 0.115, 0.005), Vector3(0.064, 0.064, 0.096), c.body, 20)
		ToyCat.blob(n, Vector3(0, 0.122, -0.040), Vector3(0.058, 0.062, 0.058), c.chest, 18)
		ToyCat.blob(n, Vector3(0, 0.122, 0.105), Vector3(0.036, 0.015, 0.056), c.tip, 14)
		for s: float in [-1.0, 1.0]:
			ToyCat.blob(n, Vector3(s * 0.026, 0.034, -0.004), Vector3(0.008, 0.034, 0.008), Color("f58f95"), 8)
			ToyCat.blob(n, Vector3(s * 0.026, 0.007, -0.016), Vector3(0.017, 0.007, 0.024), Color("f58f95"), 10)
		return
	ToyCat.blob(n, Vector3(0, 0.155, 0.01), Vector3(0.112, 0.098, 0.172), c.body, 24)
	ToyCat.blob(n, Vector3(0, 0.168, -0.075), Vector3(0.098, 0.096, 0.095), c.chest, 20)
	var tail := ToyCat.blob(n, Vector3(0, 0.212, 0.168), Vector3(0.048, 0.024, 0.062), c.wing, 14)
	tail.rotation.x = -0.6
	for s: float in [-1.0, 1.0]:
		ToyCat.blob(n, Vector3(s * 0.048, 0.045, 0.01), Vector3(0.011, 0.040, 0.011), ORANGE, 8)
		ToyCat.blob(n, Vector3(s * 0.050, 0.010, -0.018), Vector3(0.034, 0.010, 0.046), ORANGE, 12)


static func _head_parts(n: Node3D, look: String) -> void:
	var c := _palette(look)
	var pigeon := look in ["pigeon", "dove"]
	# in duck size, scaled down for the pigeon
	var k := 0.62 if pigeon else 1.0
	ToyCat.blob(n, Vector3(0, 0.045, 0.010) * k, Vector3(0.052, 0.085, 0.052) * k, c.head, 16)  # neck
	if c.has("ring"):
		ToyCat.blob(n, Vector3(0, 0.022, 0.008) * k, Vector3(0.060, 0.018, 0.060) * k, c.ring, 16)
	var h := Vector3(0, 0.125, -0.012) * k
	ToyCat.blob(n, h, Vector3(0.078, 0.074, 0.078) * k, c.head, 22)
	if pigeon:
		ToyCat.blob(n, h + Vector3(0, -0.014, -0.088) * k, Vector3(0.016, 0.014, 0.036) * k, Color("6b6480"), 10)
		ToyCat.blob(n, h + Vector3(0, 0.002, -0.076) * k, Vector3(0.017, 0.012, 0.014) * k, Color.WHITE, 10)
	else:
		ToyCat.blob(n, h + Vector3(0, -0.020, -0.088), Vector3(0.044, 0.013, 0.050), ORANGE, 16)
		ToyCat.blob(n, h + Vector3(0, -0.033, -0.078), Vector3(0.036, 0.010, 0.040), ORANGE.darkened(0.12), 14)
	for s: float in [-1.0, 1.0]:
		var e := h + Vector3(s * 0.056, 0.018, -0.046) * k
		ToyCat.blob(n, e, Vector3(0.017, 0.021, 0.017) * k, DARK, 14)
		ToyCat.blob(n, e + Vector3(s * 0.008, 0.008, -0.012) * k, Vector3(0.0065, 0.007, 0.0065) * k, Color.WHITE, 8)
		ToyCat.blob(n, h + Vector3(s * 0.062, -0.020, -0.036) * k, Vector3(0.011, 0.010, 0.014) * k, (c.head as Color).lerp(Color("ff8f98"), 0.55), 10)


static func _wing(n: Node3D, look: String, s: float) -> void:
	var c := _palette(look)
	if look in ["pigeon", "dove"]:
		ToyCat.blob(n, Vector3(s * 0.004, -0.034, 0.030), Vector3(0.014, 0.042, 0.082), c.wing, 16)
		ToyCat.blob(n, Vector3(s * 0.006, -0.036, 0.082), Vector3(0.013, 0.024, 0.042), c.tip, 12)
	else:
		ToyCat.blob(n, Vector3(s * 0.010, -0.040, 0.035), Vector3(0.024, 0.060, 0.120), c.wing, 18)
		ToyCat.blob(n, Vector3(s * 0.016, -0.044, 0.085), Vector3(0.022, 0.034, 0.055), c.tip, 12)
