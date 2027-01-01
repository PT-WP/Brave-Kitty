class_name Hud
extends CanvasLayer
## In-game overlay: energy, score, quest, touch controls, pause and sleep screen.

signal resume_requested
signal restart_requested
signal menu_requested
signal pause_requested

var joystick: TouchJoystick
var minimap: Minimap
var pounce_button: TouchScreenButton
var claw_button: TouchScreenButton
var bite_button: TouchScreenButton
var pee_button: TouchScreenButton
var poop_button: TouchScreenButton
var _heat_box: HBoxContainer

var _root: Control
var _fps_label: Label
var _fps_time := 0.0
var _fps_frames := 0
var _fps_worst := 0.0
var _energy_bar: ProgressBar
var _energy_fill: StyleBoxFlat
var _energy_label: Label
var _sleep_panel: Control
var _sleep_label: Label
var _sleep_left := 0.0
var _score: Label
var _quest_text: Label
var _quest_progress: Label
var _toast: Label
var _pause_btn: TouchScreenButton
var _arrow: Sprite2D
var _pause_panel: Control
var _toast_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = get_tree().root.theme  # CanvasLayers do not inherit the window theme
	add_child(_root)

	# --- energy + score (top left)
	minimap = Minimap.new()
	minimap.position = Vector2(18, 18)
	_root.add_child(minimap)
	var tl := VBoxContainer.new()
	tl.position = Vector2(232, 16)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tl)
	var eb := _make_energy_bar()
	eb.position = Vector2(18, 222)
	_root.add_child(eb)
	_score = Label.new()
	_score.add_theme_font_size_override("font_size", 34)
	tl.add_child(_score)
	_heat_box = HBoxContainer.new()
	_heat_box.add_theme_constant_override("separation", 0)
	_heat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(_heat_box)
	for i in 5:
		var st := TextureRect.new()
		st.texture = Art.tex("star")
		st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		st.custom_minimum_size = Vector2(30, 30)
		st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_heat_box.add_child(st)
	_heat_box.visible = false

	# --- quest panel (top centre)
	var qc := CenterContainer.new()
	qc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	qc.offset_top = 12
	qc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(qc)
	var qp := PanelContainer.new()
	var qs := StyleBoxFlat.new()
	qs.bg_color = Color(0.1, 0.16, 0.24, 0.72)
	qs.set_corner_radius_all(18)
	qs.content_margin_left = 22
	qs.content_margin_right = 22
	qs.content_margin_top = 8
	qs.content_margin_bottom = 10
	qp.add_theme_stylebox_override("panel", qs)
	qp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qc.add_child(qp)
	var qh := HBoxContainer.new()
	qh.add_theme_constant_override("separation", 12)
	qp.add_child(qh)
	var star := TextureRect.new()
	star.texture = Art.tex("star")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.custom_minimum_size = Vector2(40, 40)
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qh.add_child(star)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", -4)
	qh.add_child(qv)
	_quest_text = Label.new()
	_quest_text.add_theme_font_size_override("font_size", 26)
	qv.add_child(_quest_text)
	_quest_progress = Label.new()
	_quest_progress.add_theme_font_size_override("font_size", 20)
	_quest_progress.add_theme_color_override("font_color", Color(1, 0.86, 0.4))
	qv.add_child(_quest_progress)

	# --- toast (centre)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 46)
	_toast.add_theme_color_override("font_color", Color(1, 0.88, 0.35))
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = -170
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	# --- quest direction arrow
	_arrow = Art.sprite("arrow")
	_arrow.offset = -Vector2(32, 32)
	_arrow.visible = false
	add_child(_arrow)

	# --- touch controls
	joystick = TouchJoystick.new()
	joystick.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(joystick)
	pounce_button = TouchScreenButton.new()
	pounce_button.texture_normal = Art.tex("btn_pounce")
	pounce_button.texture_pressed = Art.tex("btn_pounce_pressed")
	pounce_button.action = "pounce"
	pounce_button.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(pounce_button)
	claw_button = TouchScreenButton.new()
	claw_button.texture_normal = Art.tex("btn_claw")
	claw_button.texture_pressed = Art.tex("btn_claw_pressed")
	claw_button.action = "attack"
	claw_button.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(claw_button)
	bite_button = TouchScreenButton.new()
	bite_button.texture_normal = Art.tex("btn_bite")
	bite_button.texture_pressed = Art.tex("btn_bite_pressed")
	bite_button.action = "bite"
	bite_button.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(bite_button)
	pee_button = _action_button("btn_pee", "pee")
	poop_button = _action_button("btn_poop", "poop")
	_add_charge(pee_button)
	_add_charge(poop_button)
	_pause_btn = TouchScreenButton.new()
	_pause_btn.texture_normal = Art.tex("btn_pause")
	_pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	add_child(_pause_btn)

	# --- pause + game over panels
	_pause_panel = _make_panel("Pause", [["Weiter", resume_requested], ["Neu starten", restart_requested], ["Hauptmenü", menu_requested]])
	_make_sleep_panel()

	get_viewport().size_changed.connect(_layout)
	_layout()
	GameState.energy_changed.connect(_on_energy)
	GameState.score_changed.connect(_on_score)
	GameState.heat_changed.connect(_on_heat)
	QuestManager.quest_changed.connect(_on_quest)
	QuestManager.quest_completed.connect(_on_quest_done)
	_on_energy(GameState.energy, GameState.MAX_ENERGY)
	_on_score(GameState.score)


func _make_panel(title: String, buttons: Array) -> Control:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	holder.add_child(dim)
	holder.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	panel.add_child(vb)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 56)
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.35))
	vb.add_child(t)
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		var sig: Signal = b[1]
		btn.pressed.connect(func() -> void:
			Sfx.play("pickup", 0.0, -6.0)
			sig.emit())
		vb.add_child(btn)
	_root.add_child(holder)
	holder.set_meta("vbox", vb)
	return holder


func show_pause(on: bool) -> void:
	_set_panel(_pause_panel, on)


func _action_button(tex: String, action: String) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.texture_normal = Art.tex(tex)
	b.texture_pressed = Art.tex(tex + "_pressed")
	b.action = action
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(b)
	return b


## Lets a button fill up from the bottom while its action recharges.
func _add_charge(b: TouchScreenButton) -> void:
	var fill := TextureProgressBar.new()
	fill.name = "Charge"
	fill.texture_progress = b.texture_normal
	fill.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
	fill.max_value = 1.0
	fill.step = 0.01  # redraws only when there is something to see
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.visible = false
	b.add_child(fill)


## charge: 0 (just used) to 1 (ready).
func show_charge(b: TouchScreenButton, charge: float) -> void:
	var fill: TextureProgressBar = b.get_node("Charge")
	var charging := charge < 1.0
	if charging:
		fill.value = charge
	if charging == fill.visible:
		return
	fill.visible = charging
	b.self_modulate = Color(0.3, 0.32, 0.4, 0.75) if charging else Color.WHITE
	if not charging:  # ready again: short flash
		b.modulate = Color(1.7, 1.7, 1.7)
		b.create_tween().tween_property(b, "modulate", Color.WHITE, 0.4)


func _make_energy_bar() -> Control:
	_energy_bar = ProgressBar.new()
	_energy_bar.custom_minimum_size = Vector2(200, 34)
	_energy_bar.size = Vector2(200, 34)
	_energy_bar.show_percentage = false
	_energy_bar.max_value = GameState.MAX_ENERGY
	_energy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.14, 0.75)
	bg.set_corner_radius_all(15)
	bg.set_border_width_all(3)
	bg.border_color = Color(1, 1, 1, 0.8)
	_energy_fill = StyleBoxFlat.new()
	_energy_fill.bg_color = Color(0.35, 0.85, 0.3)
	_energy_fill.set_corner_radius_all(12)
	_energy_fill.set_expand_margin_all(-3)
	_energy_bar.add_theme_stylebox_override("background", bg)
	_energy_bar.add_theme_stylebox_override("fill", _energy_fill)
	_energy_label = Label.new()
	_energy_label.text = "Energie"
	_energy_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_energy_label.add_theme_font_size_override("font_size", 22)
	_energy_label.add_theme_constant_override("outline_size", 6)
	_energy_bar.add_child(_energy_label)
	return _energy_bar


func _make_sleep_panel() -> void:
	_sleep_panel = Control.new()
	_sleep_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_panel.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.1, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_panel.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cc.offset_top = 120
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_panel.add_child(cc)
	_sleep_label = Label.new()
	_sleep_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_label.add_theme_font_size_override("font_size", 40)
	_sleep_label.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	cc.add_child(_sleep_label)
	_root.add_child(_sleep_panel)
	_root.move_child(_sleep_panel, 0)  # under quest panel and buttons


## Shows the "Kitty schläft" screen with a countdown (0 hides it).
func show_sleep(seconds: float) -> void:
	_sleep_left = seconds
	_sleep_panel.visible = seconds > 0.0
	_update_sleep_text()
	if seconds > 0.0:
		_sleep_panel.modulate.a = 0.0
		create_tween().tween_property(_sleep_panel, "modulate:a", 1.0, 0.6)


func _update_sleep_text() -> void:
	_sleep_label.text = tr("Keine Energie mehr!\nKitty macht ein Nickerchen … %d") % ceili(_sleep_left)


## Small performance read-out (menu switch "FPS"): frame rate, longest frame of
## the last second, quality tier and 3D resolution.
func _update_fps(delta: float) -> void:
	if _fps_label == null:
		_fps_label = Label.new()
		_fps_label.position = Vector2(20, 262)
		_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fps_label.add_theme_font_size_override("font_size", 20)
		_fps_label.add_theme_constant_override("outline_size", 6)
		add_child(_fps_label)
	_fps_time += delta
	_fps_frames += 1
	_fps_worst = maxf(_fps_worst, delta)
	if _fps_time >= 1.0:
		_fps_label.text = "%d FPS  max %d ms\n%s %d %%" % [roundi(_fps_frames / _fps_time), roundi(_fps_worst * 1000.0),
			tr(GameState.QUALITY_NAMES[GameState.quality]), roundi(get_viewport().scaling_3d_scale * 100.0)]
		_fps_time = 0.0
		_fps_frames = 0
		_fps_worst = 0.0


func _process(delta: float) -> void:
	if GameState.show_fps:
		_update_fps(delta)
	if _sleep_panel.visible and not get_tree().paused:
		_sleep_left = maxf(0.0, _sleep_left - delta)
		_update_sleep_text()
	# blink the bar when energy is low
	if _energy_bar.value < 25.0 and not _sleep_panel.visible:
		_energy_bar.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.006))
	else:
		_energy_bar.modulate.a = 1.0


func _set_panel(p: Control, on: bool) -> void:
	p.visible = on


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	joystick.set_home(Vector2(190, vp.y - 190))
	claw_button.position = Vector2(vp.x - 215, vp.y - 215)
	pounce_button.position = Vector2(vp.x - 210, vp.y - 400)
	pounce_button.scale = Vector2.ONE * 0.8
	bite_button.position = Vector2(vp.x - 395, vp.y - 175)
	bite_button.scale = Vector2.ONE * 0.8
	pee_button.position = Vector2(vp.x - 360, vp.y - 330)
	poop_button.position = Vector2(vp.x - 330, vp.y - 470)
	pee_button.scale = Vector2.ONE * 0.85
	poop_button.scale = Vector2.ONE * 0.85
	_pause_btn.position = Vector2(vp.x - 116, 18)


func toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	_toast.scale = Vector2.ONE
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


## Points the arrow at a world position when it is off screen.
func update_arrow(world_pos: Variant, canvas_xform: Transform2D) -> void:
	if world_pos == null:
		update_arrow_screen(null, false)
	else:
		update_arrow_screen(canvas_xform * (world_pos as Vector2), false)


## Screen position of the quest target (3D: Camera3D.unproject_position).
func update_arrow_screen(screen_pos: Variant, behind: bool) -> void:
	if screen_pos == null or not GameState.playing:
		_arrow.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var sp: Vector2 = screen_pos
	if behind:  # mirror so the arrow points the right way, and force it to the edge
		sp = vp - sp
		sp.y = vp.y * 2.0
	var margin := 70.0
	var inside := sp.x > 0 and sp.y > 0 and sp.x < vp.x and sp.y < vp.y
	if inside:
		_arrow.visible = false
		return
	var center := vp * 0.5
	var dir := (sp - center).normalized()
	var half := vp * 0.5 - Vector2(margin, margin)
	var t := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var pos := center + dir * t
	# keep clear of the quest panel and the pause button
	pos.y = clampf(pos.y, 140.0, vp.y - margin)
	_arrow.position = pos
	_arrow.rotation = dir.angle()
	_arrow.scale = Vector2.ONE * (1.0 + 0.1 * sin(Time.get_ticks_msec() * 0.01))
	_arrow.visible = true


func _on_energy(energy: float, max_energy: float) -> void:
	var before := _energy_bar.value
	if int(before * 4.0) == int(energy * 4.0) and energy > 0.0:
		return  # too small to see, saves redrawing the bar every tick
	_energy_bar.value = energy
	var f := energy / max_energy
	_energy_fill.bg_color = Color(0.9, 0.25, 0.2).lerp(Color(0.95, 0.8, 0.2), clampf(f * 2.5, 0.0, 1.0)).lerp(Color(0.35, 0.85, 0.3), clampf((f - 0.4) * 2.5, 0.0, 1.0))
	if energy - before > 5.0:  # fed: little bounce
		_energy_bar.pivot_offset = _energy_bar.size * 0.5
		var tw := _energy_bar.create_tween()
		tw.tween_property(_energy_bar, "scale", Vector2(1.08, 1.25), 0.1)
		tw.tween_property(_energy_bar, "scale", Vector2.ONE, 0.2)


func _on_score(score: int) -> void:
	_score.text = "%d" % score


func _on_quest(q: Dictionary, progress: int) -> void:
	_quest_text.text = QuestManager.describe(q)
	if q.type == "visit":
		_quest_progress.text = tr("Folge dem Pfeil  •  +%d") % q.score
	else:
		_quest_progress.text = "%d / %d  •  +%d" % [progress, q.count, q.score]


func _on_quest_done(q: Dictionary) -> void:
	var txt := tr("Aufgabe geschafft!  +%d") % q.score
	if q.get("energy", false):
		txt += "  " + tr("+%d Energie") % int(QuestManager.ENERGY_REWARD)
	toast(txt)
	Sfx.play("quest", 0.0)


func _on_heat(level: int) -> void:
	_heat_box.visible = level > 0
	for i in _heat_box.get_child_count():
		var st: TextureRect = _heat_box.get_child(i)
		st.modulate = Color(1, 0.3, 0.25) if i < level else Color(1, 1, 1, 0.25)
	if level > 0:
		var tw := _heat_box.create_tween()
		_heat_box.pivot_offset = Vector2(75, 15)
		tw.tween_property(_heat_box, "scale", Vector2.ONE * 1.3, 0.1)
		tw.tween_property(_heat_box, "scale", Vector2.ONE, 0.2)
