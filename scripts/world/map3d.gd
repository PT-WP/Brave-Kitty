class_name Map3D
## Conversion between layout map units (tiles) and 3D world space (metres).
## Map x -> world +X, map y -> world +Z. One tile = TILE metres.

const TILE := 3.0


static func to_world(m: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(m.x * TILE, height, m.y * TILE)


static func to_map(p: Vector3) -> Vector2:
	return Vector2(p.x / TILE, p.z / TILE)
