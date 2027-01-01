class_name Cartoon
extends Node
## The "Knuddelwelt" look. Turns every standard material in the world into the
## pastel toon shader, including things that are spawned later (pickups, messes,
## the catcher ...). Unshaded and hand-written shader materials stay as they are.

## World surface name -> pastel colour (used by CityWorld.mat()).
const PALETTE := {
	"brick_dark": Color("f09a92"), "brick_light": Color("f7bd90"), "plaster": Color("ffffff"), "plaster2": Color("ffffff"),
	"concrete": Color("bccdec"), "sidewalk": Color("eadfe0"), "asphalt": Color("a19db8"), "paving": Color("f3d3bd"),
	"curb": Color("fbf3ec"), "gravel": Color("f3d5a8"), "sand": Color("fae3b2"), "planks": Color("d9a77c"),
}
const GRID := {"sidewalk": 1.5, "paving": 1.0}
## Wall colours for plastered houses.
const WALLS := [Color("ffc2ac"), Color("fdebb4"), Color("b7dff3"), Color("fff6ee"), Color("f8aebd"), Color("c2e6bc"), Color("dccaf3"), Color("ffd59e")]

static var _shaders := {}


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		_late.call_deferred(n.get_instance_id())


func _late(id: int) -> void:
	var n := instance_from_id(id) as GeometryInstance3D
	if n and n.is_inside_tree():
		restyle(n)


static func restyle(g: GeometryInstance3D) -> void:
	if g is Label3D or g is Sprite3D or g is GPUParticles3D or g is CPUParticles3D:
		return
	if g.material_override:
		g.material_override = toon(g.material_override)
	elif g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null:
			return
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is BaseMaterial3D:
				mi.set_surface_override_material(i, toon(m))


## Toon version of a material (remembered on the source, so shared stays shared).
static func toon(m: Material) -> Material:
	if not m is BaseMaterial3D:
		return m
	var b := m as BaseMaterial3D
	if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return m
	if b.has_meta("toon"):
		return b.get_meta("toon")
	var define := ""
	if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		define = "#define TOON_BLEND\n"
	elif b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		define = "#define TOON_SCISSOR\n"
	var out := ShaderMaterial.new()
	out.shader = _shader(["cull_back", "cull_front", "cull_disabled"][b.cull_mode], define)
	out.render_priority = b.render_priority
	if b.albedo_texture:
		out.set_shader_parameter("tex", b.albedo_texture)
	out.set_shader_parameter("col", b.albedo_color)
	out.set_shader_parameter("uv_scale", Vector2(b.uv1_scale.x, b.uv1_scale.y))
	out.set_shader_parameter("vcol", 1.0 if b.vertex_color_use_as_albedo else 0.0)
	out.set_shader_parameter("pastel", 0.0 if b.has_meta("palette") else 1.0)
	out.set_shader_parameter("grid", b.get_meta("grid", 0.0))
	if b.emission_enabled:
		out.set_shader_parameter("emi", b.emission * 0.4)
	b.set_meta("toon", out)
	return out


static func _shader(cull: String, define: String) -> Shader:
	var code := "shader_type spatial;\nrender_mode blend_mix, ambient_light_disabled, %s;\n%s#include \"res://assets/shaders/toon.gdshaderinc\"\n" % [cull, define]
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


## Standard material with an exact palette colour (not shifted towards pastel).
static func palette_mat(c: Color, vertex_colors := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = vertex_colors
	m.set_meta("palette", true)
	return m
