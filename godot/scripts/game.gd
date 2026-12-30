extends Node
## Runs the app: which screen is showing, thumbs on the cheese, and saving.
## The rules live in shift.gd, and the shop is drawn by shop.gd.

const SWIPE := 140.0
## Goes up when the rules change enough that players should read them again.
const HOW_TO := 5
const RESULT_DELAY := 1.9

var tuning := Tuning.new()
var profile := Profile.new()
var sounds: Sounds
var shop: Shop
var shift: Shift
var hud := Hud.new()
var level_map: LevelMap
## The card on top, if any.
var card: Card
var paused := false
## Replaced by tests, so the same rats come every time.
var next_seed := func() -> int: return randi()

## Tests pretend the phone has a camera cutout: space lost at the top and bottom.
var test_insets := Vector2.ZERO

## The finger drawing a cut, or -1.
var _drawing := -1
var _swiping := -1
var _swipe_from := Vector2.ZERO
var _page := Control.new()


func _ready() -> void:
	# Every point the finger passes, not just one a frame.
	Input.use_accumulated_input = false
	if OS.is_debug_build():
		tuning.load_saved()
	profile.load_saved()
	sounds = Sounds.new(profile)
	add_child(sounds)
	shop = Shop.new(tuning)
	add_child(shop)
	var layer := CanvasLayer.new()
	add_child(layer)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_page)
	Look.full(_page)
	_page.add_child(hud)
	hud.pause_asked.connect(pause)
	hud.serve_asked.connect(serve)
	hud.bin_asked.connect(bin)
	hud.cheese_asked.connect(choose)
	level_map = LevelMap.new(profile, tuning)
	level_map.level_asked.connect(show_intro)
	level_map.settings_asked.connect(show_settings)
	level_map.credits_asked.connect(show_credits)
	_page.add_child(level_map)
	get_viewport().size_changed.connect(_fit)
	_fit.call_deferred()
	show_map()
	if profile.taught < HOW_TO:
		show_how_to()


func _fit() -> void:
	var window := DisplayServer.window_get_size()
	# Tall screens are filled. On wide ones, such as a browser, the shop keeps its shape in the middle.
	var base := get_window().content_scale_size
	var wide := window.x * base.y > window.y * base.x
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if wide else Window.CONTENT_SCALE_ASPECT_EXPAND
	var safe := DisplayServer.get_display_safe_area()
	var ratio := _page.size.x / maxf(window.x, 1.0)
	var top := 0.0
	var bottom := 0.0
	if OS.has_feature("mobile"):
		top = maxf(safe.position.y, 0.0) * ratio
		bottom = maxf(window.y - safe.end.y, 0.0) * ratio
	if test_insets != Vector2.ZERO:
		top = test_insets.x
		bottom = test_insets.y
	hud.fit(top, bottom)
	shop.fit(_page.size, top, bottom)


# --- screens ----------------------------------------------------------------

func show_map() -> void:
	close_card()
	shift = null
	paused = false
	_drop_line()
	shop.process_mode = Node.PROCESS_MODE_INHERIT
	shop.set_cheeses(["gouda"])
	shop.show_cheese("gouda", true)
	shop.weigher.balance = 0.0
	shop.weigher.broken = false
	hud.visible = false
	level_map.visible = true
	level_map.refresh()
	sounds.music("menu")


func _open(new_card: Card) -> void:
	close_card()
	card = new_card
	_page.add_child(card)
	for each: PaperButton in card.buttons.values():
		each.pressed.connect(sounds.play.bind("tap"))


func close_card() -> void:
	if card:
		card.queue_free()
		card = null


func show_intro(level: int) -> void:
	sounds.play("tap")
	var info := Levels.get_level(level)
	var made := Card.new().title("Level %d" % level).say(info.title, 56, Look.SOFT)
	if info.get("broken_scale", false):
		made.say("The scale is broken!", 64, Color("d8372b"))
		made.say("It won't move, whatever you cut. You'll have to judge the weight by eye.")
	if info.has("introduces"):
		var about: Dictionary = Cheeses.ALL[info.introduces]
		var whole := Cheeses.wheel_grams(info.introduces)
		made.say("New cheese: %s" % about.name, 64, Color("c07a00"))
		made.say("Rats call it \"%s\".\nA whole wheel weighs %d g,\nso a quarter is %d g." % [about.flavour, whole, whole / 4])
	else:
		for cheese in info.cheeses:
			made.say("%s: a whole wheel is %d g" % [Cheeses.ALL[cheese].name, Cheeses.wheel_grams(cheese)], 46)
	made.say("%d rats. Finish with 3 stars to clear it." % info.rats, 46, Look.SOFT)
	made.button("Open the shop", Look.GREEN, start.bind(level))
	made.button("Back", Look.PAPER, show_map)
	made.on_back = show_map
	_open(made)


func show_how_to() -> void:
	var from_level := shift != null
	var done := func() -> void:
		profile.taught = HOW_TO
		profile.save()
		if from_level:
			show_pause()
		else:
			close_card()
	var made := Card.new().title("How to play")
	made.say("A rat asks for some cheese by weight.")
	made.say("Draw a line right across the cheese and let go. The smaller part goes on the scale.")
	made.say("Too little? Cut some more, but each extra cut uses up the rat's patience.")
	made.say("Level is spot on. Cheese side down is too much.")
	made.say("Get it on the first cut for bonus stars!", 48, Color("c07a00"))
	made.say("Serve when you're happy with it. Or pay ¼ star to bin it all and start over.")
	made.button("Got it", Look.GREEN, done)
	made.on_back = done
	_open(made)


func show_settings() -> void:
	sounds.play("tap")
	var from_level := shift != null
	var made := Card.new().title("Settings")
	made.button("How to play", Look.GREEN, show_how_to)
	made.switch("Sound", profile.sound, func(on: bool) -> void: _set_option("sound", on))
	made.switch("Music", profile.music, func(on: bool) -> void: _set_option("music", on))
	if OS.has_feature("mobile") or OS.has_feature("web_android"):
		made.switch("Vibration", profile.vibration, func(on: bool) -> void: _set_option("vibration", on))
	if OS.is_debug_build() and not from_level:
		made.button("Tuning (test builds)", Look.PAPER, show_tuning)
	var back := show_pause if from_level else close_card
	made.button("Done", Look.CHEESE, back)
	made.on_back = back
	_open(made)


func _set_option(key: String, on: bool) -> void:
	profile.set(key, on)
	profile.save()
	sounds.refresh_music()
	if key == "vibration":
		sounds.buzz(30)


func show_tuning() -> void:
	var made := TuningCard.new(tuning)
	made.button("All levels %s" % ("open" if tuning.all_levels else "locked in order"), Look.PAPER, func() -> void:
		tuning.all_levels = not tuning.all_levels
		level_map.refresh()
		show_tuning())
	made.button("Reset", Look.PAPER, func() -> void:
		tuning.reset()
		tuning.save()
		level_map.refresh()
		show_tuning())
	made.button("Done", Look.CHEESE, close_card)
	made.on_back = close_card
	_open(made)


func show_credits() -> void:
	sounds.play("tap")
	var made := Card.new().title("Credits")
	_add_credits(made)
	made.button("Done", Look.CHEESE, close_card)
	made.on_back = close_card
	_open(made)


func _add_credits(to: Card) -> void:
	for who: Array in [
			["Grady Tarlin", "3D Artist", "d97700"], ["Giuls Varrasso", "3D Asset Developer", "4f9900"],
			["Tomas Martinez", "Programmer", "a800d0"], ["Franco Lee", "UI/UX Designer", "0078d4"]]:
		to.add(Look.label(who[0], 56, Color(who[2])))
		to.add(Look.label(who[1], 42, Look.SOFT))


func pause() -> void:
	if shift == null or shift.over() or paused:
		return
	sounds.play("tap")
	show_pause()


func show_pause() -> void:
	paused = true
	_drop_line()
	shop.process_mode = Node.PROCESS_MODE_DISABLED
	var made := Card.new().title("Paused")
	made.button("Resume", Look.GREEN, resume)
	made.button("Start again", Look.PAPER, start.bind(shift.level))
	made.button("Settings", Look.PAPER, show_settings)
	made.button("Leave", Look.RED, show_map)
	made.on_back = resume
	_open(made)


func resume() -> void:
	close_card()
	paused = false
	shop.process_mode = Node.PROCESS_MODE_INHERIT


# --- a level ----------------------------------------------------------------

func start(level: int) -> void:
	close_card()
	paused = false
	_drop_line()
	shop.process_mode = Node.PROCESS_MODE_INHERIT
	level_map.visible = false
	hud.visible = true
	shift = Shift.new(level, tuning, next_seed.call())
	shift.rat_came.connect(_rat_came)
	shift.was_cut.connect(_was_cut)
	shift.patience_hit.connect(_patience_hit)
	shift.served.connect(_served)
	shift.gave_up.connect(_gave_up)
	shift.binned.connect(_binned)
	shift.fresh_wheel.connect(_fresh_wheel)
	shift.finished.connect(_finished)
	shop.set_cheeses(shift.info.cheeses)
	shop.show_cheese(shift.chosen, true)
	shop.weigher.balance = -1.0
	shop.weigher.broken = shift.info.get("broken_scale", false)
	hud.start(shift.info.cheeses)
	_fit()
	_next_rat()
	sounds.music("shop")


func _process(delta: float) -> void:
	if shift == null or paused:
		return
	var turn := shift.turn
	shift.step(minf(delta, 0.1))
	if shift.turn != turn:
		_next_rat()
	shop.weigher.balance = shift.balance()
	if shop.rat:
		shop.rat.fidget = 1.0 - shift.patience_left()
	hud.show_state(shift)
	if _drawing != -1 and not shift.can_cut():
		_drop_line()


func _next_rat() -> void:
	shop.bring_rat(shift.order.rat, Shift.ARRIVE_TIME)


func _rat_came() -> void:
	hud.show_order(shift.order)
	sounds.play("bell")


func choose(cheese: String) -> void:
	if shift and not paused and cheese != shift.chosen and shift.choose(cheese):
		_drop_line()
		shop.show_cheese(cheese)
		sounds.play("tap")


func cut(line: PackedVector2Array) -> void:
	shift.cut(line)


func _was_cut(piece: Dictionary, rest: PackedVector2Array) -> void:
	shop.cut(piece.cheese, piece.shape, rest)
	sounds.play("chop")
	sounds.buzz(25)
	get_tree().create_timer(Shop.FLIGHT).timeout.connect(sounds.play.bind("clink"))


func _patience_hit(before: float, after: float) -> void:
	hud.hit_patience(before, after)
	if shop.rat:
		shop.rat.flinch()
	# After the chop, so both can be heard.
	get_tree().create_timer(0.13).timeout.connect(sounds.play.bind("huff"))


func serve() -> void:
	if shift and not paused:
		shift.serve()


func bin() -> void:
	if shift and not paused:
		shift.bin()


func _served(result: Dictionary) -> void:
	shop.give_pile()
	shop.send_rat(result.points, Shift.LEAVE_TIME, result.first_cut)
	hud.hide_order()
	var color: Color = [Look.GREEN, Look.GREEN, Look.CHEESE, Look.RED, Look.RED][result.points]
	var name: String = Hud.RATS[shift.order.rat]
	var title: String = result.rating + "!"
	if result.points == 0 and name == "Ronny":
		title = "Ronny-licious!"
	var detail := "You cut %d g. %s wanted %d g." % [result.cut_grams, name, result.asked_grams]
	if result.wrong_cheese:
		detail = "You put %s in. %s asked for %s." % [Cheeses.ALL[result.wrong_cheese].name, name, Cheeses.ALL[shift.order.cheese].flavour]
	detail += "\n" + Look.star_change(result.stars)
	if result.bonus > 0.0:
		detail += ", with the first-cut bonus"
	hud.toast(title, detail, color)
	if result.first_cut:
		hud.celebrate()
		sounds.play("first_cut")
		sounds.buzz(120)
		return
	sounds.play("perfect" if result.points == 0 else ("sad" if result.points >= 3 else "happy"))
	sounds.buzz(60 if result.points >= 3 else 20)


func _gave_up() -> void:
	if shop.pile:
		sounds.play("bin")
	shop.bin_pile()
	shop.send_rat(4, Shift.LEAVE_TIME)
	hud.hide_order()
	hud.toast("Too slow!", "%s gave up.\n%s" % [Hud.RATS[shift.order.rat], Look.star_change(-tuning.give_up_cost)], Look.RED)
	sounds.play("sad")
	sounds.buzz(80)


func _binned(_grams: int) -> void:
	shop.bin_pile()
	hud.toast("Wasted", Look.star_change(-tuning.bin_cost), Look.PAPER, 0.5)
	sounds.play("bin")


func _fresh_wheel(cheese: String) -> void:
	shop.fresh_wheel(cheese)
	sounds.play("wheel")


func _finished(cleared: bool) -> void:
	_drop_line()
	var ended := shift
	var first_time := cleared and not profile.finished()
	if cleared:
		profile.record(ended.level, Levels.wedges(ended.stars))
		profile.save()
	await get_tree().create_timer(RESULT_DELAY).timeout
	# The player may have left or started again meanwhile.
	if shift != ended:
		return
	_show_result(ended, first_time and profile.finished())


func _show_result(ended: Shift, game_finished: bool) -> void:
	sounds.play("win" if ended.cleared else "lose")
	var level := ended.level
	var made := Card.new()
	if ended.cleared:
		made.title("Level %d cleared!" % level, Color("3f9a1f"))
		var wedges := Meter.new(Meter.Kind.WEDGES, 3, 150)
		wedges.value = Levels.wedges(ended.stars)
		made.add(wedges)
	elif ended.stars <= 0.0:
		made.title("The rats have spoken", Color("d8372b"))
	else:
		made.title("So close!" if ended.stars >= 2.5 else "Not this time", Color("d8372b"))
	var tally := Meter.new(Meter.Kind.STARS, 5, 90)
	tally.value = ended.stars
	made.add(tally)
	if not ended.cleared:
		made.say("You need 3 stars to clear the level." if ended.stars > 0.0 else "You ran out of stars.")
	made.say("Rats served: %d\nPerfect weights: %d\nFirst-cut bonuses: %d\nRats who gave up: %d\nCheese wasted: %d g" % [ended.served_count, ended.perfect, ended.first_cuts, ended.lost, ended.wasted], 46, Look.SOFT)
	if game_finished:
		made.button("Close up shop", Look.GREEN, show_ending)
		made.on_back = show_ending
	else:
		if ended.cleared and level < Levels.COUNT:
			made.button("Next level", Look.GREEN, show_intro.bind(level + 1))
		made.button("Play again", Look.PAPER if ended.cleared else Look.GREEN, start.bind(level))
		made.button("Levels", Look.PAPER, show_map)
		made.on_back = show_map
	_open(made)


func show_ending() -> void:
	var made := Card.new().title("Master Cheese Monger!", Color("c07a00"))
	made.say("Every level cleared, and every rat in town knows your name.")
	made.say("%d of %d wedges" % [profile.total(), Levels.COUNT * 3], 60)
	if profile.total() < Levels.COUNT * 3:
		made.say("Can you get them all?", 44, Look.SOFT)
	_add_credits(made)
	made.button("Back to the shop", Look.GREEN, show_map)
	made.on_back = show_map
	_open(made)


# --- touch ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if shift == null or paused or card:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			_drop_line()
		elif event.pressed:
			_press(event.index, event.position)
		else:
			_lift(event.index, event.position)
	elif event is InputEventScreenDrag and event.index == _swiping:
		_swipe(event.position)


## Comes before the buttons do, so a line that runs over one carries on.
func _input(event: InputEvent) -> void:
	if _drawing != -1 and event is InputEventScreenDrag and event.index == _drawing:
		_wheel().draw_to(shop.camera, event.position)


func _wheel() -> WheelView:
	return shop.wheels[shift.chosen]


func _press(finger: int, at: Vector2) -> void:
	# A second finger means the first cut wasn't meant.
	if _drawing != -1 or _swiping != -1:
		_drop_line()
		return
	if shift.can_cut() and _wheel().start_line(shop.camera, at):
		_drawing = finger
	else:
		_swiping = finger
		_swipe_from = at


func _lift(finger: int, at: Vector2) -> void:
	if finger == _drawing:
		_wheel().draw_to(shop.camera, at)
		var line := _wheel().line.duplicate()
		_drop_line()
		cut(line)
	elif finger == _swiping:
		_swiping = -1


func _swipe(at: Vector2) -> void:
	var moved := at - _swipe_from
	if absf(moved.x) < SWIPE or absf(moved.x) < absf(moved.y):
		return
	_swiping = -1
	var cheeses: Array = shift.info.cheeses
	var next := cheeses.find(shift.chosen) + (1 if moved.x < 0.0 else -1)
	if next >= 0 and next < cheeses.size():
		choose(cheeses[next])


func _drop_line() -> void:
	_drawing = -1
	_swiping = -1
	for wheel: WheelView in shop.wheels.values():
		wheel.clear_line()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if shop and shift and not shift.over() and not paused:
				show_pause()


func _go_back() -> void:
	if card and card.on_back.is_valid():
		card.on_back.call()
	elif shift and not shift.over():
		pause()
	elif shift == null and card == null and not OS.has_feature("web"):
		get_tree().quit()
