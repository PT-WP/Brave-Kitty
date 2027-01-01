class_name CityLayout
extends RefCounted
## The city + park as pure data (no rendering): ground grid, props and spawn
## spots. Deterministic seed, so every client of a future multiplayer server
## gets the same map. Map units: cell (x, y) spans x..x+1 / y..y+1.

enum G { GRASS, GRASS2, FLOWERS, PATH, SAND, ROAD, ROAD_X, ROAD_Y, ZEBRA_X, ZEBRA_Y, SIDEWALK, PLAZA, DOCK, YARD, WATER }
const G_NAMES := ["grass", "grass2", "flowers", "path", "sand", "road", "road_x", "road_y",
	"zebra_x", "zebra_y", "sidewalk", "plaza", "dock", "yard", "water"]

## The original city (park + inner ring) spans cells 0..N-1; the map was later
## enlarged with an outer district all around, so cells run from LO to HI-1
## (negative coordinates included). Always loop with range(LO, HI).
const N := 60
const DOCK := Rect2i(23, 22, 6, 1)  ## cells of the dock in the lake
const LO := -18
const HI := 78
const SIZE := HI - LO
## Outer ring road (two lanes each side) around the old city.
const OUTER_RING := [-8, -7, 66, 67]
const SEED := 1337
const PARK_MIN := 13
const PARK_MAX := 46
const LAKE_C := Vector2(21.5, 22.5)
const LAKE_R := Vector2(6.2, 5.2)
const FOUNTAIN := Vector2(30, 30)
## Outer basin radius in map tiles (4.4 m), see PropLibrary._fountain.
const FOUNTAIN_R := 4.4 / 3.0
const MARKET := Rect2i(30, 2, 8, 6)

var ground := PackedByteArray()
## Props: {"type": String, "pos": Vector2 (map), "rot": float (radians), "variant": int}
var props: Array[Dictionary] = []
var water_cells: Array[Vector2i] = []
var sand_cells: Array[Vector2i] = []
var park_cells: Array[Vector2i] = []  ## walkable green park cells (dogs patrol here)
var snack_spots: Array[Vector2] = []
var fish_spots: Array[Vector2] = []

var _rng := RandomNumberGenerator.new()
var _blocked := {}  ## cells occupied by props
## Map position in front of each branded shop: brand -> Vector2 (set by _brand_shop).
var brand_spots := {}


func build() -> void:
	_rng.seed = SEED
	ground.resize(SIZE * SIZE)
	_layout()
	_place_props()
	_collect_spots()


# ------------------------------------------------------------------ queries
func in_bounds(c: Vector2i) -> bool:
	return c.x >= LO and c.y >= LO and c.x < HI and c.y < HI


func kind(c: Vector2i) -> int:
	if not in_bounds(c):
		return -1
	return ground[(c.y - LO) * SIZE + (c.x - LO)]


func kind_at(map_pos: Vector2) -> int:
	return kind(Vector2i(floori(map_pos.x), floori(map_pos.y)))


func is_road(k: int) -> bool:
	return k in [G.ROAD, G.ROAD_X, G.ROAD_Y, G.ZEBRA_X, G.ZEBRA_Y]


func in_park(map_pos: Vector2) -> bool:
	return map_pos.x >= PARK_MIN and map_pos.y >= PARK_MIN and map_pos.x < PARK_MAX + 1 and map_pos.y < PARK_MAX + 1


func lake_dist(p: Vector2) -> float:
	var d := (p - LAKE_C) / LAKE_R
	return d.length()


## Cells a duck may be in: water, the shore and the grass ring around the lake.
func duck_can_be(map_pos: Vector2) -> bool:
	var k := kind_at(map_pos)
	if k == G.DOCK or k == -1:
		return false
	return lake_dist(map_pos) < 1.9


func random_water_pos() -> Vector2:
	var c: Vector2i = water_cells[randi() % water_cells.size()]
	return Vector2(c.x + randf_range(0.2, 0.8), c.y + randf_range(0.2, 0.8))


func random_shore_pos() -> Vector2:
	var c: Vector2i = sand_cells[randi() % sand_cells.size()]
	return Vector2(c.x + randf_range(0.2, 0.8), c.y + randf_range(0.2, 0.8))


func random_park_pos() -> Vector2:
	var c: Vector2i = park_cells[randi() % park_cells.size()]
	return Vector2(c.x + 0.5, c.y + 0.5)


# ------------------------------------------------------------------ layout
func _put(x: int, y: int, g: int) -> void:
	if in_bounds(Vector2i(x, y)):
		ground[(y - LO) * SIZE + (x - LO)] = g


func _layout() -> void:
	var road := {}  # Vector2i -> axis ("x" road runs along map x, "y" along map y, "c" crossing)
	var add_road := func(c: Vector2i, axis: String) -> void:
		if road.has(c) and road[c] != axis:
			road[c] = "c"
		else:
			road[c] = axis
	for i in range(10, 50):
		for r in [10, 11, 48, 49]:
			add_road.call(Vector2i(i, r), "x")  # horizontal ring parts
			add_road.call(Vector2i(r, i), "y")  # vertical ring parts
	for i in range(LO, 10):  # streets from the inner ring out to the map edge
		var j := N - 1 - i  # mirrored on the far side (50 .. HI-1)
		for r in [39, 40, 19, 20]:
			add_road.call(Vector2i(r, i), "y")
			add_road.call(Vector2i(r, j), "y")
			add_road.call(Vector2i(i, r), "x")
			add_road.call(Vector2i(j, r), "x")
	for i in range(OUTER_RING[0], OUTER_RING[3] + 1):  # outer ring road
		for r in OUTER_RING:
			add_road.call(Vector2i(i, r), "x")
			add_road.call(Vector2i(r, i), "y")

	for y in range(LO, HI):
		for x in range(LO, HI):
			_put(x, y, G.YARD)
	# roads with markings
	for c in road:
		var axis: String = road[c]
		var g := G.ROAD
		if axis == "x" and c.y in [10, 48, 19, 39, -8, 66]:
			g = G.ROAD_X
		elif axis == "y" and c.x in [10, 48, 39, 19, -8, 66]:
			g = G.ROAD_Y
		_put(c.x, c.y, g)
	# zebra crossings in front of the four park entrances
	for i in [29, 30]:
		for r in [10, 11, 48, 49]:
			_put(i, r, G.ZEBRA_Y)
			_put(r, i, G.ZEBRA_X)
	# sidewalks next to roads
	for y in range(LO, HI):
		for x in range(LO, HI):
			if road.has(Vector2i(x, y)):
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if road.has(Vector2i(x + dx, y + dy)):
						_put(x, y, G.SIDEWALK)
	# market place in the city (north)
	for y in range(MARKET.position.y, MARKET.end.y):
		for x in range(MARKET.position.x, MARKET.end.x):
			_put(x, y, G.PLAZA)
	# the park
	for y in range(PARK_MIN, PARK_MAX + 1):
		for x in range(PARK_MIN, PARK_MAX + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var g := G.GRASS if _rng.randf() < 0.6 else G.GRASS2
			if _rng.randf() < 0.07:
				g = G.FLOWERS
			var ld := lake_dist(p)
			if ld <= 1.0:
				g = G.WATER
			elif ld <= 1.2:
				g = G.SAND
			elif ld <= 1.42:
				g = G.PATH
			if x in [29, 30] or y in [29, 30]:
				if g != G.WATER:
					g = G.PATH
			if p.distance_to(FOUNTAIN) <= 3.3:
				g = G.PLAZA
			_put(x, y, g)
	# dock into the lake
	for x in range(DOCK.position.x, DOCK.end.x):
		_put(x, DOCK.position.y, G.DOCK)
	for y in range(LO, HI):
		for x in range(LO, HI):
			var g := kind(Vector2i(x, y))
			var c := Vector2i(x, y)
			if g == G.WATER:
				water_cells.append(c)
			elif g == G.SAND:
				sand_cells.append(c)
			elif in_park(Vector2(x, y)) and g in [G.GRASS, G.GRASS2, G.FLOWERS, G.PATH, G.PLAZA] and lake_dist(Vector2(x + 0.5, y + 0.5)) > 1.6:
				park_cells.append(c)


# ------------------------------------------------------------------ props
func _add_prop(type: String, map_pos: Vector2, rot: float = 0.0) -> void:
	props.append({"type": type, "pos": map_pos, "rot": rot, "variant": _rng.randi() % 4})


## True if walking through the centre of cell c would go through the fountain basin.
func in_fountain(c: Vector2i) -> bool:
	return (Vector2(c) + Vector2(0.5, 0.5)).distance_to(FOUNTAIN) < FOUNTAIN_R + 0.35


## Pushes a map position out of the fountain basin (plus margin), for walkers
## that move freely instead of along the cell grid.
func push_out_of_fountain(m: Vector2, margin := 0.15) -> Vector2:
	var d := m - FOUNTAIN
	var r := FOUNTAIN_R + margin
	if d.length() >= r:
		return m
	if d.length() < 0.001:
		d = Vector2(0, 1)
	return FOUNTAIN + d.normalized() * r


func _free_cell(c: Vector2i, allowed: Array) -> bool:
	return in_bounds(c) and not _blocked.has(c) and kind(c) in allowed


func _block(c: Vector2i, r: int = 0) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			_blocked[c + Vector2i(dx, dy)] = true


func _place_props() -> void:
	_add_prop("fountain", FOUNTAIN)
	for dy in range(-3, 3):
		for dx in range(-3, 3):
			_blocked[Vector2i(30 + dx, 30 + dy)] = true

	# bakery (quest target) + dense city blocks
	_add_building(Vector2i(33, 0), Vector2i(3, 2), 3, true, "Bäckerei")
	var shapes := [Vector2i(3, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(3, 2), Vector2i(2, 3), Vector2i(2, 2)]
	for by in range(LO, HI - 1):
		for bx in range(LO, HI - 1):
			if not _free_cell(Vector2i(bx, by), [G.YARD]):
				continue
			for sh in shapes:
				if _fits(bx, by, sh):
					var near_ring := bx >= 6 and bx <= 53 and by >= 6 and by <= 53
					var floors := _rng.randi_range(4, 7) if near_ring else _rng.randi_range(3, 5)
					if _rng.randf() < 0.08:
						floors = _rng.randi_range(9, 13)
					_add_building(Vector2i(bx, by), sh, floors, _rng.randf() < 0.45, "")
					break
			if _free_cell(Vector2i(bx, by), [G.YARD]) and _rng.randf() < 0.5:
				_add_prop("tree", Vector2(bx + 0.5, by + 0.5))
				_blocked[Vector2i(bx, by)] = true
	_brand_shop("datareverse", Vector2(30, 49))  # opposite the park's south entrance
	_brand_shop("tstreppenlifte", Vector2(49, 37))  # east side, away from the crossing

	# street furniture on the sidewalks
	for y in range(LO, HI):
		for x in range(LO, HI):
			var c := Vector2i(x, y)
			if kind(c) != G.SIDEWALK or _blocked.has(c):
				continue
			var road_dir := _road_side(c)
			if road_dir == Vector2i.ZERO:
				continue
			var edge := Vector2(x + 0.5, y + 0.5) + Vector2(road_dir) * 0.38
			var rot := atan2(float(road_dir.x), float(road_dir.y))
			var h := (x * 7 + y * 13) % 11
			if (x + y) % 6 == 0:
				_add_prop("streetlight", edge, rot)
				_blocked[c] = true
			elif h == 3:
				_add_prop("hydrant", edge, rot)
			elif h == 7:
				_add_prop("trashcan", Vector2(x + 0.5, y + 0.5) - Vector2(road_dir) * 0.3, rot)
	# traffic lights at the park entrances
	# [position, rotation pointing towards the road]
	for t in [[Vector2(28.6, 9.7), 0.0], [Vector2(31.4, 12.3), PI], [Vector2(28.6, 47.7), 0.0], [Vector2(31.4, 50.3), PI],
			[Vector2(9.7, 31.4), PI / 2], [Vector2(12.3, 28.6), -PI / 2], [Vector2(47.7, 31.4), PI / 2], [Vector2(50.3, 28.6), -PI / 2]]:
		_add_prop("traffic_light", t[0], t[1])

	# bench quest spot (NE of the park) + benches along paths
	_add_prop("bench", QuestManager.PLACES.bench_hill.pos + Vector2(0, -0.6))
	_block(Vector2i(40, 16), 1)
	for spot in [Vector2(27.6, 35.5), Vector2(32.4, 24.0), Vector2(24.0, 32.4), Vector2(36.0, 32.4), Vector2(27.6, 41.0)]:
		_add_prop("bench", spot)
		_blocked[Vector2i(floori(spot.x), floori(spot.y))] = true

	# lamps along the main paths
	for i in range(PARK_MIN + 2, PARK_MAX, 5):
		for p in [Vector2(28.8, i + 0.5), Vector2(31.2, i + 0.5), Vector2(i + 0.5, 28.8), Vector2(i + 0.5, 31.2)]:
			var c := Vector2i(floori(p.x), floori(p.y))
			if kind(c) != G.WATER and lake_dist(p) > 1.45 and p.distance_to(FOUNTAIN) > 3.6 and not _blocked.has(c):
				_add_prop("lamp", p)

	# hedge along the park border, open at the entrances
	for i in range(PARK_MIN, PARK_MAX + 1):
		if i >= 27 and i <= 32:
			continue
		for p in [Vector2(i + 0.5, PARK_MIN + 0.3), Vector2(i + 0.5, PARK_MAX + 0.7), Vector2(PARK_MIN + 0.3, i + 0.5), Vector2(PARK_MAX + 0.7, i + 0.5)]:
			if _rng.randf() < 0.55:
				_add_prop("bush", p)
				_blocked[Vector2i(floori(p.x), floori(p.y))] = true

	# park trees
	for y in range(PARK_MIN + 1, PARK_MAX):
		for x in range(PARK_MIN + 1, PARK_MAX):
			var c := Vector2i(x, y)
			if not _free_cell(c, [G.GRASS, G.GRASS2, G.FLOWERS]):
				continue
			if x in [27, 28, 31, 32] or y in [27, 28, 31, 32]:
				continue
			if lake_dist(Vector2(x + 0.5, y + 0.5)) < 1.7:
				continue
			var r := _rng.randf()
			if r < 0.09:
				_add_prop("pine" if _rng.randf() < 0.25 else "tree", Vector2(x + 0.5, y + 0.5))
				_block(c, 1)
			elif r < 0.12:
				_add_prop("bush", Vector2(x + 0.5, y + 0.5))
				_block(c, 0)

	# city: street trees on sidewalks (outer streets)
	for y in range(LO, HI):
		for x in range(LO, HI):
			var c := Vector2i(x, y)
			if kind(c) == G.SIDEWALK and not in_park(Vector2(x, y)) and (x + y) % 7 == 0 and _rng.randf() < 0.5 and not _blocked.has(c):
				if x < 9 or x > 50 or y < 9 or y > 50:
					_add_prop("tree", Vector2(x + 0.5, y + 0.5))
					_block(c, 1)


func _collect_spots() -> void:
	for c in sand_cells:
		if _rng.randf() < 0.25:
			fish_spots.append(Vector2(c.x + 0.5, c.y + 0.5))
	fish_spots.append(Vector2(23.6, 22.5))  # end of the dock
	for c in park_cells:
		if not _blocked.has(c) and _rng.randf() < 0.025:
			snack_spots.append(Vector2(c.x + 0.5, c.y + 0.5))
	for y in range(LO, HI):
		for x in range(LO, HI):
			var c := Vector2i(x, y)
			if kind(c) in [G.SIDEWALK, G.PLAZA] and not in_park(Vector2(x, y)) and not _blocked.has(c) and _rng.randf() < 0.012:
				snack_spots.append(Vector2(x + 0.5, y + 0.5))
	snack_spots.append_array([Vector2(34.5, 5.5), Vector2(43.5, 15.5), Vector2(15.5, 44.5)])  # in town


## Houses face the nearest road (rotation around the up axis, 0 = door towards +y).
func _house_rot(bx: int, by: int) -> float:
	var best := 0.0
	var best_d := 999
	for dir in [[Vector2i(0, 1), 0.0], [Vector2i(1, 0), PI / 2], [Vector2i(0, -1), PI], [Vector2i(-1, 0), -PI / 2]]:
		for step in range(1, 6):
			var c: Vector2i = Vector2i(bx, by) + dir[0] * (step + 1)
			if in_bounds(c) and kind(c) in [G.SIDEWALK, G.PLAZA]:
				if step < best_d:
					best_d = step
					best = dir[1]
				break
	return best


func _fits(bx: int, by: int, sh: Vector2i) -> bool:
	for dy in sh.y:
		for dx in sh.x:
			if not _free_cell(Vector2i(bx + dx, by + dy), [G.YARD]):
				return false
	return true


## Turns the building closest to `near` (front at least 3 tiles wide) into a
## branded shop with lit window posters and a lightbox sign.
func _brand_shop(brand: String, near: Vector2) -> void:
	var best: Dictionary = {}
	var best_d := INF
	for p in props:
		if p.type != "building" or p.name != "" or p.get("brand", "") != "":
			continue
		var sz: Vector2 = p.size
		var along_x := is_zero_approx(fmod(absf(float(p.rot)), PI))
		var front_w: float = sz.x if along_x else sz.y
		if front_w < 3.0:
			continue
		var front: Vector2 = Vector2(sin(p.rot), cos(p.rot)) * (sz.y if along_x else sz.x) * 0.5
		var d: float = (p.pos + front).distance_to(near)
		if d < best_d:
			best_d = d
			best = p
	if not best.is_empty():
		best.shop = true
		best.brand = brand
		var brand_pos: Vector2 = best.pos + Vector2(sin(best.rot), cos(best.rot)) * 2.0
		brand_spots[brand] = brand_pos
		# keep the sidewalk in front of the shop window free of lamps / bins
		var side := Vector2(cos(best.rot), -sin(best.rot))
		for k in range(-2, 3):
			_blocked[Vector2i((brand_pos + side * k).floor())] = true


func _add_building(at: Vector2i, sh: Vector2i, floors: int, shop: bool, shop_name: String) -> void:
	var centre := Vector2(at.x + sh.x * 0.5, at.y + sh.y * 0.5)
	props.append({"type": "building", "pos": centre, "size": Vector2(sh), "floors": floors,
		"style": _rng.randi() % 5, "rot": _front_rot(at, sh), "shop": shop, "name": shop_name, "variant": 0})
	for dy in sh.y:
		for dx in sh.x:
			_blocked[at + Vector2i(dx, dy)] = true


## Facing towards the side of the footprint that touches a sidewalk/plaza.
func _front_rot(at: Vector2i, sh: Vector2i) -> float:
	var options := [[Vector2i(0, 1), 0.0], [Vector2i(1, 0), PI / 2], [Vector2i(0, -1), PI], [Vector2i(-1, 0), -PI / 2]]
	for o in options:
		var d: Vector2i = o[0]
		var hits := 0
		for i in maxi(sh.x, sh.y):
			var c: Vector2i
			if d.y != 0:
				if i >= sh.x:
					continue
				c = Vector2i(at.x + i, at.y + (sh.y if d.y > 0 else -1))
			else:
				if i >= sh.y:
					continue
				c = Vector2i(at.x + (sh.x if d.x > 0 else -1), at.y + i)
			if kind(c) in [G.SIDEWALK, G.PLAZA]:
				hits += 1
		if hits > 0:
			return o[1]
	return 0.0


## Direction (unit grid step) from a sidewalk cell to an adjacent road, or zero.
func _road_side(c: Vector2i) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if is_road(kind(c + d)):
			return d
	return Vector2i.ZERO
