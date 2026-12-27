extends SceneTree
## Plays the real app by touch and saves pictures. Each part is a separate run, so they can go side by side:
##   xvfb-run -a godot --path . --resolution 540x1170 --fixed-fps 60 --audio-driver Dummy -s tests/screen_test.gd -- <folder> <part>
## Give each run its own XDG_DATA_HOME, because they share a save file. `tests/run_all.sh` does all of this.

var game: Node
var folder := ""
var part := ""
var failures := 0
var scale := 1.0


func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	part = OS.get_cmdline_user_args()[1]
	_play.call_deferred()


func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", part, ": ", what)
	if not ok:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await process_frame


func seconds(long: float) -> void:
	await frames(ceili(long * 60.0))


## Drawing is off except for pictures, which makes this many times faster. Needs --fixed-fps.
func picture(title: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [folder, part, title])
	RenderingServer.render_loop_enabled = false


## Buttons once lost their words behind their own paper, and only a picture could tell.
func has_words(control: Control, name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	var area := control.get_global_rect()
	area = Rect2(area.position * scale, area.size * scale).grow(-8)
	var ink := 0
	for x in range(int(area.position.x), int(area.end.x)):
		for y in range(int(area.position.y), int(area.end.y)):
			if shot.get_pixel(x, y).get_luminance() < 0.3:
				ink += 1
	check(ink > 40, "'%s' shows its words" % name)


func touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at * scale
	event.pressed = down
	Input.parse_input_event(event)
	await frames(2)


func drag(finger: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = at * scale
	Input.parse_input_event(event)
	await frames(2)


func tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	await touch(0, at, true)
	await touch(0, at, false)
	await frames(2)


func press(title: String) -> void:
	if game.card == null or not game.card.buttons.has(title):
		check(false, "there should be a '%s' button" % title)
		return
	await tap(game.card.buttons[title])


func wheel() -> WheelView:
	return game.shop.wheels[game.shift.chosen]


func spot(slices: int) -> Vector2:
	return wheel().screen_point(game.shop.camera, slices)


func cut(slices: int) -> void:
	await touch(0, spot(maxi(slices - 2, 1)), true)
	await drag(0, spot(slices))
	await touch(0, spot(slices), false)


func rat_waiting() -> void:
	for i in 600:
		if game.shift.can_serve() or game.shift.over():
			return
		await process_frame
	check(false, "a rat should have come")


## Leaves by the back button, as Android sends it.
func back() -> void:
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)


func begin(taught := true) -> void:
	RenderingServer.render_loop_enabled = false
	DirAccess.remove_absolute(Tuning.PATH)
	var saved := Profile.new()
	DirAccess.remove_absolute(saved.path)
	saved.taught = taught
	if part == "ending":
		for level in range(1, 9):
			saved.record(level, 2)
	saved.save()
	game = load("res://scenes/main.tscn").instantiate()
	game.next_seed = func() -> int: return 11
	root.add_child(game)
	await frames(3)
	scale = root.size.x / root.get_visible_rect().size.x


func open_level(level: int) -> void:
	game.show_map()
	await frames(2)
	await tap(game.level_map.level_buttons[level])
	await press("Open the shop")


func play_through(off: int) -> void:
	while not game.shift.over():
		await rat_waiting()
		if game.shift.over():
			break
		var order: Dictionary = game.shift.order
		if order.cheese != game.shift.chosen:
			await tap(game.hud.tabs[order.cheese])
			await seconds(0.4)
		await cut(order.slices + off)
		check(game.shift.piece.get("slices") == order.slices + off, "cut %d slices by touch" % (order.slices + off))
		await seconds(0.3)
		await tap(game.hud.serve_button)
	await seconds(2.2)


func _play() -> void:
	await begin(part != "first")
	await call("part_" + part)
	print("%s: %s" % [part, "failed" if failures else "passed"])
	quit(1 if failures else 0)


func part_first() -> void:
	check(game.card != null, "the first launch opens how to play")
	await picture("how_to")
	await has_words(game.card.buttons["Got it"], "Got it")
	await press("Got it")
	check(game.card == null and game.level_map.visible, "then the levels")
	await picture("map")
	await has_words(game.level_map.level_buttons[1], "1")
	await has_words(game.level_map.settings_button, "Settings")
	await tap(game.level_map.level_buttons[2])
	check(game.card == null, "level 2 is locked")
	await tap(game.level_map.level_buttons[1])
	await picture("intro")
	await press("Open the shop")
	await seconds(0.6)
	await touch(0, spot(5), true)
	await touch(0, spot(5), false)
	check(game.shift.piece.is_empty(), "can't cut before the rat arrives")
	await rat_waiting()
	await seconds(0.5)
	await picture("order")
	var order: Dictionary = game.shift.order
	await touch(0, spot(2), true)
	await drag(0, spot(order.slices))
	check(wheel().aimed == order.slices, "the knife follows the thumb")
	await picture("aiming")
	await touch(0, spot(order.slices), false)
	await seconds(0.9)
	for button: PaperButton in [game.hud.serve_button, game.hud.bin_button, game.hud.pause_button]:
		await has_words(button, button.text)
	check(is_equal_approx(game.shop.weigher.balance, 0.0), "an exact cut levels the scale")
	await picture("on_scale")
	await tap(game.hud.serve_button)
	await seconds(0.35)
	await picture("served")
	await play_through(0)
	check(game.shift.cleared, "level 1 cleared")
	await picture("cleared")
	check(game.profile.best(1) == 3, "three wedges")
	await press("Next level")
	await picture("intro_2")
	await back()
	check(game.level_map.visible and game.card == null, "back goes to the levels")
	await picture("map_after")


func part_touch() -> void:
	await open_level(1)
	await rat_waiting()
	var left: int = game.shift.remaining.gouda
	var untouched := func() -> bool: return game.shift.piece.is_empty() and game.shift.remaining.gouda == left

	await touch(0, spot(5), true)
	await drag(0, Vector2(540, 700))
	check(wheel().aimed == 0, "off the wheel hides the knife")
	await touch(0, Vector2(540, 700), false)
	check(untouched.call(), "lifting off the wheel cuts nothing")

	await touch(0, spot(5), true)
	await touch(1, spot(9), true)
	check(wheel().aimed == 0, "a second finger cancels")
	await touch(0, spot(5), false)
	await touch(1, spot(9), false)
	check(untouched.call(), "and cuts nothing")

	await touch(0, spot(5), true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check(game.paused and game.card != null, "leaving the app pauses")
	await touch(0, spot(5), false)
	check(untouched.call(), "and cuts nothing")
	await picture("paused")
	var patience: float = game.shift.patience
	await seconds(2.0)
	check(game.shift.patience == patience, "patience stops while paused")
	await press("Settings")
	await press("Sound")
	check(not game.profile.sound, "sound switches off")
	await picture("settings")
	await back()
	check(game.paused and game.card != null, "back from settings is the pause card")
	await back()
	check(not game.paused and game.card == null, "back again carries on")
	await back()
	check(game.paused, "back during a level pauses")
	await press("Resume")

	for button: Control in [game.hud.serve_button, game.hud.bin_button, game.hud.pause_button]:
		await tap(button)
		if game.paused:
			await press("Resume")
	check(untouched.call(), "buttons never cut")

	await cut(6)
	check(game.shift.piece.get("slices") == 6, "a real cut works")
	await cut(4)
	check(game.shift.piece.get("slices") == 6, "but only one piece at a time")
	await seconds(0.6)
	await tap(game.hud.bin_button)
	check(game.shift.piece.is_empty() and game.shift.wasted == 6, "bin")
	check(is_equal_approx(game.shift.stars, 2.75), "costs a quarter star")
	await seconds(0.25)
	await picture("binned")
	await seconds(1.0)
	# A cut started on the wheel that has already been sliced begins at the new edge.
	await cut(3)
	check(game.shift.remaining.gouda == 23, "the next cut starts where the last one ended")
	await seconds(0.5)
	await tap(game.hud.serve_button)
	await seconds(2.0)
	game.test_insets = Vector2(110, 60)
	game._fit()
	await rat_waiting()
	await picture("cutout")
	await cut(4)
	check(game.shift.piece.get("slices") == 4, "cutting still lines up with a cutout")
	await press_pause_and_leave()


func press_pause_and_leave() -> void:
	await tap(game.hud.pause_button)
	await press("Leave")
	check(game.shift == null and game.level_map.visible, "leaving goes back to the levels")


func part_lose() -> void:
	await open_level(1)
	await rat_waiting()
	await seconds(40.2)
	check(game.shift.lost == 1, "a rat gives up")
	await picture("gave_up")
	var rats := 0
	while not game.shift.over() and rats < 9:
		await rat_waiting()
		if game.shift.over():
			break
		await cut(game.shift.order.slices + 5)
		await seconds(0.9)
		if rats == 0:
			await picture("too_heavy")
		await tap(game.hud.serve_button)
		await seconds(0.3)
		if rats == 0:
			await picture("terrible")
		rats += 1
	await seconds(2.2)
	check(not game.shift.cleared and game.profile.best(1) == 0, "not cleared")
	await picture("lost")
	await press("Play again")
	check(game.shift.stars == 3.0 and not game.shift.over(), "starts over")


func part_ending() -> void:
	await picture("map")
	await open_level(9)
	await rat_waiting()
	await seconds(0.4)
	await picture("three_cheeses")
	var start: String = game.shift.chosen
	for tab: PaperButton in game.hud.tabs.values():
		await has_words(tab, tab.text.get_slice("\n", 0))
	await touch(0, Vector2(900, 560), true)
	await drag(0, Vector2(600, 560))
	await touch(0, Vector2(600, 560), false)
	check(game.shift.chosen != start, "a swipe changes cheese")
	var swiped: String = game.shift.chosen
	await seconds(0.6)
	await touch(0, spot(6), true)
	await picture("cheddar")
	await touch(0, Vector2(540, 560), true)
	await touch(0, Vector2(540, 560), false)
	await tap(game.hud.tabs.parmesan)
	await seconds(0.6)
	await touch(0, spot(6), true)
	await picture("parmesan")
	await touch(0, Vector2(540, 560), true)
	await touch(0, Vector2(540, 560), false)
	await tap(game.hud.tabs[swiped])
	await seconds(0.4)
	await touch(0, Vector2(300, 560), true)
	await drag(0, Vector2(700, 560))
	await touch(0, Vector2(700, 560), false)
	check(game.shift.chosen == start and swiped != start, "and back")
	await seconds(0.4)
	await play_through(1)
	check(game.shift.cleared, "level 9 cleared with cuts one slice off")
	await press("Close up shop")
	await picture("the_end")
	await press("Back to the shop")
	check(game.level_map.visible, "back to the levels")
	await tap(game.level_map.credits_button)
	await picture("credits")
	await back()
	await tap(game.level_map.settings_button)
	await press("Tuning (test builds)")
	await picture("tuning")
