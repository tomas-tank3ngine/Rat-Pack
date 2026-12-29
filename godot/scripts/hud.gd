class_name Hud
extends Control
## Everything on top of the shop during a level: stars, the order, and the buttons.

signal pause_asked
signal serve_asked
signal bin_asked
signal cheese_asked(cheese: String)

const RATS := ["Gerome", "Jerry", "Ronny"]

var stars := Meter.new(Meter.Kind.STARS, 5, 72)
var serve_button := PaperButton.new("Serve", Look.GREEN, 76)
var bin_button := PaperButton.new("Bin", Look.RED, 60)
var pause_button := PaperButton.new("II", Look.PAPER, 56)
var tabs := {}

var _top := Control.new()
var _bottom := VBoxContainer.new()
var _tab_row := HBoxContainer.new()
var _queue := Look.label("", 46, Look.PAPER)
var _order := Paper.new(Look.PAPER, 4)
var _who := Look.label("", 40, Look.SOFT)
var _grams := Look.label("", 96)
var _flavour := Look.label("", 48)
var _patience := ColorRect.new()
var _patience_back := ColorRect.new()
## Bits of patience knocked off the bar, on their way down.
var _chunks := Control.new()
var _shake: Tween
var _party := Party.new()
var _toast := Paper.new(Look.PAPER, 9)
var _toast_title := Look.label("", 100)
var _toast_detail := Look.label("", 46)
var _toast_tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Look.full(self)
	_build_top()
	_build_bottom()
	_build_toast()
	hide_order()


func _build_top() -> void:
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	pause_button.position = Vector2(36, 24)
	pause_button.custom_minimum_size = Vector2(116, 116)
	pause_button.pressed.connect(pause_asked.emit)
	_top.add_child(pause_button)

	var strip := Paper.new(Look.DARK, 6)
	strip.position = Vector2(310, 28)
	strip.size = Vector2(460, 108)
	_top.add_child(strip)
	stars.empty_color = Color(1, 1, 1, 0.18)
	strip.add_child(stars)
	Look.full(stars)
	stars.offset_top = 18
	stars.offset_bottom = -18

	var count := Paper.new(Look.DARK, 11)
	count.position = Vector2(850, 28)
	count.size = Vector2(194, 108)
	_top.add_child(count)
	count.add_child(_queue)
	Look.full(_queue)

	_order.position = Vector2(90, 160)
	_order.size = Vector2(900, 216)
	_top.add_child(_order)
	for part: Label in [_who, _grams, _flavour]:
		_order.add_child(part)
	_who.position = Vector2(400, 28)
	_who.size = Vector2(470, 50)
	_grams.position = Vector2(30, 34)
	_grams.size = Vector2(370, 120)
	_flavour.position = Vector2(400, 82)
	_flavour.size = Vector2(470, 70)
	_patience_back.color = Color(0, 0, 0, 0.12)
	_patience_back.position = Vector2(40, 168)
	_patience_back.size = Vector2(820, 22)
	_patience_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order.add_child(_patience_back)
	_patience.size = _patience_back.size
	_patience.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_patience_back.add_child(_patience)
	_chunks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order.add_child(_chunks)


func _build_bottom() -> void:
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.offset_left = 40
	_bottom.offset_right = -40
	_bottom.offset_bottom = -50
	_bottom.add_theme_constant_override("separation", 26)
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom)
	_tab_row.add_theme_constant_override("separation", 20)
	_tab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(_tab_row)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(row)
	bin_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	serve_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	serve_button.size_flags_stretch_ratio = 2.0
	serve_button.custom_minimum_size.y = 160
	row.add_child(bin_button)
	row.add_child(serve_button)
	serve_button.pressed.connect(serve_asked.emit)
	bin_button.pressed.connect(bin_asked.emit)


func _build_toast() -> void:
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.custom_minimum_size = Vector2(840, 300)
	_toast.size = _toast.custom_minimum_size
	_toast.pivot_offset = _toast.size / 2
	# Behind the message, so confetti never covers the words.
	add_child(_party)
	add_child(_toast)
	for text: Label in [_toast_title, _toast_detail]:
		_toast.add_child(text)
		text.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_title.offset_top = 24
	_toast_title.offset_bottom = 154
	_toast_detail.offset_top = 154
	_toast_detail.offset_bottom = 274
	_toast.visible = false


## Keeps clear of a camera cutout and of rounded corners.
func fit(top: float, bottom: float) -> void:
	_top.position.y = top
	pause_button.size = pause_button.custom_minimum_size
	_bottom.offset_bottom = -50 - bottom
	var middle := size.y * 0.58
	_toast.position = Vector2((size.x - _toast.size.x) / 2, middle - _toast.size.y / 2)


func start(cheeses: Array) -> void:
	for tab in _tab_row.get_children():
		_tab_row.remove_child(tab)
		tab.queue_free()
	tabs.clear()
	_tab_row.visible = cheeses.size() > 1
	for cheese in cheeses:
		var about: Dictionary = Cheeses.ALL[cheese]
		var tab := PaperButton.new("%s\n%s" % [about.name, about.flavour], Look.PAPER, 42)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 136)
		tab.add_theme_constant_override("line_spacing", -4)
		tab.pressed.connect(cheese_asked.emit.bind(cheese))
		_tab_row.add_child(tab)
		tabs[cheese] = tab
	_toast.visible = false
	_party.stop()
	hide_order()


func show_state(shift: Shift) -> void:
	stars.value = shift.stars
	_queue.text = "%d / %d" % [mini(shift.turn + 1, shift.orders.size()), shift.orders.size()]
	serve_button.disabled = shift.pile.is_empty() or not shift.can_serve()
	bin_button.disabled = shift.pile.is_empty() or not shift.can_serve()
	for cheese in tabs:
		var shade: Color = Look.CHEESE if cheese == shift.chosen else Look.PAPER
		if tabs[cheese].color != shade:
			tabs[cheese].color = shade
	if _order.visible:
		var left := shift.patience_left()
		_patience.size.x = _patience_back.size.x * left
		_patience.color = Color("5cc244") if left > 0.5 else (Color("f2a21f") if left > 0.25 else Color("e8402f"))


func show_order(order: Dictionary) -> void:
	_who.text = "%s wants" % RATS[order.rat]
	_grams.text = "%d g" % order.grams
	_flavour.text = "something " + Cheeses.ALL[order.cheese].flavour
	_order.visible = true
	_order.pivot_offset = _order.size / 2
	_order.scale = Vector2.ONE * 0.7
	create_tween().tween_property(_order, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_order() -> void:
	_order.visible = false
	_order.rotation = 0.0
	if _shake:
		_shake.kill()
	for chunk in _chunks.get_children():
		chunk.queue_free()


## Knocks a piece off the patience bar: it flashes, drops off and fades, and the order shakes.
## Both are shares of a full bar.
func hit_patience(before: float, after: float) -> void:
	var chunk := ColorRect.new()
	chunk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chunk.position = _patience_back.position + Vector2(_patience_back.size.x * after, 0)
	chunk.size = Vector2(_patience_back.size.x * (before - after), _patience_back.size.y)
	chunk.pivot_offset = chunk.size / 2
	chunk.color = Color.WHITE
	_chunks.add_child(chunk)
	var drop := chunk.create_tween()
	drop.tween_property(chunk, "scale", Vector2(1.06, 2.4), 0.09).set_ease(Tween.EASE_OUT)
	drop.parallel().tween_property(chunk, "color", Color("ff3b2f"), 0.09)
	drop.tween_property(chunk, "position:y", chunk.position.y + 190.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.parallel().tween_property(chunk, "rotation", 0.35, 0.5)
	drop.parallel().tween_property(chunk, "scale", Vector2.ONE, 0.5)
	drop.parallel().tween_property(chunk, "modulate:a", 0.0, 0.2).set_delay(0.3)
	drop.tween_callback(chunk.queue_free)
	if _shake:
		_shake.kill()
	_shake = create_tween()
	for lean in [0.028, -0.024, 0.016, -0.01, 0.0]:
		_shake.tween_property(_order, "rotation", lean, 0.05)


func falling_chunks() -> int:
	return _chunks.get_child_count()


## For a good weight on the first cut. The sign goes just above the message.
func celebrate() -> void:
	_party.start(Vector2(size.x / 2, _toast.position.y - 92))


func celebrating() -> bool:
	return _party.going()


func toast(title: String, detail: String, color: Color, seconds := 1.5) -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast_title.text = title
	_toast_detail.text = detail
	_toast.color = color
	_toast.queue_redraw()
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast.scale = Vector2.ONE * 0.6
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.2)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)
