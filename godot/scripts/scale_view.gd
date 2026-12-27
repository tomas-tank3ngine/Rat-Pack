class_name ScaleView
extends Node3D
## The balance. Cheese goes on the left pan. Level is spot on, and it never shows a number.

const LEFT_END := Vector3(-0.698, -0.077, 0)
const RIGHT_END := Vector3(0.684, -0.077, 0)
## Top of a pan, below where it hangs.
const PAN_DEPTH := 0.535
const PIECE_SIZE := 0.52

var tuning: Tuning
var balance := -1.0
var lean := -1.0

var holder := Node3D.new()
var _arm: MeshInstance3D
var _left: MeshInstance3D
var _right: MeshInstance3D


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
	_pose()


func _process(delta: float) -> void:
	lean = lerpf(lean, balance, 1.0 - exp(-tuning.tilt_speed * delta))
	_pose()


func _pose() -> void:
	# Counter-clockwise tips the left pan down, for too much cheese.
	_arm.rotation.z = deg_to_rad(lean * tuning.max_tilt)
	_left.position = _arm.transform * LEFT_END
	_right.position = _arm.transform * RIGHT_END
