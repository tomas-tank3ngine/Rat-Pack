extends SceneTree
## Plays the rules with no screen. Run: godot --headless --path godot -s tests/run_tests.gd

const DT := 1.0 / 60.0
const Lines := preload("res://tests/lines.gd")

var failures := 0
var checks := 0
var current := ""


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	for method in get_method_list():
		if method.name.begins_with("test_") and (only.is_empty() or method.name in only):
			current = method.name
			call(method.name)
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures or checks == 0 else 0)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL %s: %s" % [current, what])


func same(got: Variant, wanted: Variant, what: String) -> void:
	check(got == wanted, "%s: got %s, wanted %s" % [what, got, wanted])


func near(got: float, wanted: float, what: String) -> void:
	check(absf(got - wanted) < 0.001, "%s: got %s, wanted %s" % [what, got, wanted])


func run(shift: Shift, seconds: float) -> void:
	for i in roundi(seconds / DT):
		shift.step(DT)


## A level with its first rat standing at the counter.
func at_counter(level := 1, seed_value := 7) -> Shift:
	var shift := Shift.new(level, Tuning.new(), seed_value)
	wait_for_rat(shift)
	return shift


func wait_for_rat(shift: Shift) -> void:
	for i in 1000:
		if shift.can_serve() or shift.over():
			return
		shift.step(DT)
	check(false, "a rat should have come")


## Draws a line that takes this many grams off the chosen cheese.
func take(shift: Shift, grams: float) -> bool:
	return shift.cut(Lines.across(shift.shapes[shift.chosen], shift.chosen, grams))


func serve(shift: Shift, off := 0.0) -> void:
	shift.choose(shift.order.cheese)
	check(take(shift, shift.order.grams + off), "can cut")
	check(shift.serve(), "can serve")


# --- cutting ----------------------------------------------------------------

func grams_of(parts: Dictionary) -> float:
	return CutMath.grams(parts.piece, "gouda") if parts else -1.0


func close_to(got: float, wanted: float, room: float, what: String) -> void:
	check(absf(got - wanted) <= room, "%s: got %s, wanted %s" % [what, got, wanted])


func test_a_whole_wheel_weighs_what_it_says() -> void:
	for cheese in Cheeses.ALL:
		close_to(CutMath.grams(CutMath.wheel(), cheese), Cheeses.wheel_grams(cheese), 0.01, cheese)


func test_a_straight_line_takes_the_smaller_part() -> void:
	for grams in [10.0, 47.0, 83.0, 120.0, 155.0]:
		var line := Lines.across(CutMath.wheel(), "gouda", grams)
		var parts := CutMath.split(CutMath.wheel(), line)
		close_to(grams_of(parts), grams, 0.5, "smaller part")
		close_to(CutMath.grams(parts.rest, "gouda"), 320.0 - grams, 0.5, "what's left")
		line.reverse()
		close_to(grams_of(CutMath.split(CutMath.wheel(), line)), grams, 0.5, "the same drawn the other way")
	for grams in [200.0, 300.0]:
		close_to(grams_of(CutMath.split(CutMath.wheel(), Lines.across(CutMath.wheel(), "gouda", grams))), 320.0 - grams, 0.5, "past half way it's the other side")


func test_a_line_to_the_middle_and_out_cuts_a_wedge() -> void:
	for degrees in [30.0, 90.0, 135.0]:
		for from in [0.0, 77.0, 200.0, 330.0]:
			close_to(grams_of(CutMath.split(CutMath.wheel(), Lines.wedge(from, degrees))), 320.0 * degrees / 360.0, 1.5, "%d degrees from %d" % [degrees, from])


func test_one_line_to_the_middle_makes_the_next_wedge() -> void:
	var first := CutMath.split(CutMath.wheel(), Lines.wedge(-90.0, 60.0))
	# Stops a little short of the middle, as a finger does.
	var line := PackedVector2Array([Vector2.from_angle(deg_to_rad(15.0)) * 0.54, Vector2.from_angle(deg_to_rad(15.0)) * 0.04])
	close_to(grams_of(CutMath.split(first.rest, line)), 40.0, 3.0, "45 more degrees")


func test_a_line_over_a_gap_takes_the_biggest_chunk() -> void:
	# The gap faces the player, a little to the left, so the line leaves a small chunk and a big one.
	var left := CutMath.split(CutMath.wheel(), Lines.wedge(-150.0, 90.0)).rest as PackedVector2Array
	var parts := CutMath.split(left, PackedVector2Array([Vector2(-0.54, -0.1), Vector2(0.54, -0.1)]))
	check(parts.line[0].x > 0.0 and parts.line[-1].x > 0.0, "the one on the right, and the line shows only that")


func test_a_line_must_go_across() -> void:
	var wheel := CutMath.wheel()
	var nothing := {
		"no line": [], "a touch": [Vector2(0.1, 0.1)], "a touch that stays put": [Vector2(0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.1, 0.1)],
		"only to the middle": [Vector2(0.54, 0), Vector2.ZERO], "all inside": [Vector2(-0.2, 0), Vector2(0.2, 0.1)],
		"beside the cheese": [Vector2(-0.5, 0.55), Vector2(0.5, 0.55)], "a scratch at the edge": [Vector2(0.45, 0), Vector2(0.45, 0.03)],
	}
	for what in nothing:
		same(CutMath.split(wheel, PackedVector2Array(nothing[what])), {}, what)
	var circle := PackedVector2Array()
	for i in 40:
		circle.append(Vector2.from_angle(i / 36.0 * TAU) * 0.2)
	same(CutMath.split(wheel, circle), {}, "a hole in the middle")


func test_a_line_that_stops_just_short_still_cuts() -> void:
	var half := CutMath.split(CutMath.wheel(), PackedVector2Array([Vector2(-0.42, 0), Vector2(0, 0), Vector2(0.42, 0)]))
	close_to(grams_of(half), 160.0, 1.0, "both ends inside the rim")


func test_a_loop_in_the_line_is_ignored() -> void:
	var line := PackedVector2Array([Vector2(-0.54, 0.0), Vector2(0.0, 0.0)])
	for i in 25:
		line.append(Vector2(0.0, 0.1) + Vector2.from_angle(-PI / 2 + i / 24.0 * TAU) * 0.1)
	line.append(Vector2(0.54, 0.0))
	close_to(grams_of(CutMath.split(CutMath.wheel(), line)), 160.0, 4.0, "half")


## Whatever anyone scribbles, no cheese may appear, vanish or break.
func test_scribbles_never_break_the_cheese() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var cuts := 0
	for wheel in 60:
		var shape := CutMath.wheel()
		for i in 12:
			var at := Vector2.from_angle(random.randf() * TAU) * random.randf_range(0.2, 0.6)
			var way := (-at).angle() + random.randf_range(-0.7, 0.7)
			var line := PackedVector2Array([at])
			for j in random.randi_range(2, 60):
				way += random.randf_range(-0.6, 0.6)
				at += Vector2.from_angle(way) * random.randf_range(0.0, 0.06)
				line.append(at)
			var parts := CutMath.split(shape, line)
			if parts.is_empty():
				continue
			cuts += 1
			var before := Lines.size_of(shape)
			var piece := Lines.size_of(parts.piece)
			var rest := Lines.size_of(parts.rest)
			var fine: bool = piece > 0.0 and piece <= rest and absf(piece + rest - before) < before * 0.01 \
				and not Geometry2D.triangulate_polygon(parts.piece).is_empty() and not Geometry2D.triangulate_polygon(parts.rest).is_empty()
			if not fine:
				check(false, "wheel %d line %d: %s became %s and %s" % [wheel, i, before, piece, rest])
				return
			shape = parts.rest
			if CutMath.grams(shape, "gouda") < 40.0:
				break
	check(cuts > 150, "enough real cuts to mean something: %d" % cuts)


func test_scale_balance() -> void:
	near(CutMath.balance(0.0, 80.0), -1.0, "empty")
	near(CutMath.balance(80.0, 80.0), 0.0, "spot on")
	near(CutMath.balance(40.0, 80.0), -0.5, "half")
	near(CutMath.balance(120.0, 80.0), 0.5, "half too much")
	near(CutMath.balance(500.0, 80.0), 1.0, "far too much")
	near(CutMath.balance(80.0, 0.0), 0.0, "nobody waiting")


# --- scoring ----------------------------------------------------------------

func test_scoring_table() -> void:
	var order := {"cheese": "gouda", "slices": 8, "grams": 80}
	var wanted := [["Perfect", 0.5], ["Good", 0.25], ["OK", 0.0], ["Bad", -0.25], ["Terrible", -0.5]]
	# Grams off, and the row it should land on. Gouda moves down a row every 10 g.
	for row: Array in [[0, 0], [4, 0], [5, 1], [14, 1], [15, 2], [24, 2], [25, 3], [34, 3], [35, 4], [70, 4]]:
		for way in [-1, 1]:
			var got := Scoring.judge(order, "gouda", 80 + row[0] * way)
			same(got.points, row[1], "%d g off" % row[0])
			same(got.rating, wanted[row[1]][0], "rating")
			near(got.stars, wanted[row[1]][1], "stars")
	same(Scoring.judge({"cheese": "parmesan", "slices": 8, "grams": 160}, "parmesan", 169).points, 0, "heavier cheese gets more room")


func test_wrong_cheese() -> void:
	var order := {"cheese": "gouda", "slices": 12, "grams": 120}
	var got := Scoring.judge(order, "cheddar", 120)
	same(got.right_cheese, false, "knows it's the wrong one")
	same(got.points, 2, "right weight, wrong cheese")
	same(got.cut_grams, 120, "grams")
	same(Scoring.judge(order, "cheddar", 15).points, 4, "wrong in every way")


# --- a level ----------------------------------------------------------------

func test_one_piece_at_a_time() -> void:
	var shift := at_counter()
	check(take(shift, 53), "first cut")
	close_to(shift.piece.grams, 53, 1, "weighed to the gram")
	near(shift.piece.grams, roundf(shift.piece.grams), "in whole grams")
	close_to(shift.left("gouda"), 267, 1, "comes off the wheel")
	var left := shift.left("gouda")
	check(not take(shift, 50), "second cut is refused")
	near(shift.left("gouda"), left, "and takes nothing")
	check(shift.serve(), "serve")
	check(not shift.serve(), "nothing left to serve")
	check(not shift.bin(), "or bin")


func test_no_cutting_without_a_rat() -> void:
	var shift := Shift.new(1, Tuning.new(), 1)
	check(not take(shift, 50), "nobody at the counter yet")
	close_to(shift.left("gouda"), 320, 0.01, "wheel untouched")


func test_a_line_that_misses_changes_nothing() -> void:
	var shift := at_counter()
	check(not shift.cut(PackedVector2Array([Vector2(0.5, 0), Vector2.ZERO])), "only half way")
	check(shift.piece.is_empty() and shift.can_cut(), "try again")
	near(shift.stars, 3.0, "for free")


func test_binning_wastes_and_costs() -> void:
	var shift := at_counter()
	take(shift, 60)
	var grams: int = shift.piece.grams
	check(shift.bin(), "bin it")
	near(shift.stars, 2.75, "a quarter star")
	same(shift.wasted, grams, "counted")
	close_to(shift.left("gouda"), 260, 1, "it's gone")
	check(shift.piece.is_empty(), "scale is empty")
	check(shift.can_cut(), "can cut again")


func test_binning_the_last_of_your_stars_ends_it() -> void:
	var shift := at_counter()
	shift.stars = 0.25
	take(shift, 30)
	shift.bin()
	check(shift.over() and not shift.cleared, "zero stars ends the level")


func test_a_rat_gives_up() -> void:
	var shift := at_counter()
	take(shift, 40)
	var grams: int = shift.piece.grams
	var first := shift.order
	var log: Array = []
	shift.gave_up.connect(func() -> void: log.append("up"))
	run(shift, Levels.get_level(1).patience + 0.1)
	same(log, ["up"], "says so once")
	near(shift.stars, 2.0, "costs a star")
	same(shift.piece.get("grams"), grams, "the piece stays")
	wait_for_rat(shift)
	check(shift.order != first, "next rat")
	near(shift.balance(), CutMath.balance(grams, shift.order.grams), "weighed against the new order")
	check(shift.serve(), "and can be served to them")


func test_patience_waits_for_the_rat_to_arrive() -> void:
	var shift := Shift.new(1, Tuning.new(), 1)
	shift.step(DT)
	near(shift.patience_left(), 1.0, "full while walking in")
	wait_for_rat(shift)
	run(shift, 1.0)
	check(shift.patience_left() < 1.0, "then runs down")


func test_a_small_wheel_is_replaced_when_needed() -> void:
	var shift := at_counter()
	shift.shapes.gouda = CutMath.split(CutMath.wheel(), Lines.across(CutMath.wheel(), "gouda", shift.order.grams * 1.5)).piece
	var fresh: Array = []
	shift.fresh_wheel.connect(func(cheese: String) -> void: fresh.append(cheese))
	take(shift, 20)
	shift.bin()
	same(fresh, ["gouda"], "too little left for the order")
	close_to(shift.left("gouda"), 320, 0.01, "a whole wheel")


## The smaller part goes on the scale, so the cheese has to be over twice the order.
func test_every_order_can_be_cut() -> void:
	for level in range(1, Levels.COUNT + 1):
		for s in 30:
			var shift := Shift.new(level, Tuning.new(), s)
			while not shift.over():
				wait_for_rat(shift)
				if shift.over():
					break
				var cheese: String = shift.order.cheese
				if shift.left(cheese) < shift.order.grams * 2:
					check(false, "level %d seed %d: cheese too small" % [level, s])
					return
				shift.choose(cheese)
				take(shift, shift.order.grams)
				if absf(shift.piece.grams - shift.order.grams) > 1:
					check(false, "level %d seed %d: wanted %s, got %s" % [level, s, shift.order.grams, shift.piece.grams])
					return
				shift.serve()
			if not shift.cleared or shift.stars != 5.0:
				check(false, "level %d seed %d: perfect play should get 5 stars" % [level, s])
				return
	check(true, "all fine")


func test_orders_follow_the_level() -> void:
	for level in range(1, Levels.COUNT + 1):
		var info := Levels.get_level(level)
		for s in 100:
			var orders := Shift.make_orders(level, s)
			var seen := {}
			for order in orders:
				seen[order.cheese] = true
				var fits: bool = order.slices >= info.least and order.slices <= info.most \
					and order.grams == order.slices * Cheeses.ALL[order.cheese].slice_grams
				if not fits:
					check(false, "level %d: %s" % [level, order])
					return
			same(orders.size(), info.rats, "rats in level %d" % level)
			same(seen.size(), info.cheeses.size(), "every cheese asked for in level %d" % level)
			if info.has("introduces"):
				check(orders[0].cheese == info.introduces and orders[1].cheese == info.introduces, "new cheese first")


func test_no_two_orders_in_a_row_are_the_same() -> void:
	for level in range(1, Levels.COUNT + 1):
		for s in 100:
			var orders := Shift.make_orders(level, s)
			for i in range(1, orders.size()):
				if orders[i].cheese == orders[i - 1].cheese and orders[i].slices == orders[i - 1].slices:
					check(false, "level %d seed %d repeats an order" % [level, s])
					return
	check(true, "fine")


func test_levels_go_one_two_three_cheeses() -> void:
	same(Levels.COUNT, 9, "nine levels")
	for level in range(1, 10):
		same(Levels.get_level(level).cheeses.size(), ceili(level / 3.0), "cheeses in level %d" % level)


func test_awful_cutting_loses() -> void:
	var shift := at_counter()
	while not shift.over():
		wait_for_rat(shift)
		if shift.over():
			break
		take(shift, 158)
		shift.serve()
	check(not shift.cleared, "not cleared")


func test_doing_nothing_loses_every_level() -> void:
	for level in range(1, Levels.COUNT + 1):
		var shift := Shift.new(level, Tuning.new(), 3)
		run(shift, 400.0)
		check(shift.over() and not shift.cleared, "level %d" % level)
		near(shift.stars, 0.0, "out of stars")


func test_only_unlocked_cheeses_can_be_chosen() -> void:
	var shift := at_counter()
	check(not shift.choose("parmesan"), "not in level 1")
	same(shift.chosen, "gouda", "stays put")


func test_wedges() -> void:
	same(Levels.wedges(2.75), 0, "not cleared")
	same(Levels.wedges(3.0), 1, "cleared")
	same(Levels.wedges(3.75), 1, "one")
	same(Levels.wedges(4.0), 2, "two")
	same(Levels.wedges(4.5), 3, "three")


func test_finishing_says_so_once_and_then_nothing_works() -> void:
	var shift := at_counter()
	var ends: Array = []
	shift.finished.connect(func(cleared: bool) -> void: ends.append(cleared))
	while not shift.over():
		wait_for_rat(shift)
		if not shift.over():
			serve(shift)
	run(shift, 5.0)
	same(ends, [true], "once")
	check(not take(shift, 30) and not shift.serve() and not shift.bin(), "all quiet")


# --- saved progress ---------------------------------------------------------

const SAVE := "user://test_profile.cfg"


func fresh_profile() -> Profile:
	DirAccess.remove_absolute(SAVE)
	var profile := Profile.new()
	profile.path = SAVE
	return profile


func test_levels_unlock_in_order() -> void:
	var profile := fresh_profile()
	check(profile.unlocked(1) and not profile.unlocked(2), "only the first")
	profile.record(1, 0)
	check(not profile.unlocked(2), "a loss unlocks nothing")
	profile.record(1, 1)
	check(profile.unlocked(2) and not profile.unlocked(3), "the next one")
	check(not profile.unlocked(10) and not profile.unlocked(0), "no level past the end")


func test_best_result_is_kept() -> void:
	var profile := fresh_profile()
	profile.record(1, 3)
	profile.record(1, 1)
	same(profile.best(1), 3, "a worse replay changes nothing")
	profile.record(2, 2)
	same(profile.total(), 5, "wedges add up")
	check(not profile.finished(), "not done")
	for level in range(1, 10):
		profile.record(level, 1)
	check(profile.finished(), "all nine")


func test_progress_survives_a_restart() -> void:
	var profile := fresh_profile()
	profile.record(1, 2)
	profile.vibration = false
	profile.taught_drawing = true
	profile.save()
	var again := Profile.new()
	again.path = SAVE
	again.load_saved()
	same(again.best(1), 2, "wedges")
	same(again.vibration, false, "settings")
	same(again.taught_drawing, true, "how to play")
	same(again.sound, true, "the rest as they were")


func test_a_damaged_save_starts_fresh() -> void:
	for junk in ["", "%%% not a save [[[", "[progress]\nwedges=\"hello\"\n", "[progress]\nwedges={99: 3, 1: 55, \"x\": 2, 2: -4}\n[settings]\nsound=\"loud\"\n"]:
		var profile := fresh_profile()
		var file := FileAccess.open(SAVE, FileAccess.WRITE)
		file.store_string(junk)
		file.close()
		profile.load_saved()
		check(profile.best(1) >= 0 and profile.best(1) <= 3, "level 1 makes sense")
		same(profile.best(2), 0, "level 2")
		check(profile.total() <= 3, "nothing from levels that don't exist")
		same(profile.sound, true, "sound")


func test_tuning_resets_and_saves() -> void:
	var tuning := Tuning.new()
	for key in Tuning.SLIDERS:
		var info: Array = Tuning.SLIDERS[key]
		same(tuning.get(key), info[0], "%s starts at its default" % key)
		check(info[0] >= info[1] and info[0] <= info[2], "%s is in range" % key)
	tuning.set("patience", 2.0)
	var shift := Shift.new(1, tuning, 1)
	near(shift.patience_total, 80.0, "patience slider works")


# --- the models -------------------------------------------------------------

## How much cheese a mesh holds, and whether every face points outwards.
func volume(mesh: Mesh) -> float:
	var sum := 0.0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: Variant = arrays[Mesh.ARRAY_INDEX]
		var corners: PackedInt32Array = order if order else PackedInt32Array(range(points.size()))
		for k in range(0, corners.size(), 3):
			# Godot's faces go clockwise, so this is turned round.
			sum += points[corners[k]].dot(points[corners[k + 2]].cross(points[corners[k + 1]])) / 6.0
	return sum


func test_cheese_models_are_solid_and_match_the_weight() -> void:
	var whole := volume(WheelView.build(CutMath.wheel()))
	close_to(whole, PI * CutMath.RADIUS * CutMath.RADIUS * WheelView.TOP, 0.005, "a whole wheel")
	for line: PackedVector2Array in [Lines.wedge(20, 70), Lines.wedge(-90, 130), Lines.across(CutMath.wheel(), "gouda", 60), Lines.across(CutMath.wheel(), "gouda", 140)]:
		var parts := CutMath.split(CutMath.wheel(), line)
		var piece := volume(WheelView.build(parts.piece))
		close_to(piece + volume(WheelView.build(parts.rest)), whole, whole * 0.01, "the two parts make the whole")
		close_to(piece / whole * 320.0, grams_of(parts), 5.0, "looks as heavy as it is")


# --- words ------------------------------------------------------------------

func test_star_words() -> void:
	same(Look.star_change(0.5), "+½ star", "half")
	same(Look.star_change(-0.25), "−¼ star", "quarter")
	same(Look.star_change(-1.0), "−1 star", "one")
	same(Look.star_change(0.0), "no change", "none")
	same(Look.star_count(2.75), "2¾ stars", "mixed")
	same(Look.star_count(0.0), "0 stars", "zero")
	for letter in "½¼¾−×":
		check(Look.font().has_char(letter.unicode_at(0)), "the font can write " + letter)
