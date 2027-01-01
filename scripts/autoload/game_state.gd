extends Node
## Central game state: score, energy, highscore, input actions and UI theme.
## Kept in one place so a future multiplayer server can own this state.

signal score_changed(score: int)
signal energy_changed(energy: float, max_energy: float)
## Energy reached 0: the cat falls asleep for a while.
signal exhausted

const SAVE_PATH := "user://save.cfg"
const SETTINGS_VERSION := 1
const MAX_ENERGY := 100.0
## Energy per second while standing / at full run (100 lasts ~5 min resp. ~3.3 min).
const DRAIN_IDLE := 0.33
const DRAIN_RUN := 0.5

var score := 0
var energy := MAX_ENERGY
var _highscore_dirty := false
var highscore := 0
var playing := false
var stats := {"fish": 0, "snack": 0, "duck": 0}
## "Ärger" (wanted level) 0..5: rises when the cat attacks people.
var heat := 0.0
signal heat_changed(level: int)
var music_on := true
var show_fps := false
## "de" or "en"; follows the device until the player picks one in the menu.
var language := ""
var _language_chosen := false
## Graphics quality: 0 = low, 1 = medium, 2 = high, 3 = ultra (desktop / top phones)
var quality := 1 if OS.has_feature("mobile") else 3
const QUALITY_NAMES := ["Niedrig", "Mittel", "Hoch", "Ultra"]
## Phones get a lighter profile per tier: no SDFGI / volumetric fog, a pixel budget
## for the 3D resolution, the Mobile renderer, plus a dynamic resolution guard.
var mobile := OS.has_feature("mobile")
## Max. internal 3D pixels per tier on phones (a Pixel 10 Pro XL screen alone is ~4 Mpx).
const MOBILE_PIXEL_BUDGET := [0.6e6, 0.9e6, 1.3e6, 1.8e6]
## Crash guard: set while a 3D world is starting; still set at the next launch =
## that run died (driver crash / freeze), so the quality drops one tier.
var _guard_quality := -1
## Shown once in the menu after the crash guard lowered the quality.
var quality_notice := ""
var _next_id := 1


func _ready() -> void:
	Translations.install()
	_load()
	_setup_input()
	get_tree().root.theme = _build_theme()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if _guard_quality >= 0:  # left normally, not a crash: must reach the disk
			_guard_quality = -1
			_save()
		flush()


## Big assets loaded in the background while the menu is open; the references
## keep them cached for the world build.
const PRELOAD := ["res://assets/models/people/man_business_suit.glb", "res://assets/models/people/woman_casual.glb",
	"res://assets/models/people/man_casual_tshirt.glb", "res://assets/models/people/woman_green_dress.glb",
	"res://assets/models/people/man_hoodie.glb", "res://assets/models/people/man_farmer_overalls.glb",
	"res://assets/models/people/man_beach_tanktop.glb", "res://assets/models/people/woman_punk.glb"]
var _preloaded := {}


func preload_assets() -> void:
	for p: String in PRELOAD:
		if not _preloaded.has(p) and ResourceLoader.load_threaded_request(p) == OK:
			_preloaded[p] = null


func finish_preload() -> void:
	for p: String in _preloaded:
		if _preloaded[p] == null:
			_preloaded[p] = ResourceLoader.load_threaded_get(p)


func new_id() -> int:
	_next_id += 1
	return _next_id


func start_game() -> void:
	score = 0
	energy = MAX_ENERGY
	stats = {"fish": 0, "snack": 0, "duck": 0}
	heat = 0.0
	heat_changed.emit(0)
	playing = true
	score_changed.emit(score)
	energy_changed.emit(energy, MAX_ENERGY)


func add_score(points: int) -> void:
	if not playing:
		return
	score += points
	score_changed.emit(score)
	if score > highscore:
		highscore = score
		_highscore_dirty = true


## Changes the energy; emits `exhausted` when it runs out.
func add_energy(amount: float) -> void:
	if not playing:
		return
	var before := energy
	energy = clampf(energy + amount, 0.0, MAX_ENERGY)
	if energy != before:
		energy_changed.emit(energy, MAX_ENERGY)
	if energy <= 0.0 and before > 0.0:
		exhausted.emit()


## Saves a new highscore (called on pause, menu, restart and app close).
func flush() -> void:
	if _highscore_dirty:
		_highscore_dirty = false
		_save()


func heat_level() -> int:
	return int(floor(heat + 0.001))


func add_heat(amount: float) -> void:
	var before := heat_level()
	heat = clampf(heat + amount, 0.0, 5.0)
	if heat_level() != before:
		heat_changed.emit(heat_level())


func set_music(on: bool) -> void:
	music_on = on
	_save()


func set_show_fps(on: bool) -> void:
	show_fps = on
	_save()


func set_language(lang: String) -> void:
	language = lang
	_language_chosen = true
	TranslationServer.set_locale(lang)
	_save()


func set_quality(q: int) -> void:
	quality = clampi(q, 0, 3)
	_save()


## Apply the quality level to a viewport (render scale, MSAA).
func apply_quality(vp: Viewport) -> void:
	vp.scaling_3d_scale = render_scale(vp)
	if mobile:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR  # the Mobile renderer has no FSR
		# even frames: the 120 Hz screens would otherwise show an uneven rhythm
		Engine.max_fps = 60
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][quality]
	else:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]


## 3D render scale for this tier; on phones capped so the internal resolution
## stays within MOBILE_PIXEL_BUDGET.
func render_scale(vp: Viewport) -> float:
	var s: float = [0.7, 0.85, 1.0, 1.0][quality]
	if mobile:
		var px := float(vp.get_visible_rect().size.x * vp.get_visible_rect().size.y)
		var win := DisplayServer.window_get_size()
		px = maxf(px, float(win.x * win.y))
		if px > 0.0:
			s = minf(s, sqrt(MOBILE_PIXEL_BUDGET[quality] / px))
	return clampf(s, 0.4, 1.0)


## Called when a 3D world starts building; cleared after it ran for a while.
func arm_crash_guard() -> void:
	if not mobile or _guard_quality >= 0:
		return
	_guard_quality = quality
	_save()
	get_tree().create_timer(20.0, true, false, true).timeout.connect(func() -> void:
		_guard_quality = -1
		_save())


func _load() -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(SAVE_PATH) == OK
	language = str(cfg.get_value("settings", "language", ""))
	_language_chosen = Translations.LANGUAGES.has(language)
	if not _language_chosen:
		language = Translations.device_language()
	TranslationServer.set_locale(language)
	if loaded:
		highscore = int(cfg.get_value("player", "highscore", 0))
		music_on = bool(cfg.get_value("settings", "music", true))
		show_fps = bool(cfg.get_value("settings", "show_fps", false))
		quality = clampi(int(cfg.get_value("settings", "quality", quality)), 0, 3)
		if mobile and int(cfg.get_value("settings", "version", 0)) < SETTINGS_VERSION:
			# up to 0.9.4 leaving the app while it loaded counted as a crash and
			# lowered the quality each time: start over once from the default
			quality = 1
			_save()
			return
		var crashed := int(cfg.get_value("settings", "guard_quality", -1))
		if crashed >= 0 and crashed == quality and quality > 0:
			quality -= 1
			quality_notice = tr("Das Spiel ist mit Grafik \"%s\" abgestürzt – jetzt auf \"%s\" gestellt.") % [tr(QUALITY_NAMES[crashed]), tr(QUALITY_NAMES[quality])]
			_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "highscore", highscore)
	cfg.set_value("settings", "version", SETTINGS_VERSION)
	cfg.set_value("settings", "music", music_on)
	cfg.set_value("settings", "show_fps", show_fps)
	cfg.set_value("settings", "quality", quality)
	if _language_chosen:
		cfg.set_value("settings", "language", language)
	cfg.set_value("settings", "guard_quality", _guard_quality)
	cfg.save(SAVE_PATH)


func _setup_input() -> void:
	var map := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"pounce": [KEY_SPACE, KEY_SHIFT],
		"attack": [KEY_E, KEY_F, KEY_ENTER],
		"bite": [KEY_Q, KEY_R],
		"pee": [KEY_T, KEY_1],
		"poop": [KEY_G, KEY_2],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _build_theme() -> Theme:
	var t := Theme.new()
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.7
	t.default_font = font
	t.default_font_size = 30
	t.set_color("font_outline_color", "Label", Color(0.15, 0.08, 0.05, 0.85))
	t.set_constant("outline_size", "Label", 8)
	t.set_color("font_color", "Label", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.95, 0.58, 0.22)
	normal.set_corner_radius_all(22)
	normal.set_border_width_all(4)
	normal.border_color = Color(1, 1, 1, 0.9)
	normal.content_margin_left = 34
	normal.content_margin_right = 34
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	normal.shadow_color = Color(0, 0, 0, 0.3)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.66, 0.3)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.82, 0.45, 0.15)
	pressed.shadow_offset = Vector2(0, 1)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_outline_color", "Button", Color(0.45, 0.2, 0.05))
	t.set_constant("outline_size", "Button", 6)
	t.set_font_size("font_size", "Button", 36)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.12, 0.2, 0.28, 0.88)
	panel.set_corner_radius_all(28)
	panel.set_border_width_all(4)
	panel.border_color = Color(1, 1, 1, 0.5)
	panel.content_margin_left = 40
	panel.content_margin_right = 40
	panel.content_margin_top = 28
	panel.content_margin_bottom = 28
	t.set_stylebox("panel", "PanelContainer", panel)
	return t
