class_name Look
extends RefCounted
## Colours, type and small builders shared by every screen. Follows Franco's torn-paper style.

const PAPER := Color("fff7e6")
## A button that sits on paper needs to be a shade darker to be seen.
const CARD := Color("f0dcb0")
const INK := Color("383838")
const CHEESE := Color("ffbe30")
const GREEN := Color("aee865")
const RED := Color("ff5a5a")
const SOFT := Color("8a7f72")
const DARK := Color("2f2a28")

static var _font: Font


static func font() -> Font:
	if not _font:
		_font = load("res://fonts/lilita-one.woff2")
	return _font


static func label(text: String, size: int, color := INK) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_override("font", font())
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func wrapped(text: String, size: int, color := INK) -> Label:
	var made := label(text, size, color)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func gap(high: float) -> Control:
	var made := Control.new()
	made.custom_minimum_size.y = high
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func full(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Draws a sheet of torn paper with a soft shadow. The same seed always tears the same way.
static func draw_paper(on: CanvasItem, rect: Rect2, color: Color, seed_value: int, rough := 9.0) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var edge := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for side in 4:
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % 4]
		var inwards := (to - from).normalized().orthogonal() * -1.0
		var steps := maxi(3, int(from.distance_to(to) / 46.0))
		for i in steps:
			var along := (i + (random.randf_range(-0.3, 0.3) if i else 0.0)) / steps
			edge.append(from.lerp(to, along) + inwards * random.randf_range(0.0, rough))
	var shadow := PackedVector2Array()
	for point in edge:
		shadow.append(point + Vector2(0, 7))
	on.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	on.draw_colored_polygon(edge, color)


static func star(middle: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(middle + Vector2.UP.rotated(i * PI / 5.0) * radius * (1.0 if i % 2 == 0 else 0.48))
	return points


## "+½ star", "−¼ star" and so on.
static func star_change(amount: float) -> String:
	if is_zero_approx(amount):
		return "no change"
	return ("+" if amount > 0.0 else "−") + star_count(absf(amount))


static func star_count(stars: float) -> String:
	var whole := int(stars)
	var part: String = ["", "¼", "½", "¾"][roundi((stars - whole) * 4.0) % 4]
	var number := (str(whole) if whole or not part else "") + part
	return number + (" star" if stars <= 1.0 and stars > 0.0 else " stars")
