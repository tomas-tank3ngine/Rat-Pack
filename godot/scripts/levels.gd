class_name Levels
extends RefCounted
## Nine levels: three with one cheese, three with two, three with three. Each set goes from slow, to
## practice, to a rush. Then a last one where the scale is broken, so there's only your eye.

const COUNT := 10
## Finish with at least this many stars to clear a level.
const STARS_TO_CLEAR := 3.0

const _PACE := [
	{"title": "Take your time", "patience": 40.0, "least": 4, "most": 8},
	{"title": "Busy morning", "patience": 30.0, "least": 3, "most": 12},
	{"title": "Lunch rush", "patience": 22.0, "least": 3, "most": 14},
]
const _LAST := {"title": "Trust your eye", "patience": 35.0, "least": 4, "most": 12, "rats": 6, "broken_scale": true}
const _ORDER := ["gouda", "cheddar", "parmesan"]


static func get_level(level: int) -> Dictionary:
	if level == COUNT:
		var last := _LAST.duplicate()
		last.cheeses = _ORDER.duplicate()
		return last
	var set_number := (level - 1) / 3
	var step := (level - 1) % 3
	var info: Dictionary = _PACE[step].duplicate()
	info.cheeses = _ORDER.slice(0, set_number + 1)
	info.rats = 4 + set_number + step
	if step == 0:
		info.introduces = _ORDER[set_number]
	return info


## Wedges earned for finishing with this many stars. 0 is not cleared.
static func wedges(stars: float) -> int:
	if stars >= 4.5:
		return 3
	if stars >= 4.0:
		return 2
	return 1 if stars >= STARS_TO_CLEAR else 0
