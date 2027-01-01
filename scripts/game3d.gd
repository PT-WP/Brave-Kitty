extends Node3D
## 3D game scene: builds the city, spawns cat, animals, traffic and pickups,
## and resolves interactions. UI (HUD, quests, sounds) is shared with 2D.

const PLAYER_START := Vector2(30.0, 42.6)

var world: CityWorld
var player: Player3D
var rig: CameraRig
var hud: Hud
var ducks: Array[Duck3D] = []
var dogs: Array[Dog3D] = []
var cars: Array[Car3D] = []
var pickups: Array[Pickup3D] = []
var pigeons: Array[Pigeon3D] = []
var peds: Array[Pedestrian3D] = []
var catchers: Array[Pedestrian3D] = []
## Pedestrians per quality tier (Niedrig, Mittel, Hoch, Ultra).
const PED_COUNTS := [40, 56, 72, 84]
const PED_COUNTS_MOBILE := [28, 40, 52, 64]
## Energy: refills from food, lost when hurt. At 0 the cat sleeps SLEEP_TIME seconds.
const ENERGY_FISH := 30.0
const ENERGY_CAN := 25.0
const HURT_DOG := 15.0
const HURT_CAR := 25.0
const HURT_PERSON := 12.0
const ENERGY_POUNCE := 1.5
const ENERGY_ATTACK := 0.8
const ENERGY_BITE := 1.2
const SLEEP_TIME := 10.0
const ENERGY_PET := 15.0
## Energy per second while the idle cat dozes.
const NAP_GAIN := 0.8
const ENERGY_RELIEF := {"pee": 1.5, "poop": 3.0}
## Pee / poop hits everyone this close to the cat ("weapon").
const RELIEF_RANGE := 1.9
var messes: Array[Mess3D] = []
const WAKE_ENERGY := 35.0
const LOW_ENERGY := 25.0
var _low_warned := false
var _shot_mode := false
## Dynamic resolution (phones): lowers the 3D render scale while the frame rate
## is below 50 fps and keeps the step only if it helped.
var _fps_time := 0.0
var _fps_frames := 0
var _scale_target := 1.0
var _fps_before := 0.0  ## fps before the last step down (0 = none pending)
var _scale_before := 1.0
var _adapt_hold := 0.0  ## seconds without further steps down
var _loading := false
var _marker: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	GameState.start_game()
	GameState.apply_quality(get_viewport())
	_scale_target = get_viewport().scaling_3d_scale

	world = CityWorld.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build()

	player = Player3D.new()
	player.position = Map3D.to_world(PLAYER_START)
	world.add_child(player)
	player.set_cat(ToyCat.new())

	rig = CameraRig.new()
	world.add_child(rig)
	rig.target = player
	rig.global_position = player.global_position

	_spawn_ducks()
	_spawn_dogs()
	_spawn_cars()
	_spawn_pickups()
	_spawn_pigeons()
	_spawn_pedestrians()
	_make_marker()
	player.attacked.connect(_on_player_attack)
	player.pounced.connect(func() -> void: GameState.add_energy(-ENERGY_POUNCE))
	player.woke_up.connect(_on_woke_up)
	player.relieved.connect(_on_relieved)
	GameState.exhausted.connect(_on_exhausted)

	hud = Hud.new()
	add_child(hud)
	hud.minimap.set_layout(world.layout)
	hud.pause_requested.connect(_toggle_pause)
	hud.resume_requested.connect(_toggle_pause)
	hud.restart_requested.connect(_restart)
	hud.menu_requested.connect(_to_menu)
	QuestManager.start()
	Sfx.music(true)
	_maybe_shot()
	if not _shot_mode:
		_show_loading()


## Debug: `godot --path . -- --shot=out.png --at=x,y --yaw=deg [--hud=0]` puts the
## cat at map position x,y, turns the camera, saves a screenshot and quits.
## `--energy=N` sets the energy first (0 = test the sleep).
func _maybe_shot() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if not args.has("shot"):
		return
	_shot_mode = true
	if args.has("at"):
		var p := str(args["at"]).split(",")
		player.global_position = Map3D.to_world(Vector2(float(p[0]), float(p[1])), 0.1)
		player.global_position.y += CityWorld.ground_y(player.global_position)
		rig.global_position = player.global_position
	rig.yaw = deg_to_rad(float(args.get("yaw", "0")))
	if args.has("pitch"):
		rig.pitch = deg_to_rad(float(args["pitch"]))
	if args.has("dist"):
		rig.distance = float(args["dist"])
		rig._arm.spring_length = rig.distance
	if args.has("energy"):
		GameState.add_energy(float(args["energy"]) - GameState.energy)
	if str(args.get("hud", "1")) == "0":
		hud.visible = false
	for d in dogs:
		d.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().create_timer(float(args.get("wait", "4"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(args["shot"]))
	get_tree().quit()


# ------------------------------------------------------------------ spawning
func _spawn_ducks() -> void:
	for i in 9:
		var d := Duck3D.new()
		d.setup(world.layout, player, world.layout.random_water_pos() if i < 6 else world.layout.random_shore_pos())
		d.scared.connect(_on_duck_scared)
		world.add_child(d)
		ducks.append(d)


func _spawn_dogs() -> void:
	for start in [Vector2(37.5, 29.5)]:  # just one dog in the park
		var dog := Dog3D.new()
		dog.setup(world.layout, player, start)
		dog.played.connect(_on_dog_played.bind(dog))
		world.add_child(dog)
		dogs.append(dog)


func _spawn_cars() -> void:
	# right-hand traffic: outer lane counter-clockwise, inner lane clockwise (seen from above)
	var outer: Array[Vector2] = [Vector2(10.5, 10.5), Vector2(10.5, 49.5), Vector2(49.5, 49.5), Vector2(49.5, 10.5)]
	var inner: Array[Vector2] = [Vector2(11.5, 11.5), Vector2(48.5, 11.5), Vector2(48.5, 48.5), Vector2(11.5, 48.5)]
	# the outer ring road around the enlarged map, same lane rule
	var r0: int = CityLayout.OUTER_RING[0]
	var r3: int = CityLayout.OUTER_RING[3]
	var ring2_out: Array[Vector2] = [Vector2(r0 + 0.5, r0 + 0.5), Vector2(r0 + 0.5, r3 + 0.5), Vector2(r3 + 0.5, r3 + 0.5), Vector2(r3 + 0.5, r0 + 0.5)]
	var ring2_in: Array[Vector2] = [Vector2(r0 + 1.5, r0 + 1.5), Vector2(r3 - 0.5, r0 + 1.5), Vector2(r3 - 0.5, r3 - 0.5), Vector2(r0 + 1.5, r3 - 0.5)]
	var k := 0
	for lane in [outer, inner, ring2_out, ring2_in]:
		for j in (6 if k < 2 else 7):
			var car := Car3D.new()
			car.setup(lane, j / (6.0 if k < 2 else 7.0) + 0.05 * k, j + k * 6, player)
			world.add_child(car)
			cars.append(car)
		k += 1
	# through traffic: in from a side street, around part of the ring, out again
	var a := CityLayout.LO + 0.2
	var b := CityLayout.HI - 0.2
	# Right-hand traffic: northbound uses the higher x lane, southbound the lower,
	# eastbound the higher row, westbound the lower - same as the ring lanes.
	var routes: Array = [
		[Vector2(39.5, a), Vector2(39.5, 10.5), Vector2(10.5, 10.5), Vector2(10.5, 49.5), Vector2(39.5, 49.5), Vector2(39.5, b)],
		[Vector2(a, 20.5), Vector2(10.5, 20.5), Vector2(10.5, 49.5), Vector2(49.5, 49.5), Vector2(49.5, 20.5), Vector2(b, 20.5)],
		[Vector2(40.5, b), Vector2(40.5, 49.5), Vector2(49.5, 49.5), Vector2(49.5, 10.5), Vector2(40.5, 10.5), Vector2(40.5, a)],
		[Vector2(b, 19.5), Vector2(49.5, 19.5), Vector2(49.5, 10.5), Vector2(10.5, 10.5), Vector2(10.5, 19.5), Vector2(a, 19.5)],
		[Vector2(19.5, a), Vector2(19.5, 10.5), Vector2(10.5, 10.5), Vector2(10.5, 39.5), Vector2(a, 39.5)],
		[Vector2(20.5, b), Vector2(20.5, 49.5), Vector2(49.5, 49.5), Vector2(49.5, 40.5), Vector2(b, 40.5)],
	]

	for i in routes.size():
		var pts: Array[Vector2] = []
		pts.assign(routes[i])
		var car := Car3D.new()
		car.setup(pts, randf() * 0.5, i * 5 + 1, player, false)
		world.add_child(car)
		cars.append(car)
	for c in cars:
		c.others = cars


func _spawn_pedestrians() -> void:
	var cells: Array[Vector2i] = []
	var G := CityLayout.G
	for y in range(CityLayout.LO, CityLayout.HI):
		for x in range(CityLayout.LO, CityLayout.HI):
			var c := Vector2i(x, y)
			if world.layout.kind(c) in [G.SIDEWALK, G.PLAZA, G.PATH] and not world.layout.in_fountain(c) and Map3D.to_world(Vector2(c)).distance_to(player.global_position) > 8.0:
				cells.append(c)
	cells.shuffle()
	for i in mini((PED_COUNTS_MOBILE if GameState.mobile else PED_COUNTS)[GameState.quality], cells.size()):
		var p := Pedestrian3D.new()
		p.setup(world.layout, player, cells[i], i)
		p.petted.connect(_on_petted)
		world.add_child(p)
		peds.append(p)
	Car3D.pedestrians = peds


func _spawn_catcher() -> void:
	var G := CityLayout.G
	for attempt in 60:
		var c := Vector2i(randi_range(CityLayout.LO + 1, CityLayout.HI - 2), randi_range(CityLayout.LO + 1, CityLayout.HI - 2))
		if not world.layout.kind(c) in [G.SIDEWALK, G.PLAZA, G.PATH]:
			continue
		var d := Map3D.to_world(Vector2(c)).distance_to(player.global_position)
		if d < 22.0 or d > 40.0:
			continue
		var p := Pedestrian3D.new()
		p.setup(world.layout, player, c, 0, true)
		world.add_child(p)
		catchers.append(p)
		Sfx.play("siren", 0.0, -2.0)
		hud.toast("Der Tierfänger kommt!")
		return


func _spawn_pickups() -> void:
	for spot in world.layout.fish_spots:
		_add_pickup("fish", spot)
	for spot in world.layout.snack_spots:
		_add_pickup("snack", spot)


func _add_pickup(kind: String, at: Vector2) -> void:
	var p := Pickup3D.new()
	p.setup(kind, at)
	world.add_child(p)
	pickups.append(p)


func _spawn_pigeons() -> void:
	var spots: Array[Vector2] = [Vector2(33, 4), Vector2(35.5, 5.5), Vector2(31.5, 6), Vector2(27.6, 27.5), Vector2(32.6, 32.2), Vector2(27.5, 32.4)]
	for s in spots:
		for i in 2:
			var pg := Pigeon3D.new()
			pg.setup(world.layout, player, Map3D.to_world(s + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))))
			pg.scared.connect(_on_pigeon_scared)
			world.add_child(pg)
			pigeons.append(pg)


func _make_marker() -> void:
	_marker = Node3D.new()
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 12.0
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	beam.position.y = 6.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.2, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(beam)
	var star := Sprite3D.new()
	star.texture = Art.tex("star")
	star.pixel_size = 0.012
	star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	star.position.y = 2.2
	star.name = "Star"
	_marker.add_child(star)
	_marker.visible = false
	world.add_child(_marker)


# ------------------------------------------------------------------ loop
func _adapt_resolution(delta: float) -> void:
	if _loading:
		return
	_fps_time += delta
	_fps_frames += 1
	if _fps_time < 2.0:
		return
	var fps := _fps_frames / _fps_time
	_fps_time = 0.0
	_fps_frames = 0
	_adapt_hold = maxf(0.0, _adapt_hold - 2.0)
	var vp := get_viewport()
	var s := vp.scaling_3d_scale
	if _fps_before > 0.0:
		# the last step down brought nothing: the CPU is the limit, so a blurry
		# picture would be for free - go back and leave it for a while
		if fps < _fps_before * 1.06:
			vp.scaling_3d_scale = _scale_before
			_adapt_hold = 30.0
			_fps_before = 0.0
			return
		_fps_before = 0.0
		_scale_target = s  # it helped: stay there instead of going back and forth
	if fps < 50.0 and s > 0.45 and _adapt_hold <= 0.0:
		_fps_before = fps
		_scale_before = s
		vp.scaling_3d_scale = maxf(0.45, s - (0.15 if fps < 30.0 else 0.08))
	elif fps > 57.0 and s < _scale_target:
		vp.scaling_3d_scale = minf(_scale_target, s + 0.05)


## Covers the first frames (shader compilation) with the loading picture.
func _show_loading() -> void:
	_loading = true
	var ls := LoadingScreen.new()
	add_child(ls)
	hud.visible = false
	get_tree().paused = true
	await ls.wait_until_smooth()
	get_tree().paused = false
	hud.visible = true
	ls.queue_free()
	_loading = false
	hud.toast("Los geht's, BraveKitty!")
	Sfx.play("meow", 0.05)


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move == Vector2.ZERO:
		move = hud.joystick.output
	player.apply_input(move if GameState.playing else Vector2.ZERO, Input.is_action_just_pressed("pounce") and GameState.playing, rig.ground_basis())
	if not GameState.playing:
		return
	if Input.is_action_just_pressed("attack") and player.try_attack("scratch"):
		GameState.add_energy(-ENERGY_ATTACK)
	elif Input.is_action_just_pressed("bite") and player.try_attack("bite"):
		GameState.add_energy(-ENERGY_BITE)
	if Input.is_action_just_pressed("pee"):
		player.try_relieve("pee")
	elif Input.is_action_just_pressed("poop"):
		player.try_relieve("poop")
	hud.show_charge(hud.pee_button, player.relief_charge("pee"))
	hud.show_charge(hud.poop_button, player.relief_charge("poop"))
	_check_steps()
	_drain_energy(_delta)
	var pp := player.global_position
	for d in ducks:
		if d.is_startled(_flat_dist(d.global_position, pp)):
			d.scare()
	for p in pickups:
		if p.active and _flat_dist(p.global_position, pp) < 0.6 and absf(p.global_position.y - pp.y) < 1.0:
			_collect(p)
	for dog in dogs:
		if dog.touches_player():
			dog.on_hit_player()
			if player.hit(dog.global_position):
				_hurt(HURT_DOG)
	for car in cars:
		if car.hits(pp) and player.hit(car.global_position):
			_hurt(HURT_CAR)
	for p in peds + catchers:
		if is_instance_valid(p) and p.touches_player():
			var is_catcher := p.catcher
			p.on_hit_player()
			if player.hit(p.global_position):
				_hurt(HURT_PERSON)
				if is_catcher:
					GameState.add_heat(-5.0)
					hud.toast("Erwischt! Zum Glück entwischt...")
	_update_heat(_delta)
	QuestManager.check_visit(player.map_pos())


func _process(_delta: float) -> void:
	if hud == null:
		return
	if GameState.mobile and not get_tree().paused:
		_adapt_resolution(_delta)
	var target: Variant = QuestManager.target_position()
	hud.minimap.update_view(player.map_pos(), rig.yaw, player.rotation.y, target)
	if target != null:
		_marker.visible = true
		_marker.position = Map3D.to_world(target)
		_marker.position.y = CityWorld.ground_y(_marker.position)
		var star: Node3D = _marker.get_node("Star")
		star.position.y = 2.2 + sin(Time.get_ticks_msec() * 0.004) * 0.2
		var wp := _marker.position + Vector3.UP * 1.5
		var cam := rig.camera
		hud.update_arrow_screen(cam.unproject_position(wp), cam.is_position_behind(wp))
	else:
		_marker.visible = false
		hud.update_arrow_screen(null, false)


## The dog had a play session with the cat: a little score and energy.
func _on_dog_played(dog: Dog3D) -> void:
	GameState.add_score(25)
	GameState.add_energy(5.0)
	QuestManager.report("play", "dog")
	_float_text("Spielen! ♥", dog.global_position + Vector3.UP * 0.9, Color(1, 0.6, 0.8))


# ------------------------------------------------------------------ fighting
func _on_player_attack(kind: String) -> void:
	var pp := player.global_position
	var fwd := -player.global_basis.z
	var best: Node3D = null
	var best_d := 1.6
	var cands: Array = []
	for dog in dogs:
		if not dog.is_gone():
			cands.append(dog)
	for p in peds + catchers:
		if is_instance_valid(p) and p.is_active():
			cands.append(p)
	for d in ducks:
		if d.is_catchable():
			cands.append(d)
	for c in cands:
		var rel: Vector3 = c.global_position - pp
		rel.y = 0
		var dist := rel.length()
		if dist < best_d and (dist < 0.5 or rel.normalized().dot(fwd) > 0.1):
			best = c
			best_d = dist
	if best:
		player.face(best.global_position)
		fwd = -player.global_basis.z
	ClawFx.spawn(world, pp + fwd * 0.45 + Vector3.UP * 0.32, player.rotation.y, kind)
	# swiping at the dog annoys it even when the claws miss
	for dog in dogs:
		if dog != best and _flat_dist(dog.global_position, pp) < 2.4:
			dog.provoke()
	# ... and startles the ducks around
	for d in ducks:
		if d != best and d.is_catchable() and _flat_dist(d.global_position, pp) < Duck3D.SCARE_ATTACK:
			d.scare()
	if best == null:
		return
	if best is Duck3D:
		(best as Duck3D).scare()
		return
	var pts: int = best.take_attack(pp, kind)
	if pts <= 0:
		return
	GameState.add_score(pts)
	_float_text("+%d" % pts, best.global_position + Vector3.UP * 0.6, Color(1, 0.55, 0.4))
	if best is Dog3D:
		QuestManager.report("attack", "dog")
	elif (best as Pedestrian3D).catcher:
		GameState.add_heat(0.3)
	else:
		QuestManager.report("attack", "person")
		GameState.add_heat(1.0)
		if randf() < 0.3:  # dropped some food
			_drop_snack(best.global_position)


func _drop_snack(at: Vector3) -> void:
	var p := Pickup3D.new()
	p.setup("snack", Map3D.to_map(at) + Vector2(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15)))
	p.one_shot = true
	world.add_child(p)
	pickups.append(p)


func _on_petted(p: Pedestrian3D) -> void:
	GameState.add_score(15)
	_feed(ENERGY_PET, player.global_position)
	QuestManager.report("pet", "person")
	GameState.add_heat(-1.0)
	Sfx.play("meow", 0.1, -3.0)
	_float_text("♥", p.global_position + Vector3.UP * 1.4, Color(1, 0.5, 0.7))
	if randf() < 0.35:
		_drop_snack(player.global_position + (-player.global_basis.z) * 0.6)


## Ärger level: decays over time; level 2+ sends animal control.
func _update_heat(delta: float) -> void:
	if GameState.heat > 0.0:
		GameState.add_heat(-delta / 22.0)
	var lvl := GameState.heat_level()
	catchers = catchers.filter(func(c): return is_instance_valid(c))
	var active := catchers.filter(func(c): return c.state != Pedestrian3D.S.LEAVE)
	var want := 0 if lvl < 2 else (1 if lvl < 4 else 2)
	if active.size() < want:
		_spawn_catcher()
	elif lvl == 0:
		for c in active:
			c.give_up()


# ------------------------------------------------------------------ pee & poop
func _on_relieved(kind: String) -> void:
	GameState.add_energy(-ENERGY_RELIEF[kind])
	var back := player.global_basis.z  # the cat faces -Z
	var rear := player.global_position + back * 0.3
	if kind == "pee":
		Mess3D.stream(world, rear + Vector3.UP * 0.12, back)
		Sfx.play("hiss", 0.2, -12.0)
	else:
		Sfx.play("poop", 0.1, -3.0)  # strain, "prrt", plop as the mess lands (0.6 s)
	await get_tree().create_timer(0.35 if kind == "pee" else 0.6, false).timeout
	var m := Mess3D.new()
	m.setup(kind, rear + back * (0.16 if kind == "pee" else 0.1))
	world.add_child(m)
	messes.append(m)
	m.tree_exited.connect(func() -> void: messes.erase(m))
	# the "weapon": everyone close by gets splashed / disgusted
	var pp := player.global_position
	var total := 0
	for p in peds + catchers:
		if is_instance_valid(p) and p.is_active() and _flat_dist(p.global_position, pp) < RELIEF_RANGE:
			var pts: int = p.take_attack(pp, kind)
			if pts > 0:
				total += pts
				_float_text("Iiih!", p.global_position + Vector3.UP * 1.2, Color(0.95, 0.85, 0.35))
				GameState.add_heat(0.5)
	for dog in dogs:
		if _flat_dist(dog.global_position, pp) < RELIEF_RANGE + 0.5:
			var dp: int = dog.take_attack(pp, kind)
			if dp > 0:
				total += dp
				QuestManager.report("attack", "dog")
	for d in ducks:
		if d.is_catchable() and _flat_dist(d.global_position, pp) < RELIEF_RANGE + 1.0:
			d.scare()
	if total > 0:
		GameState.add_score(total)
		_float_text("+%d" % total, pp + Vector3.UP * 0.6, Color(0.95, 0.85, 0.35))


## Passers-by who walk into a puddle or poop.
func _check_steps() -> void:
	for m in messes:
		if not is_instance_valid(m):
			continue
		for p in peds:
			if is_instance_valid(p) and not m.stepped.has(p) and _flat_dist(p.global_position, m.global_position) < Mess3D.STEP_RADIUS:
				m.stepped[p] = true
				var pts: int = p.step_in(m.kind)
				if pts > 0:
					GameState.add_score(pts)
					_float_text("+%d" % pts, p.global_position + Vector3.UP * 1.6, Color(0.95, 0.85, 0.35))


# ------------------------------------------------------------------ energy
func _drain_energy(delta: float) -> void:
	if player.asleep:
		return
	if player.napping:
		GameState.add_energy(NAP_GAIN * delta)
		return
	var run := clampf(player.get_move_speed() / Player3D.RUN_SPEED, 0.0, 1.0)
	GameState.add_energy(-lerpf(GameState.DRAIN_IDLE, GameState.DRAIN_RUN, run) * delta)
	if GameState.energy < LOW_ENERGY and not _low_warned and not player.asleep:
		_low_warned = true
		hud.toast("Hunger! Such Fisch oder Dosenfutter")
		Sfx.play("meow", 0.05, -2.0)
	elif GameState.energy > LOW_ENERGY + 10.0:
		_low_warned = false


func _hurt(amount: float) -> void:
	GameState.add_energy(-amount)
	_float_text("-%d" % int(amount), player.global_position + Vector3.UP * 0.3, Color(1, 0.4, 0.35))


func _feed(amount: float, at: Vector3) -> void:
	GameState.add_energy(amount)
	_float_text(tr("+%d Energie") % int(amount), at + Vector3.UP * 0.35, Color(0.55, 1.0, 0.5))


func _on_exhausted() -> void:
	player.fall_asleep(SLEEP_TIME)
	hud.show_sleep(SLEEP_TIME)


func _on_woke_up() -> void:
	GameState.add_energy(WAKE_ENERGY)
	hud.show_sleep(0.0)
	hud.toast("Ausgeschlafen!")


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _collect(p: Pickup3D) -> void:
	p.collect()
	if p.one_shot:
		pickups.erase(p)
		p.queue_free()
	match p.kind:
		"fish":
			GameState.add_score(20)
			_feed(ENERGY_FISH, p.global_position)
			GameState.stats.fish += 1
			QuestManager.report("collect", "fish")
			Sfx.play("fish")
			_float_text("+20", p.global_position)
		"snack":
			GameState.add_score(10)
			_feed(ENERGY_CAN, p.global_position)
			GameState.stats.snack += 1
			QuestManager.report("collect", "snack")
			Sfx.play("pickup")
			_float_text("+10", p.global_position)


func _on_duck_scared(d: Duck3D) -> void:
	GameState.add_score(50)
	GameState.stats.duck += 1
	QuestManager.report("scare", "duck")
	_float_text("+50", d.global_position, Color(0.6, 1, 0.6))


func _on_pigeon_scared(pg: Pigeon3D) -> void:
	GameState.add_score(5)
	_float_text("+5", pg.global_position, Color(0.85, 0.9, 1.0))


func _float_text(text: String, at: Vector3, color := Color(1, 0.9, 0.4)) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.005
	l.outline_size = 14
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = at + Vector3.UP * 0.6
	world.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 0.8, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


# ------------------------------------------------------------------ flow
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and GameState.playing:
		_toggle_pause()


func _toggle_pause() -> void:
	if _loading or not GameState.playing:
		return
	var p := not get_tree().paused
	get_tree().paused = p
	hud.show_pause(p)


func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED) and not _shot_mode:
		if GameState.playing and is_inside_tree() and not get_tree().paused:
			_toggle_pause()


func _restart() -> void:
	GameState.flush()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_menu() -> void:
	GameState.flush()
	get_tree().paused = false
	GameState.playing = false
	Sfx.music(false)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
