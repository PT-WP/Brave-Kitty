extends Control
## Title screen.

var _starting := false


func _ready() -> void:
	# a picture, not a live 3D city: building the whole map here made the app
	# start with a long black screen on phones
	add_child(LoadingScreen.background(0.3))
	GameState.preload_assets()

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	add_child(row)


	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	row.add_child(vb)
	var title := Label.new()
	title.text = "BraveKitty"
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Color(1, 0.72, 0.3))
	title.add_theme_constant_override("outline_size", 22)
	title.add_theme_color_override("font_outline_color", Color(0.35, 0.15, 0.05))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "Eine mutige Katze erobert Stadt & Park"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	vb.add_child(sub)
	var play := Button.new()
	play.text = "Spielen"
	play.add_theme_font_size_override("font_size", 48)
	play.custom_minimum_size = Vector2(340, 0)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(_on_play)
	vb.add_child(play)
	var music := Button.new()
	music.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	music.add_theme_font_size_override("font_size", 26)
	music.text = _music_text()
	music.pressed.connect(func() -> void:
		GameState.set_music(not GameState.music_on)
		music.text = _music_text())
	var opts := HBoxContainer.new()
	opts.alignment = BoxContainer.ALIGNMENT_CENTER
	opts.add_theme_constant_override("separation", 16)
	vb.add_child(opts)
	opts.add_child(music)
	var gfx := Button.new()
	gfx.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gfx.add_theme_font_size_override("font_size", 26)
	gfx.text = tr("Grafik: %s") % tr(GameState.QUALITY_NAMES[GameState.quality])
	gfx.pressed.connect(func() -> void:
		GameState.set_quality((GameState.quality + 1) % 4)
		gfx.text = tr("Grafik: %s") % tr(GameState.QUALITY_NAMES[GameState.quality]))
	opts.add_child(gfx)
	var fps := Button.new()
	fps.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fps.add_theme_font_size_override("font_size", 26)
	fps.text = "FPS: An" if GameState.show_fps else "FPS: Aus"
	fps.pressed.connect(func() -> void:
		GameState.set_show_fps(not GameState.show_fps)
		fps.text = "FPS: An" if GameState.show_fps else "FPS: Aus")
	opts.add_child(fps)
	var lang := Button.new()
	lang.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lang.add_theme_font_size_override("font_size", 26)
	lang.text = tr("Sprache: %s") % Translations.LANGUAGES[GameState.language]
	lang.pressed.connect(func() -> void:
		GameState.set_language("en" if GameState.language == "de" else "de")
		get_tree().reload_current_scene())
	opts.add_child(lang)
	if GameState.quality_notice != "":
		var note := Label.new()
		note.text = GameState.quality_notice
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 20)
		note.add_theme_color_override("font_color", Color(1, 0.6, 0.4))
		vb.add_child(note)
		GameState.quality_notice = ""
	var ver := Label.new()
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	ver.add_theme_font_size_override("font_size", 18)
	ver.position = Vector2(16, 10)
	add_child(ver)
	var hs := Label.new()
	hs.text = tr("Highscore: %d") % GameState.highscore
	hs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hs.add_theme_font_size_override("font_size", 32)
	hs.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	vb.add_child(hs)
	var help := Label.new()
	help.text = "Joystick links: laufen  •  rechts wischen: umschauen  •  Pfote: springen  •  Krallen: kratzen  •  Zähne: beißen  •  Tropfen/Häufchen: Pipi & Kacke\nEnergie sinkt langsam: Fische, Dosenfutter & Streicheln füllen sie auf – leer = 10 s Nickerchen.\nStill sitzen = Passanten kommen zum Streicheln, nichts tun = Kitty döst und tankt Energie. Pipi & Kacke vertreiben Leute und Hunde!\nDer Hund will nur spielen – bleib bei ihm! Kratzen oder Beißen macht ihn kurz sauer. Zu viel Ärger mit Passanten ruft den Tierfänger.\nAuf Autos achten!"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 15)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 1160
	vb.add_child(help)
	var credits := Label.new()
	credits.text = "Entwickler: Paul Treubrodt  •  Figuren-Skelette: Quaternius (CC0)"
	credits.add_theme_font_size_override("font_size", 13)
	credits.modulate = Color(1, 1, 1, 0.75)
	credits.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	credits.offset_top = -26
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(credits)
	var lic := Button.new()
	lic.text = "Lizenzen"
	lic.add_theme_font_size_override("font_size", 18)
	lic.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	lic.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lic.pressed.connect(_show_licenses)
	add_child(lic)


## Licence texts of the game, the font, Godot and the libraries inside it.
func _show_licenses() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var text := RichTextLabel.new()
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.scroll_active = true
	text.add_theme_font_size_override("normal_font_size", 16)
	text.text = _license_text()
	vb.add_child(text)
	var close := Button.new()
	close.text = "Schließen"
	close.add_theme_font_size_override("font_size", 26)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(panel.queue_free)
	vb.add_child(close)
	add_child(panel)


func _license_text() -> String:
	var t := "BraveKitty\nCopyright (c) 2027 Paul Treubrodt. MIT License.\nhttps://github.com/PT-WP/Brave-Kitty\n\n"
	t += "Character skeletons and animations: Quaternius (CC0 1.0)\n"
	t += "Shop sign font: Baloo 2, Ek Type (SIL Open Font License 1.1)\n"
	t += "Data Reverse and TS Treppenlifte: names and logos belong to their owners.\n\n"
	t += "Godot Engine, https://godotengine.org/license\n\n" + Engine.get_license_text() + "\n\nThird-party components in Godot\n\n"
	for c: Dictionary in Engine.get_copyright_info():
		t += str(c.name) + "\n"
		for p: Dictionary in c.parts:
			for who: String in p.copyright:
				t += "  (c) " + who + "\n"
			t += "  License: " + str(p.license) + "\n"
	var all := Engine.get_license_info()
	for l: String in all:
		t += "\n\n" + l + "\n\n" + str(all[l])
	return t


func _music_text() -> String:
	return "Musik: An" if GameState.music_on else "Musik: Aus"


func _on_play() -> void:
	if _starting:
		return
	_starting = true
	Sfx.play("meow", 0.05)
	add_child(LoadingScreen.new())
	# make sure the loading picture is on screen before the build blocks
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	GameState.finish_preload()
	get_tree().change_scene_to_file("res://scenes/game.tscn")
