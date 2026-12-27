class_name CutMath
extends RefCounted
## Cuts a cheese along a line drawn by hand, and weighs the parts.
## A cheese is its outline seen from above: x to the right, y away from the player, in metres.

## The wheel bulges at the sides. This is the radius of a straight-sided one with as much cheese.
const RADIUS := 0.474
const RIM_POINTS := 128
## Points along a line are at least this far apart, which irons out a shaky finger.
const SPACING := 0.02
## A line that stops this close to an edge is carried on to it.
const SNAP := 0.09
## A part smaller than this share of a whole wheel is a scratch, not a cut.
const LEAST := 0.006
const _PAST := 0.004


static func wheel() -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i in RIM_POINTS:
		shape.append(Vector2.from_angle(TAU * i / RIM_POINTS) * RADIUS)
	return shape


static func area(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return sum / 2.0


static func grams(shape: PackedVector2Array, cheese: String) -> float:
	return area(shape) / area(wheel()) * Cheeses.wheel_grams(cheese)


## Cuts along a drawn line. Gives {"piece", "rest", "line"}, where the piece is the smaller part,
## or {} if the line doesn't get all the way across.
static func split(shape: PackedVector2Array, drawn: PackedVector2Array) -> Dictionary:
	var line := smooth(drawn)
	if line.size() < 2:
		return {}
	var last := line.size() - 1
	var first_way := (line[0] - line[mini(2, last)]).normalized()
	var last_way := (line[last] - line[maxi(last - 2, 0)]).normalized()
	line[0] = _carry_on(shape, line[0], first_way)
	line[last] = _carry_on(shape, line[last], last_way)
	line = _without_loops(line)
	var best := {}
	var most := area(wheel()) * LEAST
	for across: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, shape):
		var parts := _part(shape, across)
		if parts and area(parts.piece) > most:
			most = area(parts.piece)
			best = parts
	return best


## Evens out a line, keeping both ends where they were drawn.
static func smooth(drawn: PackedVector2Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for point in drawn:
		if line.is_empty():
			line.append(point)
			continue
		# A quick finger leaves long gaps. Filled in first, or evening out would round off corners.
		var from := line[-1]
		var steps := int(from.distance_to(point) / SPACING)
		for i in steps:
			line.append(from.lerp(point, (i + 1.0) / steps))
	if line.size() > 1:
		line[-1] = drawn[-1]
	var even := line.duplicate()
	for i in range(1, line.size() - 1):
		even[i] = (line[i - 1] + line[i] * 2.0 + line[i + 1]) / 4.0
	return even


static func _carry_on(shape: PackedVector2Array, end: Vector2, way: Vector2) -> Vector2:
	if not Geometry2D.is_point_in_polygon(end, shape):
		return end
	var ahead := SNAP
	var found := false
	var nearest := Vector2.INF
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var hit: Variant = Geometry2D.segment_intersects_segment(end, end + way * ahead, a, b)
		if hit != null:
			ahead = end.distance_to(hit)
			found = true
		var close := Geometry2D.get_closest_point_to_segment(end, a, b)
		if end.distance_squared_to(close) < end.distance_squared_to(nearest):
			nearest = close
	if found:
		return end + way * (ahead + _PAST)
	if end.distance_to(nearest) <= SNAP:
		return nearest + (nearest - end).normalized() * _PAST
	return end


static func _without_loops(line: PackedVector2Array) -> PackedVector2Array:
	var i := 0
	while i < line.size() - 3:
		for j in range(line.size() - 2, i + 1, -1):
			var hit: Variant = Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[j], line[j + 1])
			if hit != null:
				line = line.slice(0, i + 1) + PackedVector2Array([hit]) + line.slice(j + 1)
				break
		i += 1
	return line


## The two parts either side of a line that runs from one edge to another.
static func _part(shape: PackedVector2Array, across: PackedVector2Array) -> Dictionary:
	var from := _edge_at(shape, across[0])
	var to := _edge_at(shape, across[-1])
	if from == -1 or to == -1:
		return {}
	var back := across.duplicate()
	back.reverse()
	var one := _tidy(_along(shape, from, across[0], to, across[-1]) + back)
	var other := _tidy(_along(shape, to, across[-1], from, across[0]) + across)
	var whole := area(shape)
	if one.size() < 3 or other.size() < 3 or absf(area(one) + area(other) - whole) > whole * 0.005:
		return {}
	# The same test that drawing it will do. A shape that can't be drawn can't be cut.
	if Geometry2D.triangulate_polygon(one).is_empty() or Geometry2D.triangulate_polygon(other).is_empty():
		return {}
	if area(one) > area(other):
		return {"piece": other, "rest": one, "line": across}
	return {"piece": one, "rest": other, "line": across}


## The edge a point lies on, or -1.
static func _edge_at(shape: PackedVector2Array, point: Vector2) -> int:
	var found := -1
	var nearest := 0.001
	for i in shape.size():
		var away := point.distance_to(Geometry2D.get_closest_point_to_segment(point, shape[i], shape[(i + 1) % shape.size()]))
		if away < nearest:
			nearest = away
			found = i
	return found


## The corners passed going round the outline from one point on it to another.
static func _along(shape: PackedVector2Array, from: int, start: Vector2, to: int, end: Vector2) -> PackedVector2Array:
	var count := posmod(to - from, shape.size())
	if count == 0 and shape[from].distance_to(end) < shape[from].distance_to(start):
		count = shape.size()
	var passed := PackedVector2Array()
	for i in count:
		passed.append(shape[(from + 1 + i) % shape.size()])
	return passed


static func _tidy(shape: PackedVector2Array) -> PackedVector2Array:
	var kept := PackedVector2Array()
	for point in shape:
		if kept.is_empty() or kept[-1].distance_to(point) > 0.0005:
			kept.append(point)
	while kept.size() > 1 and kept[-1].distance_to(kept[0]) <= 0.0005:
		kept.remove_at(kept.size() - 1)
	return kept


## -1 is an empty scale, 0 is spot on, and 1 is far too much.
static func balance(weight: float, asked: float) -> float:
	if weight <= 0.0:
		return -1.0
	if asked <= 0.0:
		return 0.0
	return clampf((weight - asked) / asked, -1.0, 1.0)
