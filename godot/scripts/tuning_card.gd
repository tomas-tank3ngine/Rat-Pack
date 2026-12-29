class_name TuningCard
extends Card
## Sliders for playtesting. Left out of release builds.

const TITLES := {
	"patience": "Patience ×", "cut_cost": "Patience per extra cut", "start_stars": "Starting stars", "bin_cost": "Stars to bin", "first_cut_bonus": "First-cut bonus",
	"give_up_cost": "Stars when a rat leaves", "max_tilt": "Scale tilt", "tilt_speed": "Scale speed",
}


func _init(tuning: Tuning) -> void:
	super()
	title("Tuning")
	box.add_theme_constant_override("separation", 14)
	say("Orange means changed. Starts with the next level.", 38, Look.SOFT)
	for key in Tuning.SLIDERS:
		var info: Array = Tuning.SLIDERS[key]
		var text := Look.label("", 44)
		var slider := HSlider.new()
		slider.min_value = info[1]
		slider.max_value = info[2]
		slider.step = info[3]
		slider.value = tuning.get(key)
		slider.custom_minimum_size.y = 56
		slider.focus_mode = Control.FOCUS_NONE
		var show_it := func() -> void:
			text.text = "%s: %s" % [TITLES[key], snappedf(tuning.get(key), 0.01)]
			text.add_theme_color_override("font_color", Color("d97700") if tuning.is_changed(key) else Look.INK)
		slider.value_changed.connect(func(value: float) -> void:
			tuning.set(key, value)
			tuning.save()
			show_it.call())
		show_it.call()
		add(text)
		add(slider)
