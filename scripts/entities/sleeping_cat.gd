class_name SleepingCat
extends Node3D
## Kitty curled up asleep (same shapes as ToyCat). Faces +Z, i.e. back towards
## the chase camera, and breathes slowly. Player3D fades it in with `amount` (0..1).

var amount := 0.0
var _body: Node3D
var _head: Node3D
var _t := 0.0


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	ToyCat.blob(_body, Vector3(0, 0.095, -0.01), Vector3(0.195, 0.12, 0.165), ToyCat.FUR, 32)
	ToyCat.blob(_body, Vector3(-0.095, 0.085, 0.06), Vector3(0.105, 0.09, 0.095), ToyCat.FUR)  # haunch
	ToyCat.blob(_body, Vector3(0.10, 0.08, 0.04), Vector3(0.095, 0.08, 0.10), ToyCat.FUR)  # shoulder
	ToyCat.blob(_body, Vector3(-0.04, 0.198, -0.03), Vector3(0.045, 0.02, 0.03), ToyCat.WHITE)  # back patch
	ToyCat.blob(_body, Vector3(-0.045, 0.028, 0.155), Vector3(0.05, 0.026, 0.034), ToyCat.WHITE)  # hind paw
	# tail wrapped around the front, white tip under the chin
	for i in 40:
		var k := i / 39.0
		var a := lerpf(PI * 1.02, PI * 0.33, k)
		ToyCat.blob(self, Vector3(cos(a) * 0.205, 0.036 - 0.006 * k, 0.03 + sin(a) * 0.19), Vector3.ONE * lerpf(0.036, 0.026, k),
			ToyCat.WHITE if i > 32 else ToyCat.FUR, 16)
	var h := ToyCat.build_head(self)
	(h.open as Node3D).visible = false
	_head = h.head
	_head.position = Vector3(0.055, 0.108, 0.125)
	_head.rotation = Vector3(0.12, 0.05, -0.16)
	MeshBaker.bake(_body)
	(h.open as Node3D).free()
	MeshBaker.bake(_head)
	MeshBaker.bake(self, [_body, _head])
	visible = false


func _process(delta: float) -> void:
	visible = amount > 0.5
	if not visible:
		return
	_t += delta
	# pops in slightly squashed, then settles
	var k := clampf((amount - 0.5) * 2.0, 0.0, 1.0)
	var pop := 1.0 + sin(k * PI) * 0.12
	scale = Vector3(pop, lerpf(0.7, 1.0, k), pop)
	var b := sin(_t * 1.9)
	_body.scale = Vector3(1.0 + b * 0.012, 1.0 + b * 0.035, 1.0 + b * 0.012)
	_head.position.y = 0.108 + b * 0.003
