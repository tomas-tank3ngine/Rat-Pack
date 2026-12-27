class_name CutMath
extends RefCounted
## Turns an angle round the wheel into slices, and a weight into a tilt.

const DEGREES_PER_SLICE := 360.0 / Cheeses.SLICES


## `degrees` goes round the wheel from its cut edge, the way slices come off.
## Snaps to the nearest slice line: at least one, never more than is left.
static func slices_for_angle(degrees: float, remaining: int) -> int:
	if remaining <= 0:
		return 0
	var angle := fposmod(degrees, 360.0)
	# Past the end of the cheese, go to whichever end is closer. On a whole wheel the
	# two ends touch, so leave a little room for a thumb that wobbles over the edge.
	var end := minf(remaining * DEGREES_PER_SLICE, 360.0 - DEGREES_PER_SLICE)
	if angle > (end + 360.0) / 2.0:
		return 1
	return clampi(roundi(angle / DEGREES_PER_SLICE), 1, remaining)


## -1 is an empty scale, 0 is spot on, and 1 is far too much.
static func balance(grams: float, asked: float) -> float:
	if grams <= 0.0:
		return -1.0
	if asked <= 0.0:
		return 0.0
	return clampf((grams - asked) / asked, -1.0, 1.0)
