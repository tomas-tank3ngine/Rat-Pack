class_name ScaleView
extends Node3D
## The balance. Cheese goes on the left pan. Level is spot on, and it never shows a number.
## A broken one is stuck crooked, with a note on it.

const LEFT_END := Vector3(-0.698, -0.077, 0)
const RIGHT_END := Vector3(0.684, -0.077, 0)
## Top of a pan, below where it hangs.
const PAN_DEPTH := 0.535
const PIECE_SIZE := 0.52
## Where a broken scale is stuck: cheese side down with nothing on it.
const STUCK := 0.65

var tuning: Tuning
var balance := -1.0
var lean := -1.0
var broken := false:
	set(now):
		broken = now
		_note.visible = now
		lean = STUCK if now else balance
		_pose()

var holder := Node3D.new()
var _arm: MeshInstance3D
var _left: MeshInstance3D
var _right: MeshInstance3D
var _note := Node3D.new()


func _init(how: Tuning) -> void:
	tuning = how
	add_child(Parts.node("scale_stand", "scale"))
	_arm = Parts.node("scale_arm", "scale")
	_arm.position = Parts.place("scale_arm")
	add_child(_arm)
	_left = Parts.node("scale_pan_left", "scale")
	add_child(_left)
	_right = Parts.node("scale_pan_right", "scale")
	add_child(_right)
	holder.position = Vector3(0, -PAN_DEPTH, 0)
	_left.add_child(holder)
	var weight := Parts.node("money_bag")
	weight.scale = Vector3.ONE * 1.15
	weight.position = Vector3(0, -PAN_DEPTH, 0)
	_right.add_child(weight)
	_build_note()
	_pose()


func _build_note() -> void:
	var paper := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.78, 0.3)
	var look := StandardMaterial3D.new()
	look.albedo_color = Look.PAPER
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheet.material = look
	paper.mesh = sheet
	_note.add_child(paper)
	var words := Label3D.new()
	words.text = "BROKEN"
	words.font = Look.font()
	words.font_size = 96
	words.pixel_size = 0.0021
	words.outline_size = 0
	words.modulate = Color("d8372b")
	words.position.z = 0.01
	_note.add_child(words)
	_note.position = Vector3(0, Parts.place("scale_arm").y - 0.42, 0.22)
	_note.rotation = Vector3(-0.3, 0, 0.12)
	_note.visible = false
	add_child(_note)


func _process(delta: float) -> void:
	if broken:
		return
	lean = lerpf(lean, balance, 1.0 - exp(-tuning.tilt_speed * delta))
	_pose()


func _pose() -> void:
	# Counter-clockwise tips the left pan down, for too much cheese.
	_arm.rotation.z = deg_to_rad(lean * tuning.max_tilt)
	_left.position = _arm.transform * LEFT_END
	_right.position = _arm.transform * RIGHT_END
