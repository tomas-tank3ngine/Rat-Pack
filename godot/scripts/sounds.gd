class_name Sounds
extends Node
## Plays sounds and music. Everything in sounds/ and music/ is made by tools/make_audio.py.

const NAMES := ["chop", "clink", "bell", "happy", "sad", "perfect", "bin", "tap", "wheel", "win", "lose", "huff", "first_cut"]

var profile: Profile
var _files := {}
var _players: Array[AudioStreamPlayer] = []
var _music := AudioStreamPlayer.new()
var _playing := ""


func _init(settings: Profile) -> void:
	profile = settings
	for name in NAMES:
		_files[name] = load("res://sounds/%s.wav" % name)
	for i in 6:
		var player := AudioStreamPlayer.new()
		_players.append(player)
		add_child(player)
	_music.volume_db = -9.0
	add_child(_music)


func play(name: String) -> void:
	if not profile.sound:
		return
	for player in _players:
		if not player.playing:
			player.stream = _files[name]
			player.play()
			return


func music(name: String) -> void:
	if name != _playing:
		_playing = name
		var tune: AudioStreamOggVorbis = load("res://music/%s.ogg" % name)
		tune.loop = true
		_music.stream = tune
	refresh_music()


func refresh_music() -> void:
	if profile.music and not _music.playing:
		_music.play()
	elif not profile.music:
		_music.stop()


func buzz(milliseconds: int) -> void:
	if profile.vibration:
		Input.vibrate_handheld(milliseconds)
