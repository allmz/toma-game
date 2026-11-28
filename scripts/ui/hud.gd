extends CanvasLayer
## HUD: HP, ульта, Bueno, оружие, сообщения, полоска босса, большой текст по центру.

var player: Node

var _hp_bar: ProgressBar
var _ult_bar: ProgressBar
var _info: Label
var _msg: Label
var _msg_t := 0.0
var _big: Label
var _big_t := 0.0
var _boss_box: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _hint: Label


static func _bar(fg: Color, w: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 18)
	b.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(9)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fg
	fill.set_corner_radius_all(9)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b


static func _settings(size: int, color := Color.WHITE) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 4)
	ls.outline_color = Color(0, 0, 0)
	return ls


func _ready() -> void:
	layer = 5
	var top := VBoxContainer.new()
	top.position = Vector2(24, 18)
	top.add_theme_constant_override("separation", 6)
	add_child(top)

	var hp_row := HBoxContainer.new()
	var hp_l := Label.new()
	hp_l.text = "HP"
	hp_l.label_settings = _settings(20)
	hp_l.custom_minimum_size.x = 64
	hp_row.add_child(hp_l)
	_hp_bar = _bar(Color(0.95, 0.3, 0.4), 260)
	hp_row.add_child(_hp_bar)
	top.add_child(hp_row)

	var ult_row := HBoxContainer.new()
	var ult_l := Label.new()
	ult_l.text = "Ульта"
	ult_l.label_settings = _settings(20)
	ult_l.custom_minimum_size.x = 64
	ult_row.add_child(ult_l)
	_ult_bar = _bar(Color(0.5, 0.85, 0.82), 260)
	ult_row.add_child(_ult_bar)
	top.add_child(ult_row)

	_info = Label.new()
	_info.label_settings = _settings(22)
	top.add_child(_info)

	_msg = Label.new()
	_msg.label_settings = _settings(32, Color(1, 0.95, 0.55))
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_msg.offset_top = 110
	_msg.offset_left = 200
	_msg.offset_right = -200
	add_child(_msg)

	_big = Label.new()
	_big.label_settings = _settings(96, Color(1, 1, 1))
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_big)

	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.offset_left = -300
	_boss_box.offset_right = 300
	_boss_box.offset_top = -110
	_boss_box.offset_bottom = -60
	_boss_box.visible = false
	add_child(_boss_box)
	_boss_name = Label.new()
	_boss_name.label_settings = _settings(28, Color(1, 0.8, 0.8))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(_boss_name)
	_boss_bar = _bar(Color(0.85, 0.2, 0.25), 600)
	_boss_box.add_child(_boss_bar)

	_hint = Label.new()
	_hint.label_settings = _settings(16)
	_hint.text = "WASD — бег   Shift — спринт   Space — прыжок ×2   F/ЛКМ — удар (комбо ×3)   Q — гном   R — к чекпоинту   Esc — пауза"
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 24
	_hint.offset_top = -36
	add_child(_hint)


func show_message(text: String, duration := 3.0) -> void:
	_msg.text = text
	_msg_t = duration


func show_big(text: String, duration := 1.5) -> void:
	_big.text = text
	_big_t = duration


func show_boss(boss_name: String, max_hp: float) -> void:
	_boss_name.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	_boss_box.visible = true


func set_boss_hp(v: float) -> void:
	_boss_bar.value = v


func hide_boss() -> void:
	_boss_box.visible = false


func set_hint(text: String) -> void:
	_hint.text = text


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg.text = ""
	if _big_t > 0.0:
		_big_t -= delta
		if _big_t <= 0.0:
			_big.text = ""
	if player and is_instance_valid(player):
		_hp_bar.max_value = player.max_hp
		_hp_bar.value = player.hp
		_ult_bar.value = player.ult
		var w := "палка" if Game.weapon == "stick" else "руки"
		var ult_txt := ""
		if player.is_gnome:
			ult_txt = "   ГНОМ %.1f с" % maxf(player.gnome_timer, 0.0)
		elif player.ult >= 100.0:
			ult_txt = "   УЛЬТА ГОТОВА [Q]"
		_info.text = "Bueno: %d    Золотые: %d    Оружие: %s%s%s" % [
			Game.bueno, Game.golden.size(), w, ult_txt, "    ГРИНД!" if player.grinding else ""]
