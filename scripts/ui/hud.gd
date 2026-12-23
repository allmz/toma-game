extends CanvasLayer
## HUD: карточка Томы (портрет + кольцо ульты-гнома, HP, танец), Bueno и оружие,
## мини-карта, полоска босса с уровнем опасности, сообщения, подсказки по кнопкам.

signal boss_started
signal boss_ended

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const FancyBar = preload("res://scripts/ui/fancy_bar.gd")
const Minimap = preload("res://scripts/ui/minimap.gd")
const InventoryUI = preload("res://scripts/ui/inventory_ui.gd")

var player: Node:
	set(v):
		player = v
		if _minimap and v and is_inside_tree():
			_minimap.setup(get_parent(), v)

var _hp_bar: Control
var _hp_txt: Label
var _super_bar: Control
var _super_lbl: Label
var _portrait: Control
var _bueno_lbl: Label
var _weapon_icon: TextureRect
var _weapon_lbl: Label
var _msg: Label
var _msg_t := 0.0
var _big: Label
var _big_t := 0.0
var _boss_box: Control
var _boss_name: Label
var _boss_tier: Label
var _boss_bar: Control
var _hint: Label
var _minimap: Control
var _bigmap: Control
var _toast_box: VBoxContainer
var _inventory: CanvasLayer
var _last_bueno := -1


func _ready() -> void:
	layer = 5
	# ---------------- карточка Томы (слева сверху)
	var card := Control.new()
	card.position = Vector2(26, 22)
	add_child(card)
	_portrait = _PortraitRing.new()
	_portrait.size = Vector2(118, 118)
	card.add_child(_portrait)

	_hp_bar = FancyBar.new()
	_hp_bar.position = Vector2(128, 26)
	_hp_bar.size = Vector2(330, 34)
	_hp_bar.color_a = Color(1.0, 0.28, 0.5)
	_hp_bar.color_b = Color(1.0, 0.55, 0.72)
	card.add_child(_hp_bar)
	_hp_txt = UIStyle.label("100", 20)
	_hp_txt.position = Vector2(140, 28)
	card.add_child(_hp_txt)

	_super_bar = FancyBar.new()
	_super_bar.position = Vector2(132, 72)
	_super_bar.size = Vector2(250, 20)
	_super_bar.color_a = UIStyle.YELLOW
	_super_bar.color_b = Color(1.0, 0.55, 0.3)
	_super_bar.segments = 4
	_super_bar.skew = 10.0
	card.add_child(_super_bar)
	_super_lbl = UIStyle.label("ТАНЕЦ", 15, UIStyle.YELLOW)
	_super_lbl.position = Vector2(392, 68)
	card.add_child(_super_lbl)

	# Bueno + оружие
	var row := HBoxContainer.new()
	row.position = Vector2(130, 104)
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var bueno_ic := TextureRect.new()
	bueno_ic.texture = UIStyle.icon("bueno")
	bueno_ic.custom_minimum_size = Vector2(46, 46)
	bueno_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bueno_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(bueno_ic)
	_bueno_lbl = UIStyle.label("0", 26, UIStyle.CREAM)
	row.add_child(_bueno_lbl)
	var sp := Control.new()
	sp.custom_minimum_size.x = 18
	row.add_child(sp)
	_weapon_icon = TextureRect.new()
	_weapon_icon.custom_minimum_size = Vector2(46, 46)
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_weapon_icon)
	_weapon_lbl = UIStyle.label("руки", 18, UIStyle.TIFFANY)
	row.add_child(_weapon_lbl)

	# ---------------- мини-карта (справа сверху)
	_minimap = Minimap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -290
	_minimap.offset_right = -24
	_minimap.offset_top = 22
	_minimap.offset_bottom = 288
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_minimap)
	var map_hint := UIStyle.label("M — карта", 13, Color(1, 1, 1, 0.75), 600)
	map_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_hint.offset_left = -205
	map_hint.offset_top = 292
	add_child(map_hint)

	# ---------------- сообщения
	_msg = UIStyle.label("", 28, UIStyle.YELLOW, 700)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_msg.offset_top = 190
	_msg.offset_left = 320
	_msg.offset_right = -320
	add_child(_msg)

	_big = UIStyle.label("", 84, UIStyle.CREAM, 900)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.pivot_offset = Vector2(800, 450)
	add_child(_big)

	# ---------------- босс (сверху по центру)
	_boss_box = Control.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.offset_left = -330
	_boss_box.offset_right = 330
	_boss_box.offset_top = -170
	_boss_box.offset_bottom = -52
	_boss_box.visible = false
	add_child(_boss_box)
	_boss_name = UIStyle.label("", 30, UIStyle.CREAM, 900)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.size = Vector2(660, 40)
	_boss_box.add_child(_boss_name)
	_boss_bar = FancyBar.new()
	_boss_bar.position = Vector2(10, 46)
	_boss_bar.size = Vector2(640, 28)
	_boss_bar.color_a = Color(0.85, 0.12, 0.2)
	_boss_bar.color_b = Color(1.0, 0.35, 0.35)
	_boss_bar.segments = 20
	_boss_box.add_child(_boss_bar)
	_boss_tier = UIStyle.label("", 17, UIStyle.GREEN)
	_boss_tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_tier.position = Vector2(0, 82)
	_boss_tier.size = Vector2(660, 26)
	_boss_box.add_child(_boss_tier)

	# ---------------- тосты подобранных предметов (справа снизу)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.offset_left = -420
	_toast_box.offset_right = -24
	_toast_box.offset_top = -300
	_toast_box.offset_bottom = -70
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	add_child(_toast_box)

	# ---------------- подсказка по кнопкам
	_hint = UIStyle.label("", 14, Color(1, 1, 1, 0.8), 500, "Rubik")
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 26
	_hint.offset_top = -40
	_hint.text = _default_hint()
	add_child(_hint)

	_inventory = InventoryUI.new()
	get_parent().add_child.call_deferred(_inventory)
	Game.items_changed.connect(_refresh_weapon)
	_refresh_weapon()


func _default_hint() -> String:
	if Input.get_connected_joypads().size() > 0:
		return "✕ прыжок   □ удар   ◯ перекат   R3 присед   △ лечение (Bueno)   L1 гном   R1 танец   L3 спринт   тачпад — инвентарь"
	return "WASD бег   Shift спринт   Space прыжок   F/ЛКМ удар   Ctrl/ПКМ перекат   C присед   E лечение за Bueno   Q гном   X танец   Tab инвентарь"


func _refresh_weapon() -> void:
	var w := Game.weapon
	_weapon_icon.texture = UIStyle.icon(w) if w != "" else UIStyle.icon("fist")
	_weapon_lbl.text = Game.ITEMS[w].name if Game.ITEMS.has(w) else "кулаки"


func show_message(text: String, duration := 3.0) -> void:
	if text.begins_with("+ "):
		_toast(text.substr(2))
		return
	_msg.text = text
	_msg_t = duration
	_msg.modulate.a = 1.0


func _toast(text: String) -> void:
	var p := PanelContainer.new()
	var st := UIStyle.box(Color(0.16, 0.11, 0.3, 0.92), 16, UIStyle.INK, 4, 5)
	st.content_margin_left = 14
	st.content_margin_right = 16
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", st)
	var l := UIStyle.label("+ " + text, 18, UIStyle.TIFFANY, 700)
	p.add_child(l)
	_toast_box.add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func show_big(text: String, duration := 1.5) -> void:
	_big.text = text
	_big_t = duration
	_big.scale = Vector2.ONE * 1.4
	_big.modulate.a = 1.0
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_big, "scale", Vector2.ONE, 0.35)


func show_boss(boss_name: String, max_hp: float, tier := "", level := 0) -> void:
	boss_started.emit()
	_boss_name.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	var col: Color = UIStyle.TIER_COLORS.get(tier, UIStyle.CREAM)
	_boss_tier.label_settings = UIStyle.ls(17, col)
	var skulls := ""
	match tier:
		"ИЗИ":
			skulls = "☠"
		"НОРМ":
			skulls = "☠☠"
		"ОПАСНЫЙ":
			skulls = "☠☠☠"
		"СМЕРТЕЛЬНЫЙ":
			skulls = "☠☠☠☠"
	_boss_tier.text = ("УР. %d  ·  %s БОСС  %s" % [level, tier, skulls]) if tier != "" else ""
	_boss_box.visible = true
	_boss_box.modulate.a = 0.0
	create_tween().tween_property(_boss_box, "modulate:a", 1.0, 0.4)


func set_boss_hp(v: float) -> void:
	_boss_bar.value = v


func hide_boss() -> void:
	boss_ended.emit()
	var tw := create_tween()
	tw.tween_property(_boss_box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void: _boss_box.visible = false)


func set_hint(text: String) -> void:
	_hint.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not get_tree().paused:
		_minimap.big = not _minimap.big
		if _minimap.big:
			_minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
			_minimap.offset_left = 0
			_minimap.offset_right = 0
			_minimap.offset_top = 0
			_minimap.offset_bottom = 0
		else:
			_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_minimap.offset_left = -290
			_minimap.offset_right = -24
			_minimap.offset_top = 22
			_minimap.offset_bottom = 288


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		_msg.modulate.a = clampf(_msg_t / 0.4, 0.0, 1.0)
		if _msg_t <= 0.0:
			_msg.text = ""
	if _big_t > 0.0:
		_big_t -= delta
		_big.modulate.a = clampf(_big_t / 0.35, 0.0, 1.0)
		if _big_t <= 0.0:
			_big.text = ""
	if player == null or not is_instance_valid(player):
		return
	_hp_bar.max_value = player.max_hp
	_hp_bar.value = player.hp
	_hp_txt.text = "%d" % ceili(maxf(player.hp, 0.0))
	_hp_bar.pulse = player.hp < player.max_hp * 0.3
	_super_bar.value = player.super_meter
	var ready: bool = player.super_meter >= 100.0
	_super_bar.pulse = ready
	_super_lbl.text = ("ТАНЕЦ! " + ("R1" if Input.get_connected_joypads().size() > 0 else "X")) if ready else "ТАНЕЦ"
	_portrait.ult = player.ult
	_portrait.gnome = player.is_gnome
	_portrait.gnome_left = player.gnome_timer
	_portrait.hurt = player._hurt_cd
	if Game.bueno != _last_bueno:
		if _last_bueno >= 0:
			_bueno_lbl.pivot_offset = _bueno_lbl.size / 2.0
			_bueno_lbl.scale = Vector2.ONE * (1.35 if Game.bueno > _last_bueno else 0.8)
			create_tween().tween_property(_bueno_lbl, "scale", Vector2.ONE, 0.2)
		_last_bueno = Game.bueno
		_bueno_lbl.text = str(Game.bueno)


## Круглый портрет Томы с кольцом ульты-гнома вокруг.
class _PortraitRing extends Control:
	const UIS = preload("res://scripts/ui/ui_style.gd")
	var ult := 0.0
	var gnome := false
	var gnome_left := 0.0
	var hurt := 0.0
	var _tex: Texture2D
	var _t := 0.0

	func _ready() -> void:
		_tex = UIS.icon("toma_portrait")

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0 - 8.0
		var ink := UIS.INK
		draw_circle(c + Vector2(0, 6), r + 8, Color(ink, 0.5))
		draw_circle(c, r + 8, ink)
		# кольцо ульты
		var frac := clampf(ult / 100.0, 0.0, 1.0)
		if gnome:
			frac = clampf(gnome_left / 8.0, 0.0, 1.0)
		var ring_col := UIS.TIFFANY if frac < 1.0 or gnome else UIS.TIFFANY.lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 8.0))
		draw_arc(c, r + 1, -PI / 2, -PI / 2 + TAU * frac, 64, ring_col, 9.0, true)
		draw_circle(c, r - 4, Color(0.95, 0.75, 0.85))
		if _tex:
			# портрет в круге (многоугольник с UV)
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 48:
				var a := TAU * i / 48.0
				var v := Vector2(cos(a), sin(a))
				pts.append(c + v * (r - 4))
				uvs.append(Vector2(0.5, 0.5) + v * 0.5)
			var tint := Color(1, 0.6, 0.6) if hurt > 0.6 else Color.WHITE
			draw_colored_polygon(pts, tint, uvs, _tex)
		# значок «Q / L1» когда ульта готова
		if frac >= 1.0 and not gnome:
			var bp := c + Vector2(r * 0.72, r * 0.72)
			draw_circle(bp, 17, ink)
			draw_circle(bp, 14, UIS.TIFFANY)
			var f := UIS.font(900)
			var key := "L1" if Input.get_connected_joypads().size() > 0 else "Q"
			draw_string(f, bp + Vector2(-6 if key == "Q" else -11, 6), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
