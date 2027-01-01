class_name MeshBaker
## Merges many small coloured parts into one mesh with vertex colours, i.e. one
## draw call instead of dozens (phones are limited by draw calls, not pixels).

static var _cache := {}


## Replaces all mesh parts below `root` (not descending into `keep`) by a single
## mesh. Parts must have plain materials without textures. With a `key` the
## result is shared by all callers using the same key.
static func bake(root: Node3D, keep: Array = [], key := "") -> MeshInstance3D:
	var parts: Array = []
	_collect(root, Transform3D.IDENTITY, keep, parts)
	if parts.is_empty():
		return null
	var mesh: ArrayMesh = _cache.get(key) if key != "" else null
	if mesh == null:
		mesh = _merge(parts, key != "")
		if key != "":
			_cache[key] = mesh
	var shadow: int = (parts[0][0] as MeshInstance3D).cast_shadow
	for p: Array in parts:
		(p[0] as Node).get_parent().remove_child(p[0])
		(p[0] as Node).queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ToyProps.material()
	mi.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	root.add_child(mi)
	return mi


## Instance of the shared mesh `key`; the first call builds it: `build` gets an
## empty node to fill with parts.
static func shared(key: String, build: Callable) -> MeshInstance3D:
	if not _cache.has(key):
		var tmp := Node3D.new()
		build.call(tmp)
		bake(tmp, [], key)
		tmp.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _cache[key]
	mi.material_override = ToyProps.material()
	return mi


## One mesh per material for parts that never move (materials are kept).
static func bake_by_material(root: Node3D) -> void:
	var parts: Array = []
	_collect(root, Transform3D.IDENTITY, [], parts)
	var tools := {}
	for p: Array in parts:
		var mi: MeshInstance3D = p[0]
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if not tools.has(m):
				tools[m] = SurfaceTool.new()
			(tools[m] as SurfaceTool).append_from(mi.mesh, i, p[1])
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	for m: Material in tools:
		var out := MeshInstance3D.new()
		out.mesh = (tools[m] as SurfaceTool).commit()
		out.material_override = m
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(out)


static func _collect(n: Node, xf: Transform3D, keep: Array, out: Array) -> void:
	for c in n.get_children():
		if c in keep or not c is Node3D:
			continue
		var x := xf * (c as Node3D).transform
		_collect(c, x, keep, out)
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			out.append([c, x])


static func _merge(parts: Array, lods: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for p: Array in parts:
		var mi: MeshInstance3D = p[0]
		var xf: Transform3D = p[1]
		var flip := xf.basis.determinant() < 0.0
		var nb := xf.basis.inverse().transposed()
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			var base := v.size()
			var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			v.append_array(xf * sv)
			for q: Vector3 in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
				n.append((nb * q).normalized())
			var part := PackedColorArray()
			part.resize(sv.size())
			part.fill(_colour(mi.get_active_material(i)))
			col.append_array(part)
			var si := PackedInt32Array()
			if a[Mesh.ARRAY_INDEX] != null:
				si = a[Mesh.ARRAY_INDEX]
			else:
				si = PackedInt32Array(range(sv.size()))
			for t in range(0, si.size(), 3):
				idx.append(base + si[t])
				idx.append(base + si[t + (2 if flip else 1)])
				idx.append(base + si[t + (1 if flip else 2)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lod_table(arr) if lods else {})
	return mesh


## Simplified index lists for the distance, for ArrayMesh.add_surface_from_arrays().
static func lod_table(arr: Array) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var out := {}
	for i in im.get_surface_lod_count(0):
		out[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	return out


## Linear colour the toon shader would show for this material.
static func _colour(m: Material) -> Color:
	var t := Cartoon.toon(m)
	if not t is ShaderMaterial:
		return ((m as BaseMaterial3D).albedo_color if m is BaseMaterial3D else Color.WHITE).srgb_to_linear()
	var s := t as ShaderMaterial
	var c: Color = (s.get_shader_parameter("col") as Color).srgb_to_linear()
	if float(s.get_shader_parameter("pastel")) > 0.5:  # same curve as toon.gdshaderinc
		var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
		for k in 3:
			c[k] = clampf(pow(maxf(lerpf(l, c[k], 1.25), 0.0) * 1.4, 0.66) * 0.9 + 0.03, 0.0, 1.0)
	var emi: Variant = s.get_shader_parameter("emi")
	if emi is Color:
		var e := (emi as Color).srgb_to_linear()
		for k in 3:
			c[k] = clampf(c[k] + e[k], 0.0, 1.0)
	return c
