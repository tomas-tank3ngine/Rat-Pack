class_name Profile
extends RefCounted
## What the phone remembers: progress and settings.

var path := "user://profile.cfg"
var sound := true
var music := true
var vibration := true
## Which version of how to play has been read.
var taught := 0

## Best wedges for each cleared level.
var _wedges := {}


func best(level: int) -> int:
	return _wedges.get(level, 0)


func unlocked(level: int) -> bool:
	if level < 1 or level > Levels.COUNT:
		return false
	return level == 1 or best(level - 1) > 0


func record(level: int, wedges: int) -> void:
	if wedges > best(level):
		_wedges[level] = mini(wedges, 3)


func total() -> int:
	var sum := 0
	for level in _wedges:
		sum += _wedges[level]
	return sum


func finished() -> bool:
	return range(1, Levels.COUNT + 1).all(func(level: int) -> bool: return best(level) > 0)


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("progress", "wedges", _wedges)
	for key in ["sound", "music", "vibration"]:
		file.set_value("settings", key, get(key))
	file.set_value("settings", "how_to", taught)
	file.save(path)


## Anything missing or damaged is left at its default.
func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var saved: Variant = file.get_value("progress", "wedges", {})
	if saved is Dictionary:
		for level in saved:
			if level is int and level >= 1 and level <= Levels.COUNT and saved[level] is int and saved[level] > 0:
				_wedges[level] = mini(saved[level], 3)
	for key in ["sound", "music", "vibration"]:
		var value: Variant = file.get_value("settings", key, get(key))
		if value is bool:
			set(key, value)
	var read: Variant = file.get_value("settings", "how_to", 0)
	if read is int:
		taught = read
