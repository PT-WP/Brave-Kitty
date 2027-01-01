class_name TrafficSignals
extends Node3D
## Working signal heads on the traffic-light poles at the zebra crossings
## (the pole model has no switchable lamps): a car signal for each road
## direction, a pedestrian signal facing across the road, and stop lines on
## the road. Lamps share one material per colour, switched with Car3D.phase().

const LAMP_R := 0.095
const STOP_LINE := 4.4  ## metres from the crossing centre
const LANE_OFF := 1.5  ## lane centre from the road centre

var _mats := {}  ## "red" / "yellow" / "green" / "ped_red" / "ped_green" -> StandardMaterial3D
var _last := -1


func setup(layout: CityLayout) -> void:
	for key in ["red", "yellow", "green", "ped_red", "ped_green"]:
		_mats[key] = _lamp_mat(key)
	var housing := StandardMaterial3D.new()
	housing.albedo_color = Color("57526a")
	housing.roughness = 0.5
	housing.metallic = 0.3
	for p in layout.props:
		if p.type != "traffic_light":
			continue
		var pos := Map3D.to_world(p.pos)
		var to_road := Vector3(sin(p.rot), 0, cos(p.rot))
		var along := Vector3(cos(p.rot), 0, -sin(p.rot))
		# car signals for both directions of travel, on the pole
		for s in [1.0, -1.0]:
			_head(pos + along * s * 0.16 + to_road * 0.05 + Vector3.UP * 2.35, along * s, ["red", "yellow", "green"], 0.27, housing)
		# pedestrian signal looking across the road
		_head(pos + to_road * 0.16 + Vector3.UP * 1.95, to_road, ["ped_red", "ped_green"], 0.25, housing)
	# stop lines, one per approaching lane
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.92, 0.92, 0.9)
	line_mat.roughness = 0.8
	for cr in Car3D.CROSSINGS:
		var c := Map3D.to_world(cr)
		var horizontal: bool = cr.y < 15.0 or cr.y > 45.0  # north / south road runs along X
		var axis := Vector3.RIGHT if horizontal else Vector3.BACK
		for s in [1.0, -1.0]:
			var travel: Vector3 = -axis * s  # cars coming towards the crossing from side s
			var right := travel.cross(Vector3.UP).normalized()
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(0.35, 2.7) if horizontal else Vector2(2.7, 0.35)
			mi.mesh = pm
			mi.material_override = line_mat
			mi.position = c + axis * s * STOP_LINE + right * LANE_OFF + Vector3.UP * (CityWorld.ROAD_Y + 0.025)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	MeshBaker.bake_by_material(self)
	_apply(Car3D.phase())


func _process(_delta: float) -> void:
	var ph := Car3D.phase()
	var key := ph * 2 + (1 if Car3D.peds_walk() else 0)
	if key != _last:
		_apply(ph)
		_last = key


func _apply(ph: int) -> void:
	var P := Car3D.Phase
	_switch(_mats.red, ph == P.RED or ph == P.RED_YELLOW)
	_switch(_mats.yellow, ph == P.YELLOW or ph == P.RED_YELLOW)
	_switch(_mats.green, ph == P.GREEN)
	var walk := Car3D.peds_walk()
	_switch(_mats.ped_green, walk)
	_switch(_mats.ped_red, not walk)


func _switch(m: StandardMaterial3D, on: bool) -> void:
	var base: Color = m.get_meta("color")
	m.albedo_color = base if on else base.darkened(0.82)
	m.emission_energy_multiplier = 0.3 if on else 0.0


func _lamp_mat(key: String) -> StandardMaterial3D:
	var col: Color = {"red": Color(1.0, 0.12, 0.08), "yellow": Color(1.0, 0.68, 0.05), "green": Color(0.15, 1.0, 0.45),
		"ped_red": Color(1.0, 0.12, 0.08), "ped_green": Color(0.15, 1.0, 0.45)}[key]
	var m := StandardMaterial3D.new()
	m.set_meta("color", col)
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # also keeps Cartoon off: switched at runtime
	return m


## Housing with lamps stacked top to bottom, facing `face` (world, horizontal).
func _head(at: Vector3, face: Vector3, lamps: Array, spacing: float, housing: Material) -> void:
	var head := Node3D.new()
	head.basis = Basis.looking_at(-face, Vector3.UP)  # local +Z = face
	head.position = at
	add_child(head)
	var h := spacing * lamps.size() + 0.08
	var box := MeshInstance3D.new()
	box.mesh = ToyProps.rounded_slab(Vector2(0.34, h + 0.04), 0.2, 0.13)
	box.position.z = -0.1
	box.material_override = housing
	head.add_child(box)
	for i in lamps.size():
		var y := (float(lamps.size() - 1) * 0.5 - i) * spacing
		var lamp := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = LAMP_R
		cm.bottom_radius = LAMP_R
		cm.height = 0.02
		cm.radial_segments = 16
		lamp.mesh = cm
		lamp.rotation.x = PI / 2
		lamp.position = Vector3(0, y, 0.105)
		lamp.material_override = _mats[lamps[i]]
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(lamp)
		# little visor over each lamp
		var visor := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.24, 0.015, 0.12)
		visor.mesh = vm
		visor.position = Vector3(0, y + LAMP_R + 0.02, 0.16)
		visor.material_override = housing
		head.add_child(visor)
