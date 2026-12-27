class_name WheelView
extends Node3D
## One cheese on its board: the wheel, the ghost knife, and the see-through wedge it would cut.

const RADIUS := 0.488
const TOP := 0.387
## A thumb can stray this far past the rim, as a share of the radius, before it cancels.
const REACH := 1.32
## Too close to the middle to tell which way the thumb is pointing.
const HUB := 0.12
## Where the first cut starts, so the gap opens towards the player.
const FIRST_EDGE := deg_to_rad(-75.0)
const PREVIEW_GROW := 1.015

var cheese: String
var remaining := Cheeses.SLICES
var aimed := 0

var _turn := Node3D.new()
var _body := MeshInstance3D.new()
var _preview := MeshInstance3D.new()
var _knife: MeshInstance3D


func _init(which: String) -> void:
	cheese = which
	var board := Parts.node("board", "wood_light")
	board.scale = Vector3(0.94, 0.5, 1.28)
	board.position = Vector3(-0.18, -0.072, 0)
	add_child(board)
	_turn.rotation.y = FIRST_EDGE
	add_child(_turn)
	_turn.add_child(_body)
	_dress(_body)
	_preview.material_override = Parts.material("ghost_cut")
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.scale = Vector3.ONE * PREVIEW_GROW
	_turn.add_child(_preview)
	_knife = Parts.node("knife", "ghost_knife")
	_knife.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turn.add_child(_knife)
	set_remaining(remaining)


## The mesh of a wedge this many slices big, and how far to turn it to sit in its gap.
static func wedge_mesh(slices: int) -> Mesh:
	return Parts.mesh("cut_%d" % (Cheeses.SLICES - slices))


static func wedge_turn(slices: int, already_gone: int) -> float:
	return deg_to_rad(CutMath.DEGREES_PER_SLICE * (slices + already_gone))


func _dress(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count() if part.mesh else 0:
		var kind := part.mesh.surface_get_material(i).resource_name
		part.set_surface_override_material(i, Parts.material(cheese + "_rind" if kind == "rind" else cheese))


func set_remaining(left: int) -> void:
	remaining = left
	_body.visible = left > 0
	if left > 0:
		_body.mesh = wedge_mesh(left)
		_dress(_body)
	clear_aim()


## Points the knife where the thumb is. Returns the slices it would cut, or 0 off the wheel.
func aim_from(camera: Camera3D, screen: Vector2) -> int:
	var top := Plane(global_basis.y.normalized(), to_global(Vector3(0, TOP, 0)))
	var hit: Variant = top.intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null or remaining == 0:
		clear_aim()
		return 0
	var at := to_local(hit)
	var out := Vector2(at.x, at.z).length()
	if out > RADIUS * REACH:
		clear_aim()
		return 0
	if out < RADIUS * HUB:
		return aimed
	var angle := rad_to_deg(atan2(-at.z, at.x) - FIRST_EDGE)
	var gone := Cheeses.SLICES - remaining
	aim(CutMath.slices_for_angle(angle - gone * CutMath.DEGREES_PER_SLICE, remaining))
	return aimed


## Where on the screen a cut of this many slices is aimed, for tests and the how-to.
func screen_point(camera: Camera3D, slices: int) -> Vector2:
	var angle := deg_to_rad((Cheeses.SLICES - remaining + slices) * CutMath.DEGREES_PER_SLICE)
	return camera.unproject_position(_turn.to_global(Vector3(cos(angle), 0, -sin(angle)) * RADIUS * 0.75 + Vector3(0, TOP, 0)))


func aim(slices: int) -> void:
	if slices == aimed:
		return
	aimed = slices
	var gone := Cheeses.SLICES - remaining
	_preview.visible = true
	_preview.mesh = wedge_mesh(slices)
	_preview.rotation.y = wedge_turn(slices, gone)
	# The blade lies along the cut, with the handle past the rim where a thumb can't hide it.
	_knife.visible = true
	var along := deg_to_rad((gone + slices) * CutMath.DEGREES_PER_SLICE)
	var out := Vector3(cos(along), 0, -sin(along))
	var size := 1.25
	_knife.basis = Basis(out.cross(Vector3.UP), Vector3.UP, -out) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 2)
	_knife.basis = _knife.basis.scaled(Vector3.ONE * size)
	_knife.position = out * 0.74 + Vector3(0, TOP + 0.06, 0)


func clear_aim() -> void:
	aimed = 0
	_preview.visible = false
	_knife.visible = false


## A solid wedge where the knife was, ready to fly to the scale. Call before set_remaining.
func make_piece(slices: int) -> Node3D:
	var piece := Node3D.new()
	var shape := MeshInstance3D.new()
	shape.mesh = wedge_mesh(slices)
	_dress(shape)
	var middle := shape.mesh.get_aabb().get_center()
	middle.y = 0.0
	shape.position = -middle
	piece.add_child(shape)
	var turn := Basis(Vector3.UP, wedge_turn(slices, Cheeses.SLICES - remaining))
	piece.set_meta("from", _turn.global_transform * Transform3D(turn, turn * middle))
	return piece
