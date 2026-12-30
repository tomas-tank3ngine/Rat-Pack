extends SceneTree
## Plays the real app by touch and saves pictures. Each part is a separate run, so they can go side by side:
##   xvfb-run -a godot --path . --resolution 540x1170 --fixed-fps 60 --audio-driver Dummy -s tests/screen_test.gd -- <folder> <part>
## Give each run its own XDG_DATA_HOME, because they share a save file. `tests/run_all.sh` does all of this.

const Lines := preload("res://tests/lines.gd")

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


## The colour on screen at a spot on the cheese. The line was once there but drawn facing away.
func color_at(at: Vector2) -> Color:
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	return shot.get_pixelv(Vector2i(spot(at) * scale))


func touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	await frames(2)


func drag(finger: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = root.get_final_transform() * at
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


## Where a point on the cheese is, on a screen 1080 wide.
func spot(at: Vector2) -> Vector2:
	return wheel().screen_point(game.shop.camera, at)


## Draws a line through these points and leaves the finger down.
func draw(points: PackedVector2Array) -> void:
	await touch(0, spot(points[0]), true)
	for i in points.size() - 1:
		for step in 8:
			await drag(0, spot(points[i].lerp(points[i + 1], (step + 1) / 8.0)))


func lift(at: Vector2) -> void:
	await touch(0, spot(at), false)


func cut(grams: float) -> void:
	var line := Lines.across(game.shift.shapes[game.shift.chosen], game.shift.chosen, grams)
	await draw(line)
	await lift(line[1])


func weighs(grams: float, what: String) -> void:
	var got: int = game.shift.pile[-1].grams if game.shift.pile else 0
	check(absf(got - grams) <= 3.0, "%s: got %s, wanted %s" % [what, got, grams])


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
	saved.taught = 99 if taught else 0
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
		var grams: float = order.grams + off * Cheeses.ALL[order.cheese].slice_grams
		await cut(grams)
		weighs(grams, "cut by touch")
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
	await cut(50)
	check(game.shift.pile.is_empty(), "can't cut before the rat arrives")
	await rat_waiting()
	await seconds(0.5)
	await picture("order")
	var order: Dictionary = game.shift.order
	var line := Lines.wedge(20.0, order.grams / 320.0 * 360.0)
	await draw(PackedVector2Array([line[0], line[1]]))
	check(wheel().visible and not wheel().ready_to_cut, "half a line cuts nothing yet")
	await picture("half_a_line")
	await touch(1, Vector2(540, 700), true)
	await touch(1, Vector2(540, 700), false)
	await lift(line[1])
	check(game.shift.pile.is_empty(), "nor does lifting there")
	await draw(line)
	check(wheel().ready_to_cut, "right across is ready to cut")
	await picture("drawing")
	await lift(line[2])
	weighs(order.grams, "a wedge")
	check(game.hud.falling_chunks() == 0, "the first cut costs no patience")
	await seconds(0.9)
	for button: PaperButton in [game.hud.serve_button, game.hud.bin_button, game.hud.pause_button]:
		await has_words(button, button.text)
	check(absf(game.shop.weigher.balance) < 0.05, "a good cut levels the scale")
	await picture("on_scale")
	await tap(game.hud.serve_button)
	await seconds(0.35)
	check(game.hud.celebrating(), "one good cut is celebrated")
	await picture("served")
	await seconds(0.4)
	await picture("confetti")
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
	var untouched := func() -> bool: return game.shift.pile.is_empty() and is_equal_approx(game.shift.left("gouda"), 320.0)
	var across := PackedVector2Array([Vector2(-0.54, -0.1), Vector2(0.54, -0.1)])

	await touch(0, spot(Vector2(0.1, 0.1)), true)
	await lift(Vector2(0.1, 0.1))
	check(untouched.call(), "a tap cuts nothing")

	await draw(PackedVector2Array([Vector2(0.54, 0), Vector2(0.05, 0)]))
	await lift(Vector2(0.05, 0))
	check(untouched.call() and not wheel()._mark.visible, "lifting half way cuts nothing and clears the line")

	var on_line := Vector2(-0.2, -0.1)
	var on_piece := Vector2(-0.2, -0.25)
	var plain := await color_at(on_piece)
	await draw(across)
	check(wheel().ready_to_cut, "a line right across")
	check((await color_at(on_line)).get_luminance() < plain.get_luminance() - 0.1, "the line can be seen")
	check((await color_at(on_piece)).get_luminance() > plain.get_luminance() + 0.1, "so can the part that comes off")
	await touch(1, spot(Vector2(0.2, 0.2)), true)
	check(not wheel().ready_to_cut, "a second finger cancels it")
	await lift(across[1])
	await touch(1, spot(Vector2(0.2, 0.2)), false)
	check(untouched.call(), "and cuts nothing")

	await draw(across)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check(game.paused and game.card != null, "leaving the app pauses")
	await lift(across[1])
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

	# Out over the Bin and Serve buttons, which must not swallow the line or be pressed by it.
	await touch(0, spot(Vector2(0.2, 0.54)), true)
	for step in 12:
		await drag(0, spot(Vector2(0.2, 0.54)).lerp(game.hud.serve_button.get_global_rect().get_center(), (step + 1) / 12.0))
	await touch(0, game.hud.serve_button.get_global_rect().get_center(), false)
	check(not game.shift.pile.is_empty() and game.shift.served_count == 0, "a line can end on a button")
	var first: int = game.shift.on_scale()
	await cut(40)
	weighs(40, "a second piece")
	check(absi(game.shift.on_scale() - first - 40) <= 3, "joins the first on the scale")
	await cut(12)
	check(game.hud.falling_chunks() > 0, "patience falls off the bar")
	await seconds(0.12)
	await picture("patience_hit")
	await seconds(0.7)
	check(game.hud.falling_chunks() == 0, "and is gone again")
	await picture("three_pieces")
	for i in 6:
		# More cuts than a rat would stand for.
		game.shift.patience = game.shift.patience_total
		await cut(15)
		await seconds(0.3)
	await seconds(0.5)
	check(game.shop.pile.get_child_count() == 9, "nine pieces on the scale")
	await picture("nine_pieces")
	check(game.shift.can_serve() and game.shift.served_count == 0, "and the rat is still waiting")
	var all: int = game.shift.on_scale()
	await seconds(0.6)
	game.shift.patience = game.shift.patience_total
	await tap(game.hud.bin_button)
	check(game.shift.pile.is_empty() and game.shift.wasted == all and game.shop.pile == null, "bin takes the lot")
	check(is_equal_approx(game.shift.stars, 2.75), "costs a quarter star")
	check(game.shift.can_cut(), "and the same rat waits on")
	await seconds(0.25)
	await picture("binned")
	await seconds(1.0)
	var before: float = game.shift.left("gouda")
	await cut(33)
	weighs(33, "any weight, not just tens")
	check(absf(before - game.shift.left("gouda") - 33.0) <= 3.0, "comes off what was left")
	await seconds(0.6)
	await picture("odd_shape")
	await seconds(0.5)
	await tap(game.hud.serve_button)
	await seconds(2.0)
	game.test_insets = Vector2(110, 60)
	game._fit()
	await rat_waiting()
	await picture("cutout")
	await cut(40)
	weighs(40, "cutting still lines up with a cutout")
	await press_pause_and_leave()


func press_pause_and_leave() -> void:
	await tap(game.hud.pause_button)
	await press("Leave")
	check(game.shift == null and game.level_map.visible, "leaving goes back to the levels")


func part_lose() -> void:
	await open_level(1)
	await rat_waiting()
	await cut(40)
	var grams: int = game.shift.on_scale()
	await seconds(40.2)
	check(grams > 0 and game.shift.pile.is_empty() and game.shop.pile == null, "a rat leaving bins the cheese")
	check(game.shift.wasted == grams and is_equal_approx(game.shift.stars, 2.0), "for no more than the star it costs")
	check(game.shift.lost == 1 and not game.hud.celebrating(), "a rat gives up")
	await picture("gave_up")
	var rats := 0
	while not game.shift.over() and rats < 9:
		await rat_waiting()
		if game.shift.over():
			break
		await cut(game.shift.order.grams + 50)
		await seconds(0.9)
		if rats == 0:
			await picture("too_heavy")
		await tap(game.hud.serve_button)
		await seconds(0.3)
		if rats == 0:
			check(not game.hud.celebrating(), "one bad cut is not celebrated")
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
	await draw(PackedVector2Array([Vector2(-0.5, -0.2), Vector2(-0.25, -0.05), Vector2(0.0, -0.17), Vector2(0.25, -0.05), Vector2(0.52, -0.2)]))
	await picture("cheddar")
	await touch(0, Vector2(540, 560), true)
	await touch(0, Vector2(540, 560), false)
	await tap(game.hud.tabs.parmesan)
	await seconds(0.6)
	await draw(PackedVector2Array([Vector2(-0.2, 0.54), Vector2(-0.05, -0.54)]))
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
	check(not game.shop.weigher.broken, "the scale works until then")
	await press("Next level")
	await picture("intro_broken")
	await press("Open the shop")
	await rat_waiting()
	await seconds(0.6)
	var pose: Transform3D = game.shop.weigher._arm.transform
	check(game.shop.weigher.broken, "the last level has a broken scale")
	if game.shift.order.cheese != game.shift.chosen:
		await tap(game.hud.tabs[game.shift.order.cheese])
		await seconds(0.5)
	await cut(game.shift.order.grams)
	await seconds(1.0)
	check(game.shop.weigher._arm.transform == pose, "which doesn't move")
	await picture("broken_scale")
	await tap(game.hud.serve_button)
	await play_through(0)
	check(game.shift.cleared, "level 10 cleared")
	check(game.profile.finished(), "that's all of them")
	await press("Close up shop")
	await picture("the_end")
	await press("Back to the shop")
	check(game.level_map.visible, "back to the levels")
	await tap(game.level_map.credits_button)
	await picture("credits")
	await back()
	check(not game.shop.weigher.broken, "the scale is mended on the map")
	await picture("map_after")
	await tap(game.level_map.settings_button)
	await picture("settings")
	await press("How to play")
	check(game.card.buttons.has("Got it"), "how to play is in the settings")
	await press("Got it")
	await tap(game.level_map.settings_button)
	await press("Tuning (test builds)")
	await picture("tuning")


## On a wide screen, such as a browser in full screen, the shop keeps its shape in the middle.
func part_wide() -> void:
	var shown := root.get_visible_rect().size
	check(is_equal_approx(shown.x, 1080.0) and is_equal_approx(shown.y, 1920.0), "keeps its shape: %s" % shown)
	await picture("map")
	await open_level(1)
	await rat_waiting()
	await seconds(0.4)
	await cut(game.shift.order.grams)
	weighs(game.shift.order.grams, "a cut in the right place")
	await seconds(0.8)
	await picture("on_scale")
	await tap(game.hud.serve_button)
	check(game.shift.served_count == 1 and game.hud.celebrating(), "served")
	root.size = Vector2i(500, 1000)
	await seconds(0.2)
	shown = root.get_visible_rect().size
	check(is_equal_approx(shown.x, 1080.0) and is_equal_approx(shown.y, 2160.0), "fills a tall one again: %s" % shown)
