class_name Meter
extends Control
## A row of five stars, or of cheese wedges, filled part of the way.

enum Kind { STARS, WEDGES }

var kind: int
var count: int
var value := 0.0:
	set(now):
		if now != value:
			value = now
			queue_redraw()
var empty_color := Color(0, 0, 0, 0.22)


func _init(what: int, how_many: int, high: float) -> void:
	kind = what
	count = how_many
	custom_minimum_size = Vector2(high * 1.08 * how_many, high)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var step := size.y * 1.08
	var left := (size.x - step * count) / 2.0
	for i in count:
		var middle := Vector2(left + step * (i + 0.5), size.y / 2.0)
		var shape := Look.star(middle, size.y * 0.52) if kind == Kind.STARS else _wedge(middle, size.y * 0.5)
		draw_colored_polygon(shape, empty_color)
		var filled := clampf(value - i, 0.0, 1.0)
		if filled >= 1.0:
			draw_colored_polygon(shape, Look.CHEESE)
		elif filled > 0.0:
			var box := Rect2(middle - Vector2.ONE * step / 2, Vector2(step * filled, step))
			var cut := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
			for piece in Geometry2D.intersect_polygons(shape, cut):
				draw_colored_polygon(piece, Look.CHEESE)
		if kind == Kind.WEDGES and filled >= 1.0:
			var r := size.y * 0.5
			draw_circle(middle + Vector2(r * 0.25, r * 0.2), r * 0.15, Color("d99414"))
			draw_circle(middle + Vector2(-r * 0.2, r * 0.32), r * 0.1, Color("d99414"))


func _wedge(middle: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([
		middle + Vector2(-r * 0.95, r * 0.1), middle + Vector2(r * 0.6, -r * 0.7), middle + Vector2(r * 0.95, -r * 0.25),
		middle + Vector2(r * 0.95, r * 0.68), middle + Vector2(-r * 0.95, r * 0.68)])
