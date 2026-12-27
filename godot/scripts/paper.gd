class_name Paper
extends Control
## A sheet of torn paper to put things on.

var color := Look.PAPER
var tear := 1


func _init(shade := Look.PAPER, seed_value := 1) -> void:
	color = shade
	tear = seed_value
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	Look.draw_paper(self, Rect2(Vector2.ZERO, size), color, tear)
