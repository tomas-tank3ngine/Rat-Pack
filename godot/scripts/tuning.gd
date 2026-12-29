class_name Tuning
extends RefCounted
## Numbers to try while playtesting. Only test builds can change them.

const PATH := "user://tuning.cfg"
## Goes up when a default changes, so values saved by an older build are dropped.
const VERSION := 1

## name: [default, least, most, step]
const SLIDERS := {
	"patience": [1.0, 0.5, 3.0, 0.05],
	"cut_cost": [0.2, 0.0, 0.5, 0.05],
	"start_stars": [3.0, 1.0, 5.0, 0.25],
	"bin_cost": [0.25, 0.0, 1.0, 0.25],
	"first_cut_bonus": [0.25, 0.0, 1.0, 0.25],
	"give_up_cost": [1.0, 0.0, 2.0, 0.25],
	"max_tilt": [16.0, 4.0, 25.0, 1.0],
	"tilt_speed": [6.0, 1.0, 15.0, 0.5],
}

## Multiplies how long every rat waits.
var patience: float = 1.0
## The share of a full patience bar that each cut after the first uses up.
var cut_cost: float = 0.2
var start_stars: float = 3.0
var bin_cost: float = 0.25
## For a good weight on the first cut.
var first_cut_bonus: float = 0.25
var give_up_cost: float = 1.0
## How far the scale leans, in degrees, and how quickly.
var max_tilt: float = 16.0
var tilt_speed: float = 6.0
## Every level open, for testing. Never saved.
var all_levels := false


func reset() -> void:
	for key in SLIDERS:
		set(key, SLIDERS[key][0])
	all_levels = false


func is_changed(key: String) -> bool:
	return not is_equal_approx(get(key), SLIDERS[key][0])


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("tuning", "version", VERSION)
	for key in SLIDERS:
		file.set_value("tuning", key, get(key))
	file.save(PATH)


func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK or file.get_value("tuning", "version", 0) != VERSION:
		return
	for key in SLIDERS:
		var value: Variant = file.get_value("tuning", key, SLIDERS[key][0])
		if value is float or value is int:
			set(key, clampf(value, SLIDERS[key][1], SLIDERS[key][2]))
