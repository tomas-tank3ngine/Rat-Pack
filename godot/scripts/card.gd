class_name Card
extends Control
## A paper card over a dimmed screen. Used for level intros, pausing, results and settings.

var box := VBoxContainer.new()
var buttons := {}
## What the phone's back button does here.
var on_back := Callable()

var _sheet := PanelContainer.new()
var _paper := Paper.new(Look.PAPER, 21)


func _init() -> void:
	Look.full(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.04, 0.02, 0.68)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	Look.full(dim)
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	Look.full(middle)
	_sheet.custom_minimum_size.x = 940
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	middle.add_child(_sheet)
	_sheet.add_child(_paper)
	var edge := MarginContainer.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, 64)
	_sheet.add_child(edge)
	box.add_theme_constant_override("separation", 26)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.add_child(box)


func add(control: Control) -> Card:
	box.add_child(control)
	return self


func title(text: String, color := Look.INK) -> Card:
	return add(Look.wrapped(text, 88, color))


func say(text: String, size := 48, color := Look.INK) -> Card:
	return add(Look.wrapped(text, size, color))


func button(text: String, color: Color, action: Callable) -> Card:
	var made := PaperButton.new(text, Look.CARD if color == Look.PAPER else color, 60)
	made.pressed.connect(action)
	buttons[text] = made
	return add(made)


## An on and off switch. `changed` is told the new value.
func switch(text: String, on: bool, changed: Callable) -> Card:
	var name_it := func(now: bool) -> String: return "%s: %s" % [text, "on" if now else "off"]
	var made := PaperButton.new(name_it.call(on), Look.GREEN if on else Look.CARD, 56)
	made.toggle_mode = true
	made.button_pressed = on
	made.toggled.connect(func(now: bool) -> void:
		made.text = name_it.call(now)
		made.color = Look.GREEN if now else Look.CARD
		changed.call(now))
	buttons[text] = made
	return add(made)
