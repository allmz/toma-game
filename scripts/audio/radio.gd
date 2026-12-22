extends Node
## Радио в машине: играет песни девочек по кругу в случайном порядке.
## N — следующий трек, M — выключить/включить.

signal now_playing(text: String)

const STATION := "ТОМА FM 101.7"
## Названия пока условные — заменить на настоящие.
const TRACKS := [
	{"title": "26", "path": "res://assets/music/track_01.ogg"},
	{"title": "Трек 2", "path": "res://assets/music/track_02.ogg"},
	{"title": "Трек 3", "path": "res://assets/music/track_03.ogg"},
]

var player: AudioStreamPlayer
var _order: Array = []
var _idx := -1
var muted := false


func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.volume_db = -4.0
	add_child(player)
	player.finished.connect(next_track)
	_order = range(TRACKS.size())
	_order.shuffle()
	for a in [["radio_next", KEY_N], ["radio_mute", KEY_M]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = a[1]
			InputMap.action_add_event(a[0], ev)


func start() -> void:
	next_track()


func next_track() -> void:
	_idx = (_idx + 1) % _order.size()
	var t: Dictionary = TRACKS[_order[_idx]]
	if DisplayServer.get_name() == "headless":
		return
	var stream: AudioStream = load(t.path)
	if stream == null:
		return
	player.stream = stream
	if not muted:
		player.play()
	now_playing.emit("%s — сейчас играет: «%s»" % [STATION, t.title])


func current_title() -> String:
	if _idx < 0:
		return ""
	return TRACKS[_order[_idx]].title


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
