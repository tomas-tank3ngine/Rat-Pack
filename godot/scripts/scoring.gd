class_name Scoring
extends RefCounted
## How happy a rat is with its cheese. The Unity game's ratings, but weight counts in full: there it
## was 60% of the score, so with the right cheese even a hopeless cut was "OK".

const WORST := 4
## A perfect weight of the wrong cheese is "OK".
const WRONG_CHEESE := 2
const RATINGS := ["Perfect", "Good", "OK", "Bad", "Terrible"]
const STARS := [0.25, 0.0, 0.0, -0.25, -0.5]
## The worst rating that still earns the bonus for doing it in one cut.
const ONE_CUT_UP_TO := 1


## `pile` is what's on the scale: [{"cheese", "grams"}]. The bonus is for a good weight in one cut.
static func judge(order: Dictionary, pile: Array, one_cut_bonus: float) -> Dictionary:
	var grams := 0
	var wrong := ""
	for piece: Dictionary in pile:
		grams += piece.grams
		if piece.cheese != order.cheese and not wrong:
			wrong = piece.cheese
	# A point for each slice off, to the nearest slice. Heavier cheeses get more room.
	var points := mini(roundi(absf(grams - order.grams) / Cheeses.ALL[order.cheese].slice_grams), WORST)
	if wrong:
		points = mini(points + WRONG_CHEESE, WORST)
	var one_cut := pile.size() == 1 and points <= ONE_CUT_UP_TO
	var bonus := one_cut_bonus if one_cut else 0.0
	return {
		"points": points,
		"rating": RATINGS[points],
		"stars": STARS[points] + bonus,
		"bonus": bonus,
		"one_cut": one_cut,
		## The first cheese on the scale that wasn't asked for, or "".
		"wrong_cheese": wrong,
		"cut_grams": grams,
		"asked_grams": int(order.grams),
	}
