class_name WheelView
extends Node3D
## One cheese on its board, the line being drawn on it, and the knife that follows the finger.

const TOP := 0.387
## A line can start this far out from the middle, as a share of the radius. Further out is a swipe.
const REACH := 1.5
## The side of the team's wheel, from the board up: [how far out, how high].
const SIDE := [[0.45, 0.0], [0.477, 0.087], [0.488, 0.193], [0.48, 0.283], [0.454, 0.38], [0.446, TOP]]
const LINE_WIDTH := 0.016
const KNIFE_LONG := 0.616
const KNIFE_SIZE := 0.85

var cheese: String
var shape := CutMath.wheel()
## The line so far, just as it was drawn.
var line := PackedVector2Array()
## Whether lifting now would cut.
var ready_to_cut := false

var _body := MeshInstance3D.new()
var _preview := MeshInstance3D.new()
var _mark := MeshInstance3D.new()
var _knife: MeshInstance3D
var _stale := false


func _init(which: String) -> void:
	cheese = which
	var board := Parts.node("board", "wood_light")
	board.scale = Vector3(0.94, 0.5, 1.28)
	board.position = Vector3(-0.18, -0.072, 0)
	add_child(board)
	add_child(_body)
	_preview.material_override = Parts.material("ghost_cut")
	_mark.material_override = Parts.material("cut_line")
	_knife = Parts.node("knife")
	for part: MeshInstance3D in [_preview, _mark, _knife]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	set_shape(shape)


func set_shape(left: PackedVector2Array) -> void:
	shape = left
	_body.mesh = build(shape)
	_dress(_body)
	clear_line()


func _dress(part: MeshInstance3D) -> void:
	part.set_surface_override_material(0, Parts.material(cheese + "_rind"))
	if part.mesh.get_surface_count() > 1:
		part.set_surface_override_material(1, Parts.material(cheese))


# --- drawing the line -------------------------------------------------------

## Where a finger is on top of the cheese, or null if it points past the counter.
func _under(camera: Camera3D, screen: Vector2) -> Variant:
	var top := Plane(global_basis.y.normalized(), to_global(Vector3(0, TOP, 0)))
	var hit: Variant = top.intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null:
		return null
	var at := to_local(hit)
	return Vector2(at.x, -at.z)


## Where a spot on the cheese is on the screen, for tests.
func screen_point(camera: Camera3D, at: Vector2) -> Vector2:
	return camera.unproject_position(to_global(Vector3(at.x, TOP, -at.y)))


## Puts the finger down. False if it's nowhere near the cheese.
func start_line(camera: Camera3D, screen: Vector2) -> bool:
	clear_line()
	var at: Variant = _under(camera, screen)
	if at == null or at.length() > CutMath.RADIUS * REACH:
		return false
	line.append(at)
	_stale = true
	return true


func draw_to(camera: Camera3D, screen: Vector2) -> void:
	var at: Variant = _under(camera, screen)
	if at != null and not line.is_empty():
		line.append(at)
		_stale = true


func clear_line() -> void:
	line.clear()
	ready_to_cut = false
	_stale = false
	_preview.visible = false
	_mark.visible = false
	_knife.visible = false


## Fingers move several times a frame. Working out the cut once a frame is enough.
func _process(_delta: float) -> void:
	if _stale:
		_stale = false
		_show_line()


func _show_line() -> void:
	var parts := CutMath.split(shape, line)
	ready_to_cut = not parts.is_empty()
	_preview.visible = ready_to_cut
	var runs: Array = [parts.line] if ready_to_cut else Geometry2D.intersect_polyline_with_polygon(CutMath.smooth(line), shape)
	if ready_to_cut:
		_preview.mesh = _lid(parts.piece)
	_mark.mesh = _ribbon(runs)
	_mark.visible = _mark.mesh != null
	# The tip is under the finger, and the handle leans away so the line stays in view.
	_knife.visible = true
	var handle := Vector3(0.5, 0.62, -0.6).normalized()
	var side := handle.cross(Vector3.UP).normalized()
	_knife.basis = Basis(side, side.cross(handle), -handle) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 2)
	_knife.basis = _knife.basis.scaled(Vector3.ONE * KNIFE_SIZE)
	_knife.position = Vector3(line[-1].x, TOP, -line[-1].y) + handle * KNIFE_LONG * KNIFE_SIZE


static func _on_top(at: Vector2, lift: float) -> Vector3:
	var held := at.limit_length(SIDE[-1][0])
	return Vector3(held.x, TOP + lift, -held.y)


static func _lid(part: PackedVector2Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(part):
		tool.add_vertex(_on_top(part[i], 0.003))
	return tool.commit()


static func _ribbon(runs: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var drawn := false
	for run: PackedVector2Array in runs:
		for i in run.size() - 1:
			var across := (run[i + 1] - run[i]).normalized().orthogonal() * LINE_WIDTH / 2.0
			# A little overlap closes the gaps at corners.
			var on := across.orthogonal() * 0.5
			var corners := [run[i] - across + on, run[i] + across + on, run[i + 1] + across - on, run[i + 1] - across - on]
			for corner in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(_on_top(corners[corner], 0.006))
			drawn = true
	return tool.commit() if drawn else null


# --- the cheese itself ------------------------------------------------------

static func _on_rim(at: Vector2) -> bool:
	return at.length() > CutMath.RADIUS * 0.998


## Where a corner of the outline is at one level up the side.
static func _at_level(at: Vector2, level: int) -> Vector3:
	var out: float = SIDE[level][0]
	var held := at.normalized() * out if _on_rim(at) else at.limit_length(out)
	return Vector3(held.x, SIDE[level][1], -held.y)


## A solid cheese from its outline. Surface 0 is rind and surface 1, if any, is cut faces.
static func build(outline: PackedVector2Array) -> ArrayMesh:
	var rind := SurfaceTool.new()
	var inside := SurfaceTool.new()
	rind.begin(Mesh.PRIMITIVE_TRIANGLES)
	inside.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := SIDE.size() - 1
	var cut_faces := false
	var along := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var is_rim := _on_rim(a) and _on_rim(b) and _on_rim((a + b) / 2.0)
		var turn := a.angle()
		var next_turn := turn + wrapf(b.angle() - turn, -PI, PI)
		var next_along := along + a.distance_to(b)
		cut_faces = cut_faces or not is_rim
		for level in top:
			for corner: Array in [[a, 0, 0], [a, 1, 0], [b, 1, 1], [a, 0, 0], [b, 1, 1], [b, 0, 1]]:
				var at := _at_level(corner[0], level + corner[1])
				if is_rim:
					rind.set_smooth_group(0)
					rind.set_uv(Vector2((next_turn if corner[2] else turn) / TAU * 3.0, 1.0 - at.y))
					rind.add_vertex(at)
				else:
					inside.set_smooth_group(-1)
					inside.set_uv(Vector2((next_along if corner[2] else along) * 1.6, 1.0 - at.y * 1.6))
					inside.add_vertex(at)
		along = next_along
	rind.generate_normals()
	_cap(rind, outline, top, Vector3.UP)
	_cap(rind, outline, 0, Vector3.DOWN)
	var made := rind.commit()
	if cut_faces:
		inside.generate_normals()
		inside.generate_tangents()
		inside.commit(made)
	return made


## The flat top or bottom. Worked out from where the corners really are at that height, because the
## rim is pulled in there and triangles made for the full outline could fold over.
static func _cap(tool: SurfaceTool, outline: PackedVector2Array, level: int, up: Vector3) -> void:
	var corners: Array[Vector3] = []
	var seen_from_above := PackedVector2Array()
	for point in outline:
		var at := _at_level(point, level)
		corners.append(at)
		seen_from_above.append(Vector2(at.x, at.z))
	var flat := Geometry2D.triangulate_polygon(seen_from_above)
	if flat.is_empty():
		flat = Geometry2D.triangulate_polygon(outline)
	for k in range(0, flat.size(), 3):
		var three := [corners[flat[k]], corners[flat[k + 1]], corners[flat[k + 2]]]
		# Godot's faces go clockwise.
		if (three[2] - three[0]).cross(three[1] - three[0]).dot(up) < 0.0:
			three.reverse()
		for at: Vector3 in three:
			tool.set_normal(up)
			tool.set_uv(Vector2(at.x + 0.5, at.z + 0.5))
			tool.add_vertex(at)


## The part that comes off, ready to fly to the scale.
func make_piece(part: PackedVector2Array) -> Node3D:
	var piece := Node3D.new()
	var solid := MeshInstance3D.new()
	solid.mesh = build(part)
	_dress(solid)
	var box := solid.mesh.get_aabb()
	var middle := box.get_center()
	middle.y = 0.0
	solid.position = -middle
	piece.add_child(solid)
	# How it lies on the scale: thin pieces flat on their side, like slices.
	var thin := _thinnest(part)
	if thin.length() < TOP * 0.8:
		var up := Vector3(thin.x, 0, -thin.y).normalized()
		var side := up.cross(Vector3.UP)
		piece.set_meta("lie", Basis(side, up, side.cross(up)).inverse())
		piece.set_meta("thick", thin.length())
	else:
		piece.set_meta("lie", Basis.IDENTITY)
		piece.set_meta("thick", TOP)
	piece.set_meta("from", global_transform * Transform3D(Basis.IDENTITY, middle))
	return piece


## Which way a part is thinnest, as long as it is thin.
static func _thinnest(part: PackedVector2Array) -> Vector2:
	var best := Vector2.INF
	for i in 18:
		var way := Vector2.from_angle(PI * i / 18.0)
		var least := INF
		var most := -INF
		for point in part:
			least = minf(least, point.dot(way))
			most = maxf(most, point.dot(way))
		if most - least < best.length():
			best = way * (most - least)
	return best
