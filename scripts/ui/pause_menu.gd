extends CanvasLayer
## Пауза по Esc/P: продолжить, начать уровень заново, карта, главное меню.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

var _root: Control
var _first: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.14, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -230
	box.offset_right = 230
	box.offset_top = -260
	box.offset_bottom = 310
	box.offset_top = -310
	box.add_theme_constant_override("separation", 16)
	_root.add_child(box)

	var title := UIStyle.label("ПАУЗА", 72, UIStyle.CREAM, 900)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var cols := [UIStyle.PINK, UIStyle.PURPLE, UIStyle.TIFFANY.darkened(0.25), UIStyle.PURPLE.darkened(0.2)]
	var i := 0
	for spec in [["Продолжить", _resume], ["Заново", _restart], ["Карта города", _to_map], ["Главное меню", _to_menu]]:
		var b := UIStyle.button(spec[0], cols[i], 28, 460)
		b.pressed.connect(spec[1])
		box.add_child(b)
		i += 1
	_first = box.get_child(1)
	var camera_label := UIStyle.label("Чувствительность камеры · %d%%" % roundi(Game.camera_sensitivity * 100), 18, UIStyle.CREAM, 700, "Rubik")
	camera_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(camera_label)
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.30
	sensitivity.max_value = 1.30
	sensitivity.step = 0.05
	sensitivity.value = Game.camera_sensitivity
	sensitivity.value_changed.connect(func(value: float) -> void:
		Game.camera_sensitivity = value
		camera_label.text = "Чувствительность камеры · %d%%" % roundi(value * 100)
		Game._save_settings())
	box.add_child(sensitivity)
	var tip := UIStyle.label("F9 — качество графики   F3 — FPS", 16, Color(1, 1, 1, 0.6), 500, "Rubik")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if get_tree().paused and not _root.visible:
			return    # открыто что-то другое (инвентарь)
		if _root.visible:
			_resume()
		else:
			_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _first:
		_first.grab_focus()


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
