class_name Pedestrian3D
extends Node3D
## Pedestrian walking the sidewalks, zebra crossings and park paths on the tile
## grid. Reacts to the cat: can be scratched / bitten (flees or gets angry),
## pets the cat when it sits next to them. With catcher = true it is the
## animal-control officer who hunts the cat when the "Ärger" level is high.

signal petted(p: Pedestrian3D)

enum S { WALK, STAND, FLEE, ANGRY, PET, STUNNED, LEAVE, APPROACH }

const WALK_SPEED := 1.25
const FLEE_SPEED := 3.6
const ANGRY_SPEED := 3.3
const CATCHER_SPEED := 4.3
const KICK_DIST := 0.65
const SHOUTS := ["Aua!", "Hey!", "Böse Katze!", "Iiih!", "Lass das!", "Au, meine Wade!"]
const ANGRY_SHOUTS := ["Na warte!", "Du Mistvieh!", "Komm her!"]
const PET_SHOUTS := ["Oh, wie süß!", "Na du?", "Miez miez!", "Feines Kätzchen!"]
const YUCK_SHOUTS := {
	"pee": ["Iiih!", "Iiih, Pipi!", "Igitt, mein Bein!", "Bäh, alles nass!"],
	"poop": ["Iiih!", "Iiih, Kacke!", "Igitt, Katzenkacke!", "Bäh, das stinkt!"],
}
const STEP_SHOUTS := {
	"pee": ["Iiih, nasse Füße!", "Igitt, eine Pfütze!"],
	"poop": ["Iiih, reingetreten!", "Kacke am Schuh, igitt!"],
}
const NOTICE_SHOUTS := ["Oh, eine Katze!", "Na, du Süße?", "Miez miez, komm her!"]
## Only one passer-by at a time walks over to pet the resting cat.
static var approaching: Pedestrian3D
const CATCHER_SHOUTS := ["Tierfänger! Stehen bleiben!", "Hab dich gleich!", "Ab ins Tierheim!"]

var layout: CityLayout
var player: Player3D
var state := S.WALK
var timer := 0.0
var catcher := false
var grumpy := false
var female := false
var anim: AnimHelper
var cell := Vector2i.ZERO
var _next := Vector2i.ZERO
var _dir := Vector2i.RIGHT
var _offset := Vector2.ZERO
var _immune := 0.0
var _pet_time := 0.0
var _pet_cd := 0.0
var _bubble: Label3D
var _model: Node3D
var _anim_active := true
var _anim_time := 0.0  ## phones: clip time not played yet
var _dist := 0.0  ## to the cat, refreshed by _update_lod
var _body_mesh: MeshInstance3D
var _path: Array[Vector2i] = []
var _repath := 0.0
var _far_check := randf() * 0.5
var _far := false
var _skipped := 0.0
const FAR := 40.0
const HIDE_MOBILE := 65.0  ## phones: not drawn at all beyond this
var _anim_lock := 0.0
var _stains := {}  ## kind -> stain node on the leg / shoe
var _noticed := false  ## already decided whether to come over to the resting cat
var _pet_pose: PetPose  ## procedural crouch + stroking, faded in while petting
const PET_DIST := 0.6  ## crouches this far from the cat's centre


func _play_once(key: String, time: float) -> void:
	if anim and anim.has(key):
		anim.play(key, 0.1)
		_anim_lock = time


func setup(l: CityLayout, p: Player3D, start: Vector2i, model_index: int, is_catcher := false) -> void:
	layout = l
	player = p
	cell = start
	_next = start
	catcher = is_catcher
	_offset = Vector2(randf_range(-0.28, 0.28), randf_range(-0.28, 0.28))
	position = _cell_pos(start)
	var def: Dictionary = Models.CATCHER if catcher else Models.PEDS[model_index % Models.PEDS.size()] if Models.PEDS.size() > 0 else {}
	female = def.get("female", randf() < 0.5)
	_model = Models.instance(def) if not def.is_empty() else null
	if _model == null:
		_model = Models.fallback_human(Color.from_hsv(randf(), 0.5, 0.7), catcher)
	add_child(_model)
	if def.has("outfit"):
		ToyPerson.apply(_model, def.outfit)
	anim = AnimHelper.new(_model, def.get("anims", {}))
	if anim.player:
		ToyPerson.strip_fingers(anim.player)
		if GameState.mobile:
			anim.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_body_mesh = _model.find_child("ToyPerson", true, false)
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if not catcher and not sks.is_empty() and (sks[0] as Skeleton3D).find_bone("Hips") >= 0:
		_pet_pose = PetPose.new()
		_pet_pose.body = self
		_pet_pose.influence = 0.0
		sks[0].add_child(_pet_pose)
	grumpy = not catcher and randf() < 0.22
	if catcher:
		state = S.ANGRY
		_add_net()


func _ready() -> void:
	_bubble = Label3D.new()
	_bubble.font_size = 56
	_bubble.pixel_size = 0.0045
	_bubble.outline_size = 14
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.position.y = 2.05
	_bubble.visible = false
	_bubble.no_depth_test = true
	add_child(_bubble)
	if catcher:
		say(CATCHER_SHOUTS.pick_random(), Color(1, 0.5, 0.3))
	timer = randf_range(0.0, 2.0)
	_pick_next()


func _add_net() -> void:
	var pole := Models.part(_model, CylinderMesh.new(), Vector3(0.46, 1.0, -0.35), Models.mat(Color(0.25, 0.25, 0.28), 0.5, 0.6), Vector3(0.03, 0.75, 0.03))
	pole.rotation.x = -1.0
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.23
	var r := Models.part(_model, ring, Vector3(0.46, 1.55, -1.0), Models.mat(Color(0.3, 0.3, 0.3), 0.5, 0.6))
	r.rotation.x = 0.6
	var net := SphereMesh.new()
	net.radius = 0.2
	net.height = 0.3
	var nm := Models.mat(Color(0.9, 0.9, 0.85, 0.45))
	nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Models.part(_model, net, Vector3(0.46, 1.45, -1.05), nm)


# ------------------------------------------------------------------ interaction API
func is_active() -> bool:
	return state != S.LEAVE and visible


## The cat attacks. Returns points (0 = no effect).
func take_attack(from: Vector3, kind: String) -> int:
	if state == S.LEAVE:
		return 0
	if catcher:
		state = S.STUNNED
		timer = 3.0
		say("Au! Das gibt Ärger!", Color(1, 0.6, 0.3))
		Sfx.play("ouch_m", 0.1)
		_play_once("hit", 0.55)
		return 30
	if kind in ["pee", "poop"]:
		return _yuck(kind, YUCK_SHOUTS[kind].pick_random(), 35 if kind == "pee" else 45)
	if _immune > 0.0:
		say("Lass mich!", Color(1, 1, 1))
		return 0
	_immune = 14.0
	Sfx.play("ouch_f" if female else "ouch_m", 0.12)
	if anim and anim.has("hit"):
		_play_once("hit", 0.5)
	else:
		_hop()
	if grumpy and randf() < 0.75:
		state = S.ANGRY
		timer = 3.5
		say(ANGRY_SHOUTS.pick_random(), Color(1, 0.35, 0.25))
	else:
		state = S.FLEE
		timer = 4.5
		say(SHOUTS.pick_random() if kind != "bite" else "Die hat mich gebissen!", Color(1, 0.85, 0.4))
	return 25 if kind == "scratch" else 30


## Hit by pee / poop: shouts, gets a stain on the leg and runs off disgusted.
func _yuck(kind: String, shout: String, points: int) -> int:
	if _stains.has(kind) and _immune > 0.0:
		return 0
	_immune = maxf(_immune, 6.0)
	add_stain(kind)
	say(shout, Color(0.95, 0.85, 0.3) if kind == "pee" else Color(0.85, 0.6, 0.35))
	Sfx.play("ouch_f" if female else "ouch_m", 0.15, -3.0)
	_hop()
	if approaching == self:
		approaching = null
	state = S.FLEE
	timer = 4.0
	return points


## Walked into a puddle / poop the cat left behind.
func step_in(kind: String) -> int:
	if state in [S.LEAVE, S.PET] or catcher:
		return 0
	return _yuck(kind, STEP_SHOUTS[kind].pick_random(), 20)


## Puts a pee (wet, on the shin) or poop (on the shoe) stain on the right leg.
func add_stain(kind: String) -> void:
	if _stains.has(kind):
		return
	var skel: Skeleton3D = null
	var found := _model.find_children("*", "Skeleton3D", true, false)
	if not found.is_empty():
		skel = found[0]
	var bone := "LowerLeg.R" if kind == "pee" else "Foot.R"
	var holder: Node3D
	if skel and skel.find_bone(bone) >= 0:
		var ba := BoneAttachment3D.new()
		ba.bone_name = bone
		skel.add_child(ba)
		holder = ba
	else:
		holder = Node3D.new()
		holder.position = Vector3(0.1, 0.35 if kind == "pee" else 0.08, 0)
		_model.add_child(holder)
	var stain := Node3D.new()
	stain.visible = false
	holder.add_child(stain)
	if kind == "pee":
		var m := Mess3D.pee_material().duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.75, 0.6, 0.1, 0.6)
		Models.part(stain, Models.sphere(1.0), Vector3(0, 0.14, 0), m, Vector3(0.078, 0.12, 0.078))
	else:
		for i in 3:
			Models.part(stain, Models.sphere(0.025 + i * 0.006), Vector3(randf_range(-0.04, 0.04), 0.02 + i * 0.015, randf_range(-0.05, 0.05)), Mess3D.poop_material())
	_stains[kind] = stain
	# bones can carry their own scale: wait for the posed transform, then undo it
	await get_tree().process_frame
	if is_instance_valid(stain):
		var gs := holder.global_basis.get_scale()
		stain.scale = Vector3(1.0 / gs.x, 1.0 / gs.y, 1.0 / gs.z) * global_basis.get_scale()
		stain.visible = true


## True while an angry pedestrian / the catcher reaches the cat.
func touches_player() -> bool:
	if state != S.ANGRY or not player.alive:
		return false
	return _flat(player.global_position - global_position).length() < KICK_DIST


func on_hit_player() -> void:
	if catcher:
		say("Hab dich!", Color(1, 0.5, 0.3))
		state = S.LEAVE
		timer = 6.0
	else:
		say("Und tschüss!", Color(1, 0.6, 0.4))
		state = S.WALK
		_pick_next()


func give_up() -> void:
	if state == S.LEAVE:
		return
	state = S.LEAVE
	timer = 10.0
	say("Mist, entwischt!", Color(1, 0.8, 0.5))


func say(text: String, color := Color.WHITE, time := 1.8) -> void:
	_bubble.text = text
	_bubble.modulate = color
	_bubble.visible = true
	_bubble.scale = Vector3.ONE * 0.3
	var tw := _bubble.create_tween()
	tw.tween_property(_bubble, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(time)
	tw.tween_callback(func(): _bubble.visible = false)


func _hop() -> void:
	var tw := _model.create_tween()
	tw.tween_property(_model, "position:y", 0.25, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(_model, "position:y", 0.0, 0.18).set_ease(Tween.EASE_IN)


# ------------------------------------------------------------------ movement
func _process(delta: float) -> void:
	_update_lod(delta)
	if GameState.mobile and _anim_active and anim and anim.player:
		# every frame close by, ~15x per second further away
		_anim_time += delta
		if _dist < 14.0 or _anim_time > 0.066:
			anim.player.advance(_anim_time)
			_anim_time = 0.0
	# far away strollers think and move only ~8x per second
	_skipped += delta
	if _far and state in [S.WALK, S.STAND] and _skipped < 0.12:
		return
	delta = _skipped
	_skipped = 0.0
	_immune = maxf(0.0, _immune - delta)
	_pet_cd = maxf(0.0, _pet_cd - delta)
	timer -= delta
	var to_cat := _flat(player.global_position - global_position)
	var vel := Vector3.ZERO
	match state:
		S.WALK:
			if _try_pet(to_cat, delta) or _try_approach(to_cat):
				return
			vel = _follow_grid(WALK_SPEED, delta, false)
			if timer <= 0.0:
				timer = randf_range(9.0, 22.0)
				if randf() < 0.3 and layout.kind(cell) != CityLayout.G.ZEBRA_X and layout.kind(cell) != CityLayout.G.ZEBRA_Y:
					state = S.STAND
					timer = randf_range(2.0, 5.0)
		S.STAND:
			if _try_pet(to_cat, delta) or _try_approach(to_cat):
				return
			if timer <= 0.0:
				state = S.WALK
				timer = randf_range(9.0, 22.0)
		S.APPROACH:
			# walks over to the resting cat to pet it
			if not player.alive or player.get_move_speed() > 0.5 or to_cat.length() > 9.0 or timer <= 0.0:
				state = S.WALK
				approaching = null
				_pet_cd = 15.0
			elif to_cat.length() > 0.8:
				vel = to_cat.normalized() * WALK_SPEED
			else:
				approaching = null
				_start_pet()
				return
		S.PET:
			_face(to_cat, delta)
			if to_cat.length() > PET_DIST + 0.05:
				vel = to_cat.normalized() * minf(WALK_SPEED * 0.7, (to_cat.length() - PET_DIST) * 4.0)
			if timer <= 0.0 or to_cat.length() > 1.6:
				state = S.WALK
				_pet_cd = 25.0
		S.FLEE:
			vel = _follow_grid(FLEE_SPEED, delta, true)
			if timer <= 0.0:
				state = S.WALK
				timer = randf_range(9.0, 22.0)
		S.ANGRY:
			vel = _chase(CATCHER_SPEED if catcher else ANGRY_SPEED, delta)
			if not catcher and (timer <= 0.0 or not player.alive):
				state = S.WALK
				say("Pff.", Color(1, 1, 1))
		S.STUNNED:
			_model.rotation.z = sin(timer * 20.0) * 0.08
			if timer <= 0.0:
				_model.rotation.z = 0.0
				state = S.ANGRY
		S.LEAVE:
			vel = _follow_grid(WALK_SPEED * 1.3, delta, true) if catcher else Vector3.ZERO
			if timer <= 0.0:
				queue_free()
				return
	if _anim_lock > 0.0 and state != S.PET:
		vel *= 0.15  # stagger while the hit reaction plays
	position += vel * delta
	# never walk through the fountain basin (also covers approach / chase / offsets)
	var m := Map3D.to_map(position)
	var pm := layout.push_out_of_fountain(m)
	if pm != m:
		var w := Map3D.to_world(pm, position.y)
		position.x = w.x
		position.z = w.z
	position.y = move_toward(position.y, CityWorld.ground_y(position), delta * 2.0)
	if vel.length() > 0.05 and state != S.PET:
		_face(vel, delta)
	_update_pet_pose(delta, to_cat)
	_anim_lock -= delta
	if anim and _anim_lock <= 0.0:
		if vel.length() > 2.0:
			anim.play("run", 0.2, vel.length() / 3.8)
		elif vel.length() > 0.1:
			anim.play("walk", 0.2, vel.length() / WALK_SPEED)
		else:
			anim.play("idle", 0.3)


func _try_pet(to_cat: Vector3, delta: float) -> bool:
	# the cat sits still next to a friendly pedestrian -> gets petted
	if grumpy or _pet_cd > 0.0 or to_cat.length() > 1.2 or player.get_move_speed() > 0.3 or not player.alive:
		_pet_time = 0.0
		return false
	_pet_time += delta
	if _pet_time < 1.2:
		return false
	_pet_time = 0.0
	_start_pet()
	return true


func _start_pet() -> void:
	state = S.PET
	timer = 4.5
	say(tr(PET_SHOUTS.pick_random()) + " ♥", Color(1, 0.6, 0.75))
	petted.emit(self)
	if _pet_pose == null:
		_play_once("wave", 2.4)


## Crouch down and stroke the cat while petting; stand up again afterwards.
func _update_pet_pose(delta: float, to_cat: Vector3) -> void:
	if _pet_pose == null:
		return
	var want := 1.0 if state == S.PET and to_cat.length() < PET_DIST + 0.2 and timer > 0.6 else 0.0
	_pet_pose.influence = move_toward(_pet_pose.influence, want, delta * (2.5 if want > 0.0 else 2.0))
	_pet_pose.active = _pet_pose.influence > 0.0
	if _pet_pose.active:
		var lying: bool = player.napping or player.asleep
		_pet_pose.low = move_toward(_pet_pose.low, 1.0 if lying else 0.0, delta * 2.0)
		_pet_pose.target = player.global_position + Vector3.UP * lerpf(0.28, 0.20, _pet_pose.low)
		_pet_pose.stroke_axis = -player.global_basis.z


## Passing by a cat that sits still: sometimes comes over to pet it.
func _try_approach(to_cat: Vector3) -> bool:
	if player.still_time < 1.5:
		_noticed = false
		return false
	if _noticed or grumpy or catcher or _pet_cd > 0.0 or _stains.size() > 0 or to_cat.length() > 6.0:
		return false
	if approaching != null and is_instance_valid(approaching):
		return false
	_noticed = true  # decide once per resting period
	if randf() > 0.6:
		return false
	approaching = self
	state = S.APPROACH
	timer = 10.0
	say(NOTICE_SHOUTS.pick_random(), Color(1, 0.75, 0.85))
	return true


func _follow_grid(speed: float, delta: float, flee: bool) -> Vector3:
	# wait at the kerb while the cars have green
	if not flee and _is_zebra(_next) and not _is_zebra(cell) and not Car3D.peds_walk():
		return Vector3.ZERO
	var goal := _cell_pos(_next)
	var to := _flat(goal - position)
	if to.length() < 0.12:
		cell = _next
		_pick_next(flee)
		goal = _cell_pos(_next)
		to = _flat(goal - position)
	return to.normalized() * minf(speed, to.length() / maxf(delta, 0.001))


func _pick_next(flee := false) -> void:
	var opts: Array[Vector2i] = []
	for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var c: Vector2i = cell + d
		if _walkable(c, flee):
			opts.append(d)
	if opts.is_empty():
		_next = cell
		return
	var pick: Vector2i
	if flee:
		var away := Map3D.to_map(global_position) - Map3D.to_map(player.global_position)
		var best := -INF
		for d in opts:
			var score := Vector2(d).dot(away.normalized()) + randf() * 0.4
			if score > best:
				best = score
				pick = d
	else:
		var back := -_dir
		if opts.has(_dir) and randf() < 0.75:
			pick = _dir
		else:
			var fwd := opts.filter(func(d): return d != back)
			pick = fwd.pick_random() if not fwd.is_empty() else back
	_dir = pick
	_next = cell + pick


func _is_zebra(c: Vector2i) -> bool:
	var k := layout.kind(c)
	return k == CityLayout.G.ZEBRA_X or k == CityLayout.G.ZEBRA_Y


func _walkable(c: Vector2i, wide: bool) -> bool:
	if not layout.in_bounds(c) or layout.in_fountain(c):
		return false
	var k := layout.kind(c)
	var G := CityLayout.G
	if k in [G.SIDEWALK, G.PLAZA, G.PATH, G.ZEBRA_X, G.ZEBRA_Y]:
		return true
	return wide and k in [G.GRASS, G.GRASS2, G.FLOWERS, G.SAND]


func _chase(speed: float, delta: float) -> Vector3:
	var to := _flat(player.global_position - global_position)
	if to.length() < 4.0:
		return to.normalized() * speed
	# grid path (BFS) around buildings and water, refreshed twice a second
	_repath -= delta
	if _repath <= 0.0 or _path.is_empty():
		_repath = 0.5
		_path = _bfs(Vector2i(Map3D.to_map(global_position).floor()), Vector2i(player.map_pos().floor()))
	while not _path.is_empty() and _flat(_cell_pos(_path[0], false) - position).length() < 0.4:
		_path.pop_front()
	if _path.is_empty():
		return to.normalized() * speed
	return _flat(_cell_pos(_path[0], false) - position).normalized() * speed


func _bfs(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var steps := 0
	while not queue.is_empty() and steps < 2500:
		steps += 1
		var c: Vector2i = queue.pop_front()
		if c == to:
			break
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var n: Vector2i = c + d
			if prev.has(n) or not layout.in_bounds(n):
				continue
			var k := layout.kind(n)
			if (k in [CityLayout.G.WATER, CityLayout.G.YARD] or layout.in_fountain(n)) and n != to:
				continue
			prev[n] = c
			queue.append(n)
	var out: Array[Vector2i] = []
	if not prev.has(to):
		return out
	var cur := to
	while cur != from:
		out.push_front(cur)
		cur = prev[cur]
	return out


func _cell_pos(c: Vector2i, with_offset := true) -> Vector3:
	return Map3D.to_world(Vector2(c) + Vector2(0.5, 0.5) + (_offset if with_offset else Vector2.ZERO))


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0, 1))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## Pause the skeleton animation of far away pedestrians (cheap on phones).
func _update_lod(delta: float) -> void:
	_far_check -= delta
	if _far_check > 0.0:
		return
	_far_check = 0.5
	var d := global_position.distance_to(player.global_position)
	_dist = d
	var near := d < (30.0 if GameState.mobile else FAR)
	_far = not near
	if GameState.mobile and not catcher:
		visible = d < HIDE_MOBILE
		if _body_mesh:
			_body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < 22.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if anim == null or anim.player == null:
		return
	if near != _anim_active:
		_anim_active = near
		anim.player.active = near
