class_name AnimHelper
extends RefCounted
## Finds the AnimationPlayer in an imported model and maps generic names
## ("idle", "walk", "run", "jump", ...) to whatever the asset calls them.

var player: AnimationPlayer
var _map := {}
var _current := ""


func _init(model: Node, wanted: Dictionary) -> void:
	## wanted: {"idle": ["idle", "idle_a"], "walk": ["walk"], ...} - keywords, first match wins
	player = _find_player(model)
	if player == null:
		return
	var names := player.get_animation_list()
	for key in wanted:
		for kw in wanted[key]:
			var hit := _match(names, kw)
			if hit != "":
				_map[key] = hit
				break
	for key in ["idle", "walk", "run", "swim", "fly"]:
		if _map.has(key):
			var a := player.get_animation(_map[key])
			if a:
				a.loop_mode = Animation.LOOP_LINEAR


func has(key: String) -> bool:
	return _map.has(key)


func play(key: String, blend: float = 0.2, speed: float = 1.0) -> void:
	if player == null:
		return
	if not _map.has(key):
		if key == "run" and _map.has("walk"):
			key = "walk"
			speed *= 1.9  # no run clip: faster walk cycle
		elif _map.has("idle"):
			key = "idle"
		else:
			player.speed_scale = 0.0  # no idle clip: freeze in the current pose
			_current = key
			return
	if _current == key and player.is_playing():
		player.speed_scale = speed
		return
	_current = key
	player.speed_scale = speed
	player.play(_map[key], blend)


func names() -> PackedStringArray:
	return player.get_animation_list() if player else PackedStringArray()


static func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_player(c)
		if r:
			return r
	return null


static func _match(names: PackedStringArray, kw: String) -> String:
	kw = kw.to_lower()
	for n in names:  # exact (ignoring library prefix) first
		var short := n.get_slice("/", n.get_slice_count("/") - 1).to_lower()
		if short == kw:
			return n
	for n in names:
		var short := n.get_slice("/", n.get_slice_count("/") - 1).to_lower()
		if short.ends_with("|" + kw) or short.ends_with("_" + kw):
			return n
	for n in names:
		if kw in n.to_lower():
			return n
	return ""
