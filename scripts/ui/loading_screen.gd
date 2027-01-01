class_name LoadingScreen
extends CanvasLayer
## Full-screen city picture with "Lädt …": covers the world build and the first
## frames, where the GPU driver still compiles shaders (black / stuttering).

const BG := preload("res://assets/ui/city_bg.jpg")
const MIN_TIME := 0.8
const MAX_TIME := 45.0
const SMOOTH_FRAMES := 10


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(background(0.35))
	var l := Label.new()
	l.text = "Lädt …\nBeim ersten Start dauert es etwas länger."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", 40)
	add_child(l)


## City picture filling the screen, darkened by `shade`.
static func background(shade: float) -> Control:
	var tr := TextureRect.new()
	tr.texture = BG
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.modulate = Color(1.0 - shade, 1.0 - shade, 1.0 - shade)
	return tr


## Returns once the game renders smoothly (shaders are ready) or after MAX_TIME.
func wait_until_smooth() -> void:
	var start := Time.get_ticks_msec()
	var last := start
	var smooth := 0
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		smooth = smooth + 1 if now - last < 120 else 0
		last = now
		var t := (now - start) / 1000.0
		if (smooth >= SMOOTH_FRAMES and t >= MIN_TIME) or t >= MAX_TIME:
			return
