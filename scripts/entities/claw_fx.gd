class_name ClawFx
## Three glowing claw slashes (or a bite flash) that appear in front of the cat
## and fade out quickly.

static var _mat: StandardMaterial3D


static func spawn(parent: Node3D, at: Vector3, yaw: float, kind: String) -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(1, 1, 1, 0.95)
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.no_depth_test = true
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at
	root.rotation.y = yaw
	var m := _mat.duplicate() as StandardMaterial3D
	if kind == "bite":
		m.albedo_color = Color(1, 0.85, 0.85, 0.95)
		for k in [-1, 1]:  # upper and lower jaw: rows of small teeth
			for i in 4:
				var t := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.05, 0.07, 0.01)
				t.mesh = pm
				t.material_override = m
				t.position = Vector3(-0.09 + i * 0.06, 0.06 * k, 0)
				t.rotation.z = PI if k > 0 else 0.0
				root.add_child(t)
	else:
		for k in [-1, 0, 1]:
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.035, 0.42)
			q.mesh = qm
			q.material_override = m
			q.position = Vector3(k * 0.09, 0, 0)
			q.rotation.z = -0.6
			root.add_child(q)
	root.scale = Vector3.ONE * 0.4
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE * 1.15, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3).set_delay(0.1)
	tw.chain().tween_callback(root.queue_free)
