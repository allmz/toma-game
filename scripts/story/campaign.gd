extends CanvasLayer
## Диалоги кампании. Реплики и звуковые дорожки связаны постоянным ID.

const DATA = preload("res://assets/story/campaign.json")
const UIStyle = preload("res://scripts/ui/ui_style.gd")

var _audio: AudioStreamPlayer
var _veil: ColorRect
var _caption: VBoxContainer
var _speaker: Label
var _line: Label
var _hint: Label
var _on_screen := false
var _advance := false
var _skip := false


static func enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	return "--test-story" in args or (not Game.practice_mode and DisplayServer.get_name() != "headless")


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = -3.0
	add_child(_audio)

	_veil = ColorRect.new()
	_veil.color = Color(0.025, 0.032, 0.052, 0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_caption = VBoxContainer.new()
	_caption.alignment = BoxContainer.ALIGNMENT_END
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_constant_override("separation", 6)
	add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caption.offset_left = 38
	_caption.offset_right = -38
	_caption.offset_bottom = -30
	_speaker = UIStyle.label("", 19, UIStyle.TIFFANY, 700, "Rubik")
	_line = UIStyle.label("", 27, UIStyle.CREAM, 500, "Rubik")
	_hint = UIStyle.label("Enter / A — дальше     Esc / B — пропустить сцену", 14, Color.WHITE, 500, "Rubik")
	for label: Label in [_speaker, _line, _hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.04))
		label.add_theme_constant_override("outline_size", 10)
		_caption.add_child(label)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.hide()


func _input(event: InputEvent) -> void:
	if not _on_screen or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel"):
		_skip = true
	elif event.is_action("ui_accept"):
		_advance = true
	else:
		return
	get_viewport().set_input_as_handled()


func play(cue: String, dim := 0.28) -> void:
	var lines: Array = DATA.data.get(cue, [])
	if lines.is_empty() or _on_screen:
		return
	_on_screen = true
	_skip = false
	var previously_paused := get_tree().paused
	get_tree().paused = true
	_veil.color.a = dim
	_caption.show()
	var movie_step := _movie_step()
	for data: Array in lines:
		_advance = false
		_speaker.text = data[2]
		_line.text = data[3]
		var path := "res://assets/story/voices/%s.mp3" % data[0]
		_audio.stream = load(path) if ResourceLoader.exists(path) else null
		var seconds := clampf(1.7 + _line.text.length() * 0.054, 2.5, 11.5)
		if _audio.stream != null:
			_audio.play()
			seconds = maxf(seconds, _audio.stream.get_length() + 0.52)
		while (seconds > 0.0 or _audio.playing) and not _advance and not _skip:
			await get_tree().process_frame
			seconds -= movie_step if movie_step > 0.0 else get_process_delta_time()
		_audio.stop()
		if _skip:
			break
	_caption.hide()
	_veil.color.a = 0
	_on_screen = false
	get_tree().paused = previously_paused


func _movie_step() -> float:
	var args := OS.get_cmdline_user_args()
	var fps_index := args.find("--capture-fps")
	if fps_index >= 0 and fps_index + 1 < args.size():
		return 1.0 / maxf(1.0, args[fps_index + 1].to_float())
	return 0.0


func fade(opacity: float, duration: float) -> void:
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_veil, "color:a", opacity, duration)
	await tween.finished


func end_title() -> void:
	_caption.alignment = BoxContainer.ALIGNMENT_CENTER
	_speaker.text = "ТОМА"
	_line.text = "Путь в рехаб"
	_hint.text = "Голоса  ·  Тома, Сымбат, Амина и Алмаз"
	_caption.show()
	await get_tree().create_timer(3.2).timeout
	_caption.hide()
	_caption.alignment = BoxContainer.ALIGNMENT_END
	_hint.text = "Enter / A — дальше     Esc / B — пропустить сцену"
