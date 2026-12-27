class_name Shop
extends Node3D
## The shop you see: a rat at the back, the scale in the middle, the cheese in front.

const RAT_PLACE := Vector3(0, -0.13, -1.35)
const SCALE_PLACE := Vector3(0, 0.12, -0.72)
const WHEEL_PLACE := Vector3(0, 0.12, 0.12)
## The board leans towards the player, so the wheel reads as a circle.
const BOARD_LEAN := deg_to_rad(20.0)
const APART := 1.55
## Heights on a screen 1080 wide.
const ORDER_HIGH := 380.0
const BUTTONS_HIGH := 360.0
const SCENE_HIGH := 1540.0

var tuning: Tuning
var camera := Camera3D.new()
var weigher: ScaleView
var wheels := {}
var rat: RatView
var piece: Node3D
var _row := Node3D.new()
var _crumbs := CPUParticles3D.new()


func _init(how: Tuning) -> void:
	tuning = how
	_build_room()
	weigher = ScaleView.new(tuning)
	weigher.position = SCALE_PLACE
	weigher.scale = Vector3.ONE * 0.52
	add_child(weigher)
	_row.position = WHEEL_PLACE
	add_child(_row)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.position = Vector3(0, 1.72, 1.62)
	camera.rotation.x = deg_to_rad(-35.8)
	camera.near = 0.1
	camera.far = 12.0
	add_child(camera)
	_build_crumbs()


## Fits the rat, scale and wheel between the order at the top and the buttons at the bottom.
## `top` and `bottom` are what the phone keeps for itself, such as a camera cutout.
func fit(size: Vector2, top: float, bottom: float) -> void:
	var room := maxf(size.y - top - bottom - ORDER_HIGH - BUTTONS_HIGH, 400.0)
	var half := tan(deg_to_rad(16.4)) * maxf(1.0, SCENE_HIGH / room)
	camera.fov = rad_to_deg(2.0 * atan(half))
	# Tip the camera so the middle of the picture lands in the middle of that room.
	var middle := top + ORDER_HIGH + room / 2.0
	var shift := (middle - size.y / 2.0) / (size.x / 2.0) * half
	camera.rotation.x = deg_to_rad(-36.1) + atan(shift)


func _box(size: Vector3, at: Vector3, look: String) -> void:
	var made := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	made.mesh = shape
	made.material_override = Parts.material(look)
	made.position = at
	add_child(made)


func _put(part: String, look: String, at: Vector3, size := 1.0, turn := Vector3.ZERO) -> void:
	var made := Parts.node(part, look)
	made.position = at
	made.scale = Vector3.ONE * size
	made.rotation = turn
	add_child(made)


func _build_room() -> void:
	_box(Vector3(5, 4, 0.1), Vector3(0, 1, -2.35), "brick")
	_box(Vector3(5, 0.12, 2.4), Vector3(0, -0.06, 0.05), "wood")
	_box(Vector3(5, 0.05, 0.1), Vector3(0, -0.02, -1.15), "wood_dark")
	_box(Vector3(5, 0.05, 0.3), Vector3(0, 0.98, -2.2), "wood_light")
	_put("bottle", "bottle", Vector3(-0.72, 1.0, -2.2), 0.42)
	_put("bottle", "bottle", Vector3(-0.52, 1.0, -2.2), 0.42)
	_put("steak", "steak", Vector3(0.68, 1.02, -2.2), 0.9)
	_box(Vector3(0.42, 0.12, 0.36), Vector3(0, 0.06, -0.72), "wood_dark")
	_put("bell", "bell", Vector3(0.52, 0, -0.36), 0.9)
	_put("tip_jar", "tip_jar", Vector3(-0.58, 0, -0.42), 0.5)

	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("26180f")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("ffeedd")
	air.ambient_light_energy = 0.4
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.tonemap_white = 1.6
	world.environment = air
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-58), deg_to_rad(28), 0)
	sun.light_color = Color("fff6ea")
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 5.0
	add_child(sun)


func _build_crumbs() -> void:
	_crumbs.emitting = false
	_crumbs.one_shot = true
	_crumbs.explosiveness = 1.0
	_crumbs.amount = 26
	_crumbs.lifetime = 0.7
	_crumbs.direction = Vector3.UP
	_crumbs.spread = 60.0
	_crumbs.initial_velocity_min = 0.5
	_crumbs.initial_velocity_max = 1.3
	_crumbs.gravity = Vector3(0, -4.5, 0)
	_crumbs.scale_amount_min = 0.5
	_crumbs.scale_amount_max = 1.4
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.016
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	bit.material = look
	_crumbs.mesh = bit
	add_child(_crumbs)


func crumble(at: Vector3, cheese: String) -> void:
	_crumbs.global_position = at
	_crumbs.color = Cheeses.ALL[cheese].color.lightened(0.25)
	_crumbs.restart()


func set_cheeses(cheeses: Array) -> void:
	for wheel in wheels.values():
		wheel.queue_free()
	wheels.clear()
	for i in cheeses.size():
		var wheel := WheelView.new(cheeses[i])
		wheel.position.x = i * APART
		wheel.rotation.x = BOARD_LEAN
		_row.add_child(wheel)
		wheels[cheeses[i]] = wheel
	clear_piece()
	if rat:
		rat.queue_free()
		rat = null


func show_cheese(cheese: String, at_once := false) -> void:
	for wheel in wheels.values():
		wheel.clear_line()
	var x: float = -wheels[cheese].position.x
	if at_once:
		_row.position.x = x
	else:
		create_tween().tween_property(_row, "position:x", x, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func bring_rat(which: int, seconds: float) -> void:
	rat = RatView.new(which)
	rat.position = RAT_PLACE
	rat.scale = Vector3.ONE * 1.95
	add_child(rat)
	rat.come(seconds)


func send_rat(points: int, seconds: float) -> void:
	if rat:
		rat.react(points, seconds)
		rat = null


## Takes a part off the cheese and flies it over to the scale.
func cut(cheese: String, part: PackedVector2Array, rest: PackedVector2Array) -> void:
	clear_piece()
	var wheel: WheelView = wheels[cheese]
	piece = wheel.make_piece(part)
	piece.set_meta("cheese", cheese)
	wheel.set_shape(rest)
	weigher.holder.add_child(piece)
	var from: Transform3D = piece.get_meta("from")
	crumble(from.origin + Vector3(0, 0.2, 0), cheese)
	var here := piece
	var start_turn := from.basis.orthonormalized()
	var end_size := weigher.holder.global_basis.get_scale().x * ScaleView.PIECE_SIZE
	var fly := func(t: float) -> void:
		if not is_instance_valid(here):
			return
		var end := weigher.holder.global_position
		var at := from.origin.lerp(end, t) + Vector3.UP * sin(t * PI) * 0.35
		var size := lerpf(1.0, end_size, t)
		here.global_transform = Transform3D(Basis(start_turn.get_rotation_quaternion().slerp(Quaternion.IDENTITY, t)).scaled(Vector3.ONE * size), at)
	fly.call(0.0)
	var tween := create_tween()
	tween.tween_method(fly, 0.0, 1.0, 0.38).set_trans(Tween.TRANS_SINE)


func clear_piece() -> void:
	if is_instance_valid(piece):
		piece.queue_free()
	piece = null


## Hands the piece to the rat.
func give_piece() -> void:
	_throw(RAT_PLACE + Vector3(0, 0.55, 0.15), 0.3, 0.4)


## Drops the piece off the side of the counter.
func bin_piece() -> void:
	if is_instance_valid(piece):
		crumble(piece.global_position, piece.get_meta("cheese"))
	_throw(Vector3(-1.5, -0.6, -0.4), 0.35, 1.0)


func _throw(to: Vector3, seconds: float, size: float) -> void:
	if not is_instance_valid(piece):
		return
	var going := piece
	piece = null
	going.reparent(self)
	var from := going.global_position
	var scale_now := going.scale
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		going.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.3
		going.scale = scale_now * lerpf(1.0, size, t), 0.0, 1.0, seconds)
	tween.tween_callback(going.queue_free)


## A new wheel drops onto the board.
func fresh_wheel(cheese: String) -> void:
	var wheel: WheelView = wheels[cheese]
	wheel.set_shape(CutMath.wheel())
	var tween := create_tween()
	wheel.position.y = 0.5
	tween.tween_property(wheel, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
