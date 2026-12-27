class_name RatView
extends Node3D
## A rat walking up to the counter, waiting, and reacting to its cheese.

const FAR := 1.7

var shape := Node3D.new()
var fidget := 0.0
var _time := 0.0
var _walking := false
## 1 when it has just been annoyed, then fades.
var _flinch := 0.0


func _init(which: int) -> void:
	var name_in_file := "rat_%d" % (which + 1)
	shape.add_child(Parts.node(name_in_file))
	shape.add_child(Parts.node(name_in_file + "_eyes", "eyes"))
	shape.rotation.y = PI / 2
	add_child(shape)


func _process(delta: float) -> void:
	_time += delta
	var hop := absf(sin(_time * 11.0)) * 0.05 if _walking else 0.0
	# Breathing, which turns to foot-tapping as patience runs out.
	shape.scale.y = 1.0 + sin(_time * (3.0 + fidget * 9.0)) * (0.012 + fidget * 0.012)
	shape.rotation.x = sin(_time * 11.0) * 0.06 if _walking else sin(_time * 14.0) * 0.03 * maxf(fidget - 0.6, 0.0) / 0.4
	shape.position.y = hop
	_flinch = move_toward(_flinch, 0.0, delta * 2.5)
	shape.scale.y -= 0.09 * _flinch
	shape.rotation.z = sin(_time * 46.0) * 0.07 * _flinch


## A cross little shudder.
func flinch() -> void:
	_flinch = 1.0


func come(seconds: float) -> void:
	position.x = -FAR
	shape.rotation.y = PI
	_walking = true
	var tween := create_tween()
	tween.tween_property(self, "position:x", 0.0, seconds * 0.85)
	tween.tween_property(shape, "rotation:y", PI / 2, seconds * 0.15)
	tween.tween_callback(func() -> void: _walking = false)


## Points off: 0 is delighted and 4 is furious. Then it walks off. With `twirl` it spins as it jumps.
func react(points: int, seconds: float, twirl := false) -> void:
	fidget = 0.0
	if twirl:
		create_tween().tween_property(self, "rotation:y", TAU, 0.28 if points else 0.56).set_trans(Tween.TRANS_SINE)
	var tween := create_tween()
	if points <= 1:
		for i in 2 if points == 0 else 1:
			tween.tween_property(self, "position:y", position.y + 0.16, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tween.tween_property(self, "position:y", position.y, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	elif points >= 3:
		for i in 3:
			tween.tween_property(shape, "rotation:y", PI / 2 + 0.35, 0.08)
			tween.tween_property(shape, "rotation:y", PI / 2 - 0.35, 0.08)
	tween.tween_property(shape, "rotation:y", PI, 0.15)
	tween.tween_callback(func() -> void: _walking = true)
	tween.tween_property(self, "position:x", FAR, seconds * 0.5)
	tween.tween_callback(queue_free)
