class_name Minimap
extends Control
## GTA-style round minimap: map rotates with the camera, arrow = the cat.

const PX := 4  # texture pixels per tile

var _rect: TextureRect
var _mat: ShaderMaterial
var _arrow: _Arrow


func _ready() -> void:
	custom_minimum_size = Vector2(200, 200)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect = TextureRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/minimap.gdshader")
	_rect.material = _mat
	add_child(_rect)
	_arrow = _Arrow.new()
	_arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arrow)


func set_layout(layout: CityLayout) -> void:
	var n := CityLayout.SIZE
	var lo := CityLayout.LO
	var img := Image.create(n * PX, n * PX, false, Image.FORMAT_RGBA8)
	var G := CityLayout.G
	var colors := {
		G.GRASS: Color(0.45, 0.62, 0.36), G.GRASS2: Color(0.45, 0.62, 0.36), G.FLOWERS: Color(0.47, 0.64, 0.38),
		G.YARD: Color(0.5, 0.58, 0.45), G.PATH: Color(0.78, 0.72, 0.58), G.SAND: Color(0.86, 0.8, 0.6),
		G.SIDEWALK: Color(0.72, 0.72, 0.74), G.PLAZA: Color(0.76, 0.68, 0.6), G.DOCK: Color(0.6, 0.45, 0.3),
		G.WATER: Color(0.3, 0.55, 0.8),
	}
	for y in n:
		for x in n:
			var k := layout.kind(Vector2i(x + lo, y + lo))
			var c: Color = colors.get(k, Color(0.28, 0.28, 0.3))
			img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), c)
	for p in layout.props:
		if p.type == "building":
			var size: Vector2 = p.size
			var r := Rect2i(int((p.pos.x - size.x * 0.5 - lo) * PX) + 1, int((p.pos.y - size.y * 0.5 - lo) * PX) + 1, int(size.x * PX) - 2, int(size.y * PX) - 2)
			img.fill_rect(r, Color(0.55, 0.52, 0.5) if not p.shop else Color(0.62, 0.5, 0.42))
	_rect.texture = ImageTexture.create_from_image(img)
	_mat.set_shader_parameter("zoom", 0.14 * float(CityLayout.N) / CityLayout.SIZE)  # same metres on screen as before the map grew


## cam_yaw: camera yaw; cat_yaw: cat rotation.y; target: map position or null
func update_view(map_pos: Vector2, cam_yaw: float, cat_yaw: float, target: Variant) -> void:
	_mat.set_shader_parameter("center", (map_pos - Vector2.ONE * CityLayout.LO) / CityLayout.SIZE)
	_mat.set_shader_parameter("rot", cam_yaw)
	_mat.set_shader_parameter("has_target", target != null)
	if target != null:
		_mat.set_shader_parameter("target", ((target as Vector2) - Vector2.ONE * CityLayout.LO) / CityLayout.SIZE)
	_arrow.heading = cat_yaw - cam_yaw
	_arrow.queue_redraw()


class _Arrow:
	extends Control
	var heading := 0.0

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array([Vector2(0, -13), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)])
		var xf := Transform2D(-heading, c)
		var outline := PackedVector2Array()
		for p in pts:
			outline.append(xf * (p * 1.25))
		draw_colored_polygon(outline, Color(0.1, 0.05, 0.0))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(xf * p)
		draw_colored_polygon(inner, Color(1.0, 0.62, 0.2))
