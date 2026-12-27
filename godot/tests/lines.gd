extends RefCounted
## Works out where to draw, for tests. Doesn't use the game's own cutting code, so it checks it too.


## A line across the cheese, left to right, that leaves this many grams on the player's side.
static func across(shape: PackedVector2Array, cheese: String, grams: float) -> PackedVector2Array:
	var low := -0.6
	var high := 0.6
	for i in 26:
		var y := (low + high) / 2.0
		var near_side := PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, y), Vector2(-1, y)])
		var share := 0.0
		for part in Geometry2D.intersect_polygons(shape, near_side):
			share += absf(size_of(part))
		if share / (PI * CutMath.RADIUS * CutMath.RADIUS) * Cheeses.wheel_grams(cheese) < grams:
			low = y
		else:
			high = y
	return PackedVector2Array([Vector2(-0.54, low), Vector2(0.54, low)])


static func size_of(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return sum / 2.0


## A line in from the rim to the middle and back out, so many degrees apart.
static func wedge(from: float, degrees: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2.from_angle(deg_to_rad(from)) * 0.54, Vector2.ZERO, Vector2.from_angle(deg_to_rad(from + degrees)) * 0.54])
