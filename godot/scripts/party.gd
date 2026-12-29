class_name Party
extends Control
## The celebration for getting it on the first cut: a gold sign slapped on, and confetti from both sides.

const LASTS := 1.35
const COLORS := [Look.CHEESE, Look.GREEN, Look.RED, Look.PAPER, Color("5ab4ff")]

var _sign := Paper.new(Look.CHEESE, 17)
var _poppers: Array[CPUParticles2D] = []
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Look.full(self)
	for side in [-1.0, 1.0]:
		var popper := CPUParticles2D.new()
		popper.emitting = false
		popper.one_shot = true
		popper.explosiveness = 0.92
		popper.amount = 60
		popper.lifetime = 1.6
		popper.direction = Vector2(-side * 0.55, -1.0)
		popper.spread = 24.0
		popper.gravity = Vector2(0, 2100)
		popper.initial_velocity_min = 1100.0
		popper.initial_velocity_max = 2300.0
		popper.damping_min = 100.0
		popper.damping_max = 500.0
		popper.angle_max = 360.0
		popper.angular_velocity_min = -500.0
		popper.angular_velocity_max = 500.0
		popper.scale_amount_min = 14.0
		popper.scale_amount_max = 30.0
		popper.color_initial_ramp = _colors()
		popper.set_meta("side", side)
		_poppers.append(popper)
		add_child(popper)
	_sign.size = Vector2(640, 170)
	_sign.pivot_offset = _sign.size / 2
	var words := Look.label("First cut!", 116)
	_sign.add_child(words)
	Look.full(words)
	_sign.visible = false
	add_child(_sign)


## An even mix, with no blending in between.
static func _colors() -> Gradient:
	var made := Gradient.new()
	made.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var starts := PackedFloat32Array()
	for i in COLORS.size():
		starts.append(float(i) / COLORS.size())
	made.offsets = starts
	made.colors = PackedColorArray(COLORS)
	return made


## `middle` is where the sign goes.
func start(middle: Vector2) -> void:
	stop()
	for popper in _poppers:
		popper.position = Vector2(size.x / 2 + popper.get_meta("side") * (size.x / 2 + 20), size.y * 0.72)
		popper.restart()
	_sign.position = middle - _sign.size / 2
	_sign.visible = true
	_sign.modulate.a = 0.0
	_sign.scale = Vector2.ONE * 2.4
	_sign.rotation = 0.25
	_tween = create_tween()
	_tween.tween_property(_sign, "modulate:a", 1.0, 0.08)
	_tween.parallel().tween_property(_sign, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_sign, "rotation", -0.09, 0.24)
	_tween.tween_interval(LASTS - 0.44)
	_tween.tween_property(_sign, "modulate:a", 0.0, 0.2)
	_tween.tween_callback(func() -> void: _sign.visible = false)


func stop() -> void:
	if _tween:
		_tween.kill()
	_sign.visible = false
	for popper in _poppers:
		popper.emitting = false


func going() -> bool:
	return _sign.visible
