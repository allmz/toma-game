extends Node
## Радио в машине: играет песни девочек по кругу в случайном порядке.
## N — следующий трек, M — выключить/включить.

signal now_playing(text: String)

const STATION := "ТОМА FM 101.7"
const Playlist = preload("res://scripts/audio/playlist.gd")

var player: AudioStreamPlayer
var _track: Dictionary = {}
var muted := false


func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.volume_db = -4.0
	add_child(player)
	player.finished.connect(next_track)
	for a in [["radio_next", KEY_N], ["radio_mute", KEY_M]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = a[1]
			InputMap.action_add_event(a[0], ev)


func start() -> void:
	next_track()


func next_track() -> void:
	_track = Playlist.draw()
	if DisplayServer.get_name() == "headless":
		return
	var stream: AudioStream = load(_track.path)
	if stream == null:
		return
	player.stream = stream
	player.volume_db = float(_track.gain) - 1.0
	if not muted:
		player.play()
	now_playing.emit("%s — сейчас играет: «%s»" % [STATION, _track.title])


func current_title() -> String:
	return _track.get("title", "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("radio_next"):
		next_track()
	elif event.is_action_pressed("radio_mute"):
		muted = not muted
		if muted:
			player.stop()
			now_playing.emit("Радио выключено (M — включить)")
		else:
			player.play()
			now_playing.emit("%s — «%s»" % [STATION, current_title()])
