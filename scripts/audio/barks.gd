extends Node
## Short, non-blocking lines share a player so combat voices stay intelligible.

const MOB_ALTERNATES := {
	"mob_stay": "mob_stay_alt",
	"mob_class": "mob_class_alt",
	"mob_game": "mob_game_alt",
	"mob_slots": "mob_slots_alt",
	"mob_drink": "mob_drink_alt",
	"mob_stage": "mob_stage_alt",
}

var _mob_gap := 0.0
var _use_alternate := false
var _voice := AudioStreamPlayer.new()


func _ready() -> void:
	_voice.volume_db = -2.0
	add_child(_voice)


func _process(delta: float) -> void:
	_mob_gap = maxf(_mob_gap - delta, 0.0)


func say_mob(clip: String) -> bool:
	if _mob_gap > 0.0:
		return false
	var selected: String = MOB_ALTERNATES.get(clip, clip) if _use_alternate else clip
	if not say(selected):
		return false
	_use_alternate = not _use_alternate
	_mob_gap = _voice.stream.get_length() + 4.0
	return true


func say(clip: String, priority := false) -> bool:
	if get_tree().paused or (_voice.playing and not priority):
		return false
	var path := "res://assets/story/voices/%s.mp3" % clip
	if not ResourceLoader.exists(path, "AudioStream"):
		return false
	_voice.stream = load(path)
	_voice.play()
	return true


func stop() -> void:
	_voice.stop()
