class_name PaperButton
extends Button
## A torn-paper button that dips when pressed.

var color := Look.PAPER:
	set(value):
		color = value
		_sheet.queue_redraw()
var tear := 1
## The paper is its own layer behind the button, or it would cover the words.
var _sheet := Control.new()


func _init(title := "", shade := Look.PAPER, text_size := 60) -> void:
	text = title
	color = shade
	tear = hash(title) % 1000 + 1
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(300, 140)
	add_theme_font_override("font", Look.font())
	add_theme_font_size_override("font_size", text_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		add_theme_color_override(state, Look.INK)
	add_theme_color_override("font_disabled_color", Color(Look.INK, 0.35))
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_sheet.show_behind_parent = true
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	Look.full(_sheet)
	resized.connect(func() -> void: pivot_offset = size / 2)
	button_down.connect(_dip.bind(0.94))
	button_up.connect(_dip.bind(1.0))


func _dip(to: float) -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE * to, 0.06)


## Buttons redraw themselves when they're switched on or off, and the paper has to follow.
func _draw() -> void:
	_sheet.queue_redraw()


func _draw_sheet() -> void:
	var shade := color
	if disabled:
		shade = color.lerp(Color(0.62, 0.58, 0.54), 0.6)
	Look.draw_paper(_sheet, Rect2(Vector2.ZERO, size), shade, tear, 8.0)
