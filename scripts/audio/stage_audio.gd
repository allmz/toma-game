extends Node
## Окружение, фон прогулки и отдельный плейлист для боя.

const Playlist = preload("res://scripts/audio/playlist.gd")
const AMBIENCE := {
	"apartment": "room",
	"yard": "yard",
	"basketball": "yard",
	"medeu": "mountain",
	"heaven": "heaven",
}
const COMBAT_GAIN := -3.0
const EXPLORATION_GAIN := -11.0

var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _exploration: AudioStreamPlayer
var _track_gain := 0.0
var _combat := false
var _fade: Tween


func _ready() -> void:
	_music = AudioStreamPlayer.new()
	_music.finished.connect(_next_track)
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.volume_db = -17.0
	add_child(_ambience)
	_exploration = AudioStreamPlayer.new()
	_exploration.volume_db = EXPLORATION_GAIN
	add_child(_exploration)


func start(level_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var name: String = AMBIENCE.get(level_id, "public_inside")
	_play_loop(_ambience, "res://assets/audio/ambience/%s.wav" % name)
	_play_loop(_exploration, "res://assets/audio/music/city_walk.wav")


func _play_loop(player: AudioStreamPlayer, path: String) -> void:
	var stream: AudioStreamWAV = load(path)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	player.stream = stream
	player.play()


func start_combat() -> void:
	if _combat or DisplayServer.get_name() == "headless":
		return
	_combat = true
	_music.volume_db = -45.0
	_next_track()


func stop_combat() -> void:
	if not _combat:
		return
	_combat = false
	_transition(-50.0, -17.0, EXPLORATION_GAIN, 1.1)
	_fade.chain().tween_callback(_music.stop)


func combat_active() -> bool:
	return _combat


func _next_track() -> void:
	if not _combat:
		return
	var track := Playlist.draw()
	_track_gain = float(track.gain) + COMBAT_GAIN
	_music.stream = load(track.path)
	_music.volume_db = _track_gain if _music.volume_db > -26.0 else -32.0
	_music.play()
	_transition(_track_gain, -25.0, -50.0, 0.45)


func _transition(music_db: float, ambience_db: float, exploration_db: float, time: float) -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween().set_parallel()
	_fade.tween_property(_music, "volume_db", music_db, time)
	_fade.tween_property(_ambience, "volume_db", ambience_db, time)
	_fade.tween_property(_exploration, "volume_db", exploration_db, time)
