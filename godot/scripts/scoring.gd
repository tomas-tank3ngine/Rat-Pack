class_name Scoring
extends RefCounted
## How happy a rat is with its cheese. The same ratings and stars as the Unity game, but
## weight counts in full. There it was 60% of the score, so with the right cheese even a
## hopeless cut was "OK", and a level with one cheese couldn't be lost by cutting badly.

const WORST := 4
## A perfect weight of the wrong cheese is "OK".
const WRONG_CHEESE := 2
const RATINGS := ["Perfect", "Good", "OK", "Bad", "Terrible"]
const STARS := [0.5, 0.25, 0.0, -0.25, -0.5]


static func judge(order: Dictionary, cheese: String, grams: int) -> Dictionary:
	var slice_grams: int = Cheeses.ALL[cheese].slice_grams
	# A point for each slice off, to the nearest slice. Heavier cheeses get more room.
	var weight_points := mini(roundi(absf(grams - order.grams) / slice_grams), WORST)
	var right: bool = cheese == order.cheese
	var points := mini(weight_points + (0 if right else WRONG_CHEESE), WORST)
	return {
		"points": points,
		"rating": RATINGS[points],
		"stars": STARS[points],
		"right_cheese": right,
		"cheese": cheese,
		"cut_grams": grams,
		"asked_grams": int(order.grams),
	}
