class_name Cheeses
extends RefCounted
## The cheeses. Each has its own weight, so the same order needs a different wedge.

const SLICES := 32

const ALL := {
	"gouda": {"name": "Gouda", "flavour": "soft", "slice_grams": 10, "color": Color("d8372b")},
	"cheddar": {"name": "Cheddar", "flavour": "mild", "slice_grams": 15, "color": Color("f2a21f")},
	"parmesan": {"name": "Parmesan", "flavour": "crumbly", "slice_grams": 20, "color": Color("e3cb7a")},
}


static func wheel_grams(cheese: String) -> int:
	return ALL[cheese].slice_grams * SLICES
