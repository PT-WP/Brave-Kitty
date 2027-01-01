class_name BeadChain
extends MultiMeshInstance3D
## Row of soft balls (tails) drawn with a single draw call.

var _sizes := PackedFloat32Array()


func _init(sizes: PackedFloat32Array, colours: PackedColorArray) -> void:
	_sizes = sizes
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 7
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = ball
	multimesh.instance_count = sizes.size()
	for i in sizes.size():
		multimesh.set_instance_color(i, colours[i].srgb_to_linear())
	material_override = ToyProps.material()
	custom_aabb = AABB(Vector3(-0.7, -0.3, -0.7), Vector3(1.4, 1.6, 1.4))


func place(i: int, at: Vector3) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _sizes[i]), at))
