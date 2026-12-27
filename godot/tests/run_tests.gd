extends SceneTree
## Plays the rules with no screen. Run: godot --headless --path godot -s tests/run_tests.gd

const DT := 1.0 / 60.0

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


func serve(shift: Shift, off := 0) -> void:
	shift.choose(shift.order.cheese)
	check(shift.cut(shift.order.slices + off), "can cut")
	check(shift.serve(), "can serve")


# --- cutting ----------------------------------------------------------------

func test_angle_snaps_to_the_nearest_slice() -> void:
	same(CutMath.slices_for_angle(0.1, 32), 1, "at least one")
	same(CutMath.slices_for_angle(38.7, 32), 3, "3.44 slices")
	same(CutMath.slices_for_angle(39.8, 32), 4, "3.54 slices")
	same(CutMath.slices_for_angle(399.8, 32), 4, "wraps round")
	same(CutMath.slices_for_angle(200.0, 5), 5, "never more than is left")
	same(CutMath.slices_for_angle(50.0, 0), 0, "nothing left")


func test_just_behind_the_cut_edge_is_a_thin_slice_not_the_whole_wheel() -> void:
	same(CutMath.slices_for_angle(357.0, 32), 1, "a thumb that wobbles over the edge")
	same(CutMath.slices_for_angle(340.0, 32), 30, "further back is still a big piece")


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
	for off in 7:
		for way in [-1, 1]:
			var got := Scoring.judge(order, "gouda", 8 + off * way)
			var points := mini(off, 4)
			same(got.points, points, "%d slices off" % off)
			same(got.rating, wanted[points][0], "rating")
			near(got.stars, wanted[points][1], "stars")


func test_wrong_cheese() -> void:
	var order := {"cheese": "gouda", "slices": 12, "grams": 120}
	var got := Scoring.judge(order, "cheddar", 8)
	same(got.right_cheese, false, "knows it's the wrong one")
	same(got.points, 2, "right weight, wrong cheese")
	same(got.cut_grams, 120, "grams go by the cheese that was cut")
	same(Scoring.judge(order, "cheddar", 1).points, 4, "wrong in every way")


# --- a level ----------------------------------------------------------------

func test_one_piece_at_a_time() -> void:
	var shift := at_counter()
	check(shift.cut(5), "first cut")
	same(shift.remaining.gouda, 27, "slices come off the wheel")
	check(not shift.cut(5), "second cut is refused")
	same(shift.remaining.gouda, 27, "and takes nothing")
	check(shift.serve(), "serve")
	check(not shift.serve(), "nothing left to serve")
	check(not shift.bin(), "or bin")


func test_no_cutting_without_a_rat() -> void:
	var shift := Shift.new(1, Tuning.new(), 1)
	check(not shift.cut(5), "nobody at the counter yet")
	same(shift.remaining.gouda, 32, "wheel untouched")


func test_cut_is_held_to_the_wheel() -> void:
	var shift := at_counter()
	shift.remaining.gouda = 3
	check(shift.cut(20), "cuts what there is")
	same(shift.piece.slices, 3, "never more than is left")


func test_binning_wastes_and_costs() -> void:
	var shift := at_counter()
	shift.cut(6)
	check(shift.bin(), "bin it")
	near(shift.stars, 2.75, "a quarter star")
	same(shift.wasted, 6, "counted")
	same(shift.remaining.gouda, 26, "slices are gone")
	check(shift.piece.is_empty(), "scale is empty")
	check(shift.can_cut(), "can cut again")


func test_binning_the_last_of_your_stars_ends_it() -> void:
	var shift := at_counter()
	shift.stars = 0.25
	shift.cut(3)
	shift.bin()
	check(shift.over() and not shift.cleared, "zero stars ends the level")


func test_a_rat_gives_up() -> void:
	var shift := at_counter()
	shift.cut(4)
	var first := shift.order
	var log: Array = []
	shift.gave_up.connect(func() -> void: log.append("up"))
	run(shift, Levels.get_level(1).patience + 0.1)
	same(log, ["up"], "says so once")
	near(shift.stars, 2.0, "costs a star")
	same(shift.piece.get("slices"), 4, "the piece stays")
	wait_for_rat(shift)
	check(shift.order != first, "next rat")
	near(shift.balance(), CutMath.balance(40.0, shift.order.grams), "weighed against the new order")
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
	shift.remaining.gouda = shift.order.slices + 1
	var fresh: Array = []
	shift.fresh_wheel.connect(func(cheese: String) -> void: fresh.append(cheese))
	shift.cut(3)
	shift.bin()
	same(fresh, ["gouda"], "too little left for the order")
	same(shift.remaining.gouda, 32, "a whole wheel")


func test_every_order_can_be_cut_exactly() -> void:
	for level in range(1, Levels.COUNT + 1):
		for s in 200:
			var shift := Shift.new(level, Tuning.new(), s)
			while not shift.over():
				wait_for_rat(shift)
				if shift.over():
					break
				var cheese: String = shift.order.cheese
				if shift.remaining[cheese] < shift.order.slices + Shift.SPARE:
					check(false, "level %d seed %d: wheel too small" % [level, s])
					return
				shift.choose(cheese)
				shift.cut(shift.order.slices)
				if shift.balance() != 0.0:
					check(false, "an exact cut should level the scale")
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
		shift.cut(32)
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
	check(not shift.cut(3) and not shift.serve() and not shift.bin(), "all quiet")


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
	profile.taught = true
	profile.save()
	var again := Profile.new()
	again.path = SAVE
	again.load_saved()
	same(again.best(1), 2, "wedges")
	same(again.vibration, false, "settings")
	same(again.taught, true, "how to play")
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

## The least and most angle a mesh covers, in slices, after being turned.
func covers(mesh: Mesh, turn: float) -> Vector2:
	var most := -INF
	var least := INF
	for i in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if Vector2(point.x, point.z).length() < 0.05:
				continue
			# The model fills up to a full turn, so read its angles going back from there.
			var angle := 360.0 - fposmod(rad_to_deg(atan2(point.z, point.x)) + 0.01, 360.0)
			least = minf(least, angle)
			most = maxf(most, angle)
	return (Vector2(least, most) + Vector2.ONE * rad_to_deg(turn)) / CutMath.DEGREES_PER_SLICE


func test_every_wedge_fills_exactly_the_gap_it_leaves() -> void:
	for slices in range(1, 32):
		var shape := covers(WheelView.wedge_mesh(slices), 0.0)
		near(snappedf(shape.x, 0.01), 32 - slices, "wedge of %d starts" % slices)
		near(snappedf(shape.y, 0.01), 32, "wedge of %d ends" % slices)
	for gone in range(0, 32):
		for slices in range(1, 33 - gone):
			# A wedge runs from (32 - slices) to 32, then gets turned into place.
			var turned := rad_to_deg(WheelView.wedge_turn(slices, gone)) / CutMath.DEGREES_PER_SLICE
			near(fposmod(32 - slices + turned, 32.0), fposmod(gone, 32.0), "%d after %d starts at the edge" % [slices, gone])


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
