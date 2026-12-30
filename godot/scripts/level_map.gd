class_name LevelMap
extends Control
## The title and the levels: a shelf for each cheese, then the last one.

signal level_asked(level: int)
signal settings_asked
signal credits_asked

var profile: Profile
var tuning: Tuning
var level_buttons := {}
var settings_button := PaperButton.new("Settings", Look.PAPER, 52)
var credits_button := PaperButton.new("Credits", Look.PAPER, 52)

var _page := VBoxContainer.new()
var _total := Look.label("", 50, Look.PAPER)
var _wedges := {}


func _init(saved: Profile, how: Tuning) -> void:
	profile = saved
	tuning = how
	Look.full(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.color = Color(0.13, 0.07, 0.045, 0.72)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	Look.full(back)
	add_child(_page)
	Look.full(_page)
	_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_theme_constant_override("separation", 24)
	_page.offset_left = 50
	_page.offset_right = -50
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var logo := TextureRect.new()
	logo.texture = load("res://art/logo.webp")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 330)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(logo)
	_page.add_child(_total)

	for shelf in 3:
		var cheese: String = Levels.get_level(shelf * 3 + 1).introduces
		var name: String = ("" if shelf == 0 else "+ ") + Cheeses.ALL[cheese].name
		_page.add_child(_shelf(name, range(shelf * 3 + 1, shelf * 3 + 4), 200))
	_page.add_child(_shelf("Broken scale", [Levels.COUNT], 176))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(Look.gap(6))
	_page.add_child(row)
	for each: PaperButton in [settings_button, credits_button]:
		each.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		each.custom_minimum_size.y = 124
		row.add_child(each)
	settings_button.pressed.connect(settings_asked.emit)
	credits_button.pressed.connect(credits_asked.emit)
	refresh()


func _shelf(title: String, levels: Array, high: float) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(Look.label(title, 50, Look.CHEESE))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	for level: int in levels:
		var made := PaperButton.new(str(level), Look.PAPER, 100)
		made.tear = 30 + level
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.custom_minimum_size = Vector2(0, high)
		made.pressed.connect(level_asked.emit.bind(level))
		var wedges := Meter.new(Meter.Kind.WEDGES, 3, 52)
		made.add_child(wedges)
		wedges.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		wedges.offset_top = -70
		wedges.offset_bottom = -18
		# Lifts the number so it isn't on top of the wedges.
		var lift := StyleBoxEmpty.new()
		lift.content_margin_bottom = 56
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			made.add_theme_stylebox_override(state, lift)
		row.add_child(made)
		level_buttons[level] = made
		_wedges[level] = wedges
	return column


func refresh() -> void:
	_total.text = "%d of %d wedges" % [profile.total(), Levels.COUNT * 3]
	for level in level_buttons:
		var open: bool = profile.unlocked(level) or tuning.all_levels
		var made: PaperButton = level_buttons[level]
		made.disabled = not open
		made.color = Look.CHEESE if open and profile.best(level) == 0 else Look.PAPER
		_wedges[level].value = profile.best(level)
		_wedges[level].visible = open
