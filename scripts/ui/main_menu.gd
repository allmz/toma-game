extends Control
## Главное меню + «карта города в айфоне Томы» для выбора уровня.

const TIFFANY := Color(0.506, 0.847, 0.816)

var _main_box: VBoxContainer
var _phone: PanelContainer
var _list: VBoxContainer
var _stats: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.18)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var stripe := ColorRect.new()
	stripe.color = Color(TIFFANY, 0.25)
	stripe.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	stripe.offset_right = 640
	add_child(stripe)

	_main_box = VBoxContainer.new()
	_main_box.position = Vector2(90, 150)
	_main_box.add_theme_constant_override("separation", 14)
	add_child(_main_box)

	_main_box.add_child(_label("ТОМА", 120, TIFFANY))
	_main_box.add_child(_label("Путь в рехаб", 52, Color(1, 0.75, 0.85)))
	_main_box.add_child(_label("тестовая сборка", 22, Color(0.8, 0.8, 0.8)))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 30
	_main_box.add_child(spacer)
	_main_box.add_child(_button("Играть — карта города", _open_phone))
	_main_box.add_child(_button("Персонажи", func() -> void: Game.go_to("res://scenes/character_lineup.tscn")))
	_main_box.add_child(_button("Тестовая локация (механики)", func() -> void: Game.go_to("res://scenes/test_level.tscn")))
	_main_box.add_child(_button("Сбросить прогресс", _reset))
	_main_box.add_child(_button("Выход", func() -> void: get_tree().quit()))

	_build_phone()
	if Game.has_meta("open_map") and Game.get_meta("open_map"):
		Game.set_meta("open_map", false)
		_open_phone()


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 10)
	ls.outline_color = Color(0, 0, 0)
	l.label_settings = ls
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 56)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(cb)
	return b


func _build_phone() -> void:
	_phone = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.08)
	sb.set_corner_radius_all(42)
	sb.set_border_width_all(10)
	sb.border_color = Color(0.85, 0.85, 0.9)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	_phone.add_theme_stylebox_override("panel", sb)
	_phone.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_phone.offset_left = -620
	_phone.offset_right = -120
	_phone.offset_top = -400
	_phone.offset_bottom = 400
	_phone.visible = false
	add_child(_phone)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_phone.add_child(v)
	var status := HBoxContainer.new()
	status.add_child(_label("23:47", 18))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(sp)
	status.add_child(_label("экран разбит · 12%", 18, Color(1, 0.5, 0.5)))
	v.add_child(status)
	v.add_child(_label("Карты — маршрут до рехаба", 26, TIFFANY))
	_stats = _label("", 18, Color(0.9, 0.9, 0.9))
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_stats)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size.y = 44
	back.pressed.connect(func() -> void:
		_phone.visible = false
		_main_box.modulate.a = 1.0)
	v.add_child(back)


func _refresh_phone() -> void:
	for c in _list.get_children():
		c.queue_free()
	var act := ""
	for l in Game.LEVELS:
		if l.act != act:
			act = l.act
			_list.add_child(_label("— " + act + " —", 18, Color(1, 0.8, 0.5)))
		var b := Button.new()
		var done := "  [пройдено]" if Game.completed.has(l.id) else ""
		var ready: bool = l.scene != ""
		b.text = "%d. %s%s%s" % [l.num, l.title, done, "" if ready else "  (скоро)"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 40
		b.add_theme_font_size_override("font_size", 19)
		b.disabled = not Game.is_unlocked(l.id)
		var id: String = l.id
		b.pressed.connect(func() -> void: Game.start_level(id))
		_list.add_child(b)
	_stats.text = "Bueno: %d   Золотые: %d\nИнвентарь: %s" % [
		Game.bueno, Game.golden.size(), ", ".join(PackedStringArray(Game.inventory))]


func _open_phone() -> void:
	_refresh_phone()
	_phone.visible = true
	_main_box.modulate.a = 0.5


func _reset() -> void:
	Game.reset_progress()
	if _phone.visible:
		_refresh_phone()
