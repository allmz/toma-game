extends CanvasLayer
## Пауза по Esc/P: продолжить, начать уровень заново, карта, главное меню.

var _root: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -170
	box.offset_right = 170
	box.offset_top = -170
	box.offset_bottom = 170
	box.add_theme_constant_override("separation", 12)
	_root.add_child(box)

	var title := Label.new()
	title.text = "ПАУЗА"
	var ls := LabelSettings.new()
	ls.font_size = 54
	ls.outline_size = 10
	ls.outline_color = Color.BLACK
	title.label_settings = ls
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	for spec in [["Продолжить", _resume], ["Заново", _restart], ["Карта города", _to_map], ["Главное меню", _to_menu]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(340, 52)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(spec[1])
		box.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _root.visible:
			_resume()
		else:
			_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume() -> void:
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_map() -> void:
	Game.set_meta("open_map", true)
	Game.go_to_menu()


func _to_menu() -> void:
	Game.go_to_menu()
