class_name Shift
extends RefCounted
## One level being played: the rats, their orders, the wheels and the scale.
## Knows nothing about drawing or touch, so tests can play it.

signal rat_came
signal was_cut(piece: Dictionary, rest: PackedVector2Array)
## A cut used up some patience. Both are shares of a full bar.
signal patience_hit(before: float, after: float)
signal served(result: Dictionary)
signal gave_up
signal binned(grams: int)
signal fresh_wheel(cheese: String)
signal finished(cleared: bool)

enum State { ARRIVING, WAITING, LEAVING, OVER }

const MAX_STARS := 5.0
const ARRIVE_TIME := 1.1
const LEAVE_TIME := 1.7
## A cut never takes the last of the patience: there are always this many seconds to serve it.
const LAST_CHANCE := 1.5
## Cheese never runs out. The smaller part of a cut goes on the scale, so there must be over twice
## what's still missing. This many slices over, so that half of what's left is never the answer.
const SPARE := 2
## Any less than this many slices is a scrap, and gets swapped for a whole wheel.
const SCRAPS := 10

var level: int
var info: Dictionary
var tuning: Tuning
var state: int = State.ARRIVING
var stars := 3.0
var cleared := false

var orders: Array[Dictionary] = []
var turn := 0
var order: Dictionary:
	get:
		return orders[mini(turn, orders.size() - 1)]
var patience := 0.0
var patience_total := 0.0

var chosen := ""
## The outline of what's left of each cheese.
var shapes := {}
## The pieces on the scale, each {"cheese", "shape", "grams"}, in the order they were cut.
var pile: Array[Dictionary] = []
## Cuts made for this rat, binned ones too. The first is free.
var cuts := 0

var served_count := 0
var perfect := 0
## Rats served well on the first cut.
var first_cuts := 0
var lost := 0
var wasted := 0

var _clock := 0.0


func _init(which: int, how: Tuning, seed_value := 0) -> void:
	level = which
	info = Levels.get_level(level)
	tuning = how
	stars = tuning.start_stars
	orders = make_orders(level, seed_value)
	for cheese in info.cheeses:
		shapes[cheese] = CutMath.wheel()
	# Start on the new cheese when there is one, otherwise the first.
	chosen = info.get("introduces", info.cheeses[0])
	patience_total = info.patience * tuning.patience
	patience = patience_total


static func make_orders(which: int, seed_value: int) -> Array[Dictionary]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([which, seed_value])
	var about := Levels.get_level(which)
	var cheeses: Array[String] = []
	if about.has("introduces"):
		cheeses = [about.introduces, about.introduces]
	var rest: Array[String] = []
	for cheese in about.cheeses:
		if cheese not in cheeses:
			rest.append(cheese)
	while cheeses.size() + rest.size() < about.rats:
		rest.append(about.cheeses[random.randi_range(0, about.cheeses.size() - 1)])
	while not rest.is_empty():
		cheeses.append(rest.pop_at(random.randi_range(0, rest.size() - 1)))

	var made: Array[Dictionary] = []
	for cheese in cheeses:
		var slices := random.randi_range(about.least, about.most)
		if not made.is_empty() and made[-1].cheese == cheese and made[-1].slices == slices:
			slices = about.least if slices == about.most else slices + 1
		made.append({
			"cheese": cheese,
			"slices": slices,
			"grams": slices * int(Cheeses.ALL[cheese].slice_grams),
			"rat": made.size() % 3,
		})
	return made


func step(dt: float) -> void:
	match state:
		State.ARRIVING:
			_clock += dt
			if _clock >= ARRIVE_TIME:
				state = State.WAITING
				_swap_small_wheels()
				rat_came.emit()
		State.WAITING:
			patience = maxf(patience - dt, 0.0)
			if patience == 0.0:
				_lose_the_rat()
		State.LEAVING:
			_clock += dt
			if _clock >= LEAVE_TIME:
				turn += 1
				cuts = 0
				_clock = 0.0
				patience = patience_total
				state = State.ARRIVING


func over() -> bool:
	return state == State.OVER


## A rat is at the counter, waiting.
func can_serve() -> bool:
	return state == State.WAITING


func can_cut() -> bool:
	return can_serve()


func patience_left() -> float:
	return patience / patience_total


## Grams on the scale, all pieces together.
func on_scale() -> int:
	return pile.reduce(func(sum: int, piece: Dictionary) -> int: return sum + piece.grams, 0)


func balance() -> float:
	return CutMath.balance(on_scale(), order.grams)


func choose(cheese: String) -> bool:
	if over() or not shapes.has(cheese):
		return false
	chosen = cheese
	return true


## Grams left of a cheese.
func left(cheese: String) -> float:
	return CutMath.grams(shapes[cheese], cheese)


## Cuts the chosen cheese along a drawn line and adds the piece to the scale. The turn goes on, but
## every cut after a rat's first costs patience, so chipping away until the scale is level doesn't pay.
## False if the line doesn't get across.
func cut(line: PackedVector2Array) -> bool:
	if not can_cut():
		return false
	var parts := CutMath.split(shapes[chosen], line)
	if parts.is_empty():
		return false
	shapes[chosen] = parts.rest
	# Whole grams, so what the player is told is exactly what is judged.
	var piece := {"cheese": chosen, "shape": parts.piece, "grams": roundi(CutMath.grams(parts.piece, chosen))}
	pile.append(piece)
	was_cut.emit(piece, parts.rest)
	cuts += 1
	if cuts > 1:
		_use_patience()
	_swap_small_wheels()
	return true


func _use_patience() -> void:
	var before := patience_left()
	patience = maxf(patience - tuning.cut_cost * patience_total, minf(patience, LAST_CHANCE))
	if patience_left() < before:
		patience_hit.emit(before, patience_left())


func serve() -> bool:
	if not can_serve() or pile.is_empty():
		return false
	var result := Scoring.judge(order, pile, cuts, tuning.first_cut_bonus)
	pile.clear()
	served_count += 1
	if result.points == 0:
		perfect += 1
	if result.first_cut:
		first_cuts += 1
	_add_stars(result.stars)
	state = State.LEAVING
	_clock = 0.0
	served.emit(result)
	_end_if_done()
	return true


## Clears the scale for some of your stars. The same rat keeps waiting.
func bin() -> bool:
	if not can_serve() or pile.is_empty():
		return false
	var grams := on_scale()
	wasted += grams
	pile.clear()
	_add_stars(-tuning.bin_cost)
	binned.emit(grams)
	if stars <= 0.0:
		_end(false)
	else:
		_swap_small_wheels()
	return true


func _lose_the_rat() -> void:
	lost += 1
	wasted += on_scale()
	pile.clear()
	_add_stars(-tuning.give_up_cost)
	state = State.LEAVING
	_clock = 0.0
	gave_up.emit()
	_end_if_done()


func _add_stars(amount: float) -> void:
	stars = clampf(stars + amount, 0.0, MAX_STARS)


func _end_if_done() -> void:
	if stars <= 0.0:
		_end(false)
	elif turn >= orders.size() - 1:
		_end(stars >= Levels.STARS_TO_CLEAR)


func _end(won: bool) -> void:
	state = State.OVER
	cleared = won
	finished.emit(won)


## Swaps any cheese that's too small to be useful.
func _swap_small_wheels() -> void:
	var missing := maxi(order.grams - on_scale(), 0)
	for cheese in shapes:
		var slice: int = Cheeses.ALL[cheese].slice_grams
		var needed := SCRAPS * slice
		if cheese == order.cheese:
			needed = maxi(needed, missing * 2 + SPARE * slice)
		if left(cheese) < needed:
			shapes[cheese] = CutMath.wheel()
			fresh_wheel.emit(cheese)
