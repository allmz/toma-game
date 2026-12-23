extends Control
## Главное меню: 3D-сцена (Тома и девочки на сцене, летают Kinder Bueno), логотип,
## «конфетные» кнопки и айфон Томы с картой города для выбора уровня.

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")

const SKY_SHADER := """
shader_type sky;
void sky() {
	float y = EYEDIR.y;
	vec3 top = vec3(0.30, 0.16, 0.62);
	vec3 mid = vec3(0.95, 0.42, 0.70);
	vec3 low = vec3(1.0, 0.78, 0.55);
	vec3 c = mix(mid, top, smoothstep(0.0, 0.6, y));
	c = mix(low, c, smoothstep(-0.25, 0.05, y));
	// мягкие «пятна» света
	float a = atan(EYEDIR.x, EYEDIR.z);
	c += vec3(1.0, 0.9, 1.0) * 0.06 * (sin(a * 7.0 + TIME * 0.2) * 0.5 + 0.5) * smoothstep(0.5, 0.0, abs(y - 0.15));
	COLOR = c;
}
"""

var _main_box: VBoxContainer
var _phone: PanelContainer
var _list: VBoxContainer
var _stats: Label
var _cam: Camera3D
var _cam_t := 0.0
var _buenos: Array = []
var _logo: Control
var _quality_btn: Button
var _music: AudioStreamPlayer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_stage()

	# лёгкое затемнение слева, чтобы читались кнопки
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.1, 0.05, 0.2, 0.75))
	g.set_color(1, Color(0.1, 0.05, 0.2, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 900
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	# логотип
	_logo = Control.new()
	_logo.position = Vector2(86, 52)
	add_child(_logo)
	var title_shadow := UIStyle.label("ТОМА", 150, UIStyle.PINK, 900)
	title_shadow.position = Vector2(8, 10)
	_logo.add_child(title_shadow)
	var title := UIStyle.label("ТОМА", 150, UIStyle.CREAM, 900)
	_logo.add_child(title)
	var ribbon := PanelContainer.new()
	var rs := UIStyle.box(UIStyle.TIFFANY, 14, UIStyle.INK, 5, 6)
	rs.content_margin_left = 22
	rs.content_margin_right = 22
	rs.content_margin_top = 4
	rs.content_margin_bottom = 6
	ribbon.add_theme_stylebox_override("panel", rs)
	ribbon.add_child(UIStyle.label("ПУТЬ В РЕХАБ", 38, UIStyle.CREAM, 900))
	ribbon.position = Vector2(150, 176)
	ribbon.rotation_degrees = -4.0
	_logo.add_child(ribbon)

	# кнопки
	_main_box = VBoxContainer.new()
	_main_box.position = Vector2(96, 320)
	_main_box.add_theme_constant_override("separation", 14)
	add_child(_main_box)
	var next := _next_level()
	var specs := [
		["Играть", UIStyle.PINK, _open_phone],
	]
	if next != "":
		specs.append(["Дальше: " + Game.level_info(next).title, UIStyle.PURPLE, func() -> void: Game.start_level(next)])
	specs += [
		["Персонажи", UIStyle.TIFFANY.darkened(0.25), func() -> void: Game.go_to("res://scenes/character_lineup.tscn")],
		["Полигон (механики)", UIStyle.PURPLE.darkened(0.15), func() -> void: Game.go_to("res://scenes/test_level.tscn")],
	]
	for s in specs:
		var b := UIStyle.button(s[0], s[1], 28, 470)
		b.pressed.connect(s[2])
		_main_box.add_child(b)
	_quality_btn = UIStyle.button("", Color(0.32, 0.25, 0.5), 22, 470)
	_quality_btn.pressed.connect(_cycle_quality)
	_main_box.add_child(_quality_btn)
	_update_quality_btn()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var reset := UIStyle.button("Сброс", Color(0.55, 0.22, 0.3), 20, 228)
	reset.pressed.connect(_reset)
	row.add_child(reset)
	var quit := UIStyle.button("Выход", Color(0.3, 0.22, 0.4), 20, 228)
	quit.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(quit)
	_main_box.add_child(row)

	# плашки прогресса снизу
	var chips := HBoxContainer.new()
	chips.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chips.offset_left = 96
	chips.offset_top = -86
	chips.add_theme_constant_override("separation", 12)
	add_child(chips)
	chips.add_child(_chip("bueno", "%d Bueno" % Game.bueno))
	chips.add_child(_chip("", "★ %d золотых" % Game.golden.size()))
	chips.add_child(_chip("", "%d / %d уровней" % [Game.completed.size(), Game.LEVELS.size()]))

	_build_phone()
	# анимация появления
	var i := 0
	for c in _main_box.get_children():
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_interval(0.08 * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.25)
		i += 1
	_logo.scale = Vector2.ONE * 0.85
	_logo.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(_logo, "scale", Vector2.ONE, 0.9)
	(_main_box.get_child(0) as Control).grab_focus()

	if DisplayServer.get_name() != "headless":
		var track: Dictionary = preload("res://scripts/audio/playlist.gd").draw()
		_music = AudioStreamPlayer.new()
		_music.stream = load(track.path)
		_music.volume_db = float(track.gain) - 13.0
		add_child(_music)
		_music.play()

	if Game.has_meta("open_map") and Game.get_meta("open_map"):
		Game.set_meta("open_map", false)
		_open_phone()


func _chip(icon_id: String, text: String) -> Control:
	var p := PanelContainer.new()
	var st := UIStyle.box(Color(0.16, 0.11, 0.3, 0.85), 18, UIStyle.INK, 4, 4)
	st.content_margin_left = 12
	st.content_margin_right = 16
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	p.add_child(h)
	if icon_id != "":
		var ic := TextureRect.new()
		ic.texture = UIStyle.icon(icon_id)
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ic)
	h.add_child(UIStyle.label(text, 20, UIStyle.CREAM, 700))
	return p


func _next_level() -> String:
	for l in Game.LEVELS:
		if l.scene != "" and not Game.completed.has(l.id) and Game.is_unlocked(l.id):
			return l.id
	return ""


func _cycle_quality() -> void:
	Game.quality = (Game.quality + 1) % 3
	Game._save_settings()
	Game.apply_quality()
	_update_quality_btn()


func _update_quality_btn() -> void:
	_quality_btn.text = "Графика: " + Game.QUALITY_NAMES[Game.quality]


# ---------------------------------------------------------------- 3D-сцена

func _build_stage() -> void:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)

	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sm.shader = sh
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.85, 0.95)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = 4 if Engine.get_version_info().minor >= 4 else Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -30, 0)
	key.light_energy = 1.4
	key.shadow_enabled = true
	vp.add_child(key)
	for spec in [[Vector3(-3, 2.5, -2), Color(0.4, 0.95, 0.9)], [Vector3(3, 2.5, -2.5), Color(1.0, 0.4, 0.75)]]:
		var rim := OmniLight3D.new()
		rim.position = spec[0]
		rim.light_color = spec[1]
		rim.light_energy = 3.0
		rim.omni_range = 7.0
		vp.add_child(rim)

	# сцена-подиум
	var floor_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 4.5
	cm.bottom_radius = 4.7
	cm.height = 0.3
	floor_mi.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.48, 0.26, 0.62)
	fm.roughness = 0.25
	fm.metallic = 0.1
	floor_mi.material_override = fm
	floor_mi.position.y = -0.15
	vp.add_child(floor_mi)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.5
	tm.outer_radius = 4.75
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = UIStyle.TIFFANY
	rm.emission_enabled = true
	rm.emission = UIStyle.TIFFANY
	rm.emission_energy_multiplier = 1.5
	ring.material_override = rm
	vp.add_child(ring)

	# Тома впереди, девочки сзади
	var cast := [
		["toma", Vector3(0.0, 0, 0.6), 0.0, "standing_relax"],
		["amina", Vector3(-1.6, 0, -1.0), 20.0, "sing_01"],
		["aruzhan", Vector3(1.7, 0, -1.2), -20.0, "dribble"],
		["symbat", Vector3(0.2, 0, -2.4), 0.0, "fold_arms"],
	]
	for c in cast:
		if not ResourceLoader.exists("res://assets/characters/%s.glb" % c[0]):
			continue
		var r := RiggedCharacter.new(c[0])
		r.feet_y = 0.0
		r.position = c[1]
		r.rotation_degrees.y = 180.0 + c[2]
		vp.add_child(r)
		r.ready.connect(func() -> void:
			if r.has_anim(c[3]):
				r.hold(c[3])
				if not c[3] in RiggedCharacter.LOOPING:
					r.anim.get_animation(r._names[c[3]]).loop_mode = Animation.LOOP_PINGPONG
			r.anim.seek(randf() * 2.0, true))

	# летающие Kinder Bueno
	if ResourceLoader.exists("res://assets/models/items/bueno.glb"):
		var bs: PackedScene = load("res://assets/models/items/bueno.glb")
		for i in 9:
			var b: Node3D = bs.instantiate()
			b.scale = Vector3.ONE * 1.3
			vp.add_child(b)
			_buenos.append([b, randf() * TAU, randf_range(2.6, 4.2), randf_range(0.4, 2.6), randf_range(0.25, 0.5)])

	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.h_offset = -1.15
	vp.add_child(_cam)
	_cam.current = true


func _process(delta: float) -> void:
	_cam_t += delta
	if _cam:
		var a := sin(_cam_t * 0.15) * 0.3
		_cam.position = Vector3(sin(a) * 4.7, 1.35 + sin(_cam_t * 0.3) * 0.06, cos(a) * 4.7)
		_cam.look_at(Vector3(0, 1.0, -0.4))
	for b in _buenos:
		var n: Node3D = b[0]
		b[1] += delta * b[4]
		n.position = Vector3(cos(b[1]) * b[2], b[3] + sin(_cam_t * 1.3 + b[2]) * 0.2, sin(b[1]) * b[2] - 0.5)
		n.rotation = Vector3(_cam_t * 0.7 + b[2], _cam_t * 1.1 + b[3], 0.3)


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	return UIStyle.label(text, size, color, 700)


# ---------------------------------------------------------------- айфон с картой уровней

func _build_phone() -> void:
	_phone = PanelContainer.new()
	var sb := UIStyle.box(Color(0.07, 0.06, 0.1), 46, Color(0.85, 0.86, 0.92), 10, 10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	_phone.add_theme_stylebox_override("panel", sb)
	_phone.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_phone.offset_left = -640
	_phone.offset_right = -110
	_phone.offset_top = -410
	_phone.offset_bottom = 410
	_phone.visible = false
	add_child(_phone)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_phone.add_child(v)
	var status := HBoxContainer.new()
	status.add_child(UIStyle.label("23:47", 18, UIStyle.CREAM, 600, "Rubik"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(sp)
	status.add_child(UIStyle.label("экран разбит · 12%", 18, Color(1, 0.5, 0.5), 600, "Rubik"))
	v.add_child(status)
	v.add_child(UIStyle.label("Маршрут до рехаба", 30, UIStyle.TIFFANY, 900))
	_stats = UIStyle.label("", 18, Color(0.9, 0.9, 0.9), 500, "Rubik")
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_stats)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	var back := UIStyle.button("Назад", Color(0.3, 0.25, 0.45), 20, 200)
	back.pressed.connect(func() -> void:
		_phone.visible = false
		_main_box.modulate.a = 1.0
		(_main_box.get_child(0) as Control).grab_focus())
	v.add_child(back)


func _refresh_phone() -> void:
	for c in _list.get_children():
		c.queue_free()
	var act := ""
	var first: Button = null
	for l in Game.LEVELS:
		if l.act != act:
			act = l.act
			_list.add_child(UIStyle.label("— " + act + " —", 18, Color(1, 0.8, 0.5), 700))
		var b := Button.new()
		var done: bool = Game.completed.has(l.id)
		var ready: bool = l.scene != ""
		b.text = "%d. %s%s" % [l.num, l.title, "  ✓" if done else ("" if ready else "  · скоро")]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 50
		b.add_theme_font_override("font", UIStyle.font(700))
		b.add_theme_font_size_override("font_size", 19)
		var col := UIStyle.TIFFANY.darkened(0.35) if done else (UIStyle.PINK.darkened(0.15) if ready else Color(0.22, 0.2, 0.3))
		var n := UIStyle.box(col, 16, UIStyle.INK, 3, 3)
		n.content_margin_left = 16
		var h := UIStyle.box(col.lightened(0.2), 16, UIStyle.CREAM, 3, 3)
		h.content_margin_left = 16
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_stylebox_override("focus", h)
		b.add_theme_stylebox_override("pressed", h)
		b.add_theme_stylebox_override("disabled", n)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
		b.disabled = not Game.is_unlocked(l.id)
		var id: String = l.id
		b.pressed.connect(func() -> void: Game.start_level(id))
		_list.add_child(b)
		if first == null and not b.disabled:
			first = b
	_stats.text = "Bueno: %d   Золотые: %d   Предметов: %d" % [Game.bueno, Game.golden.size(), Game.items.size()]
	if first:
		first.grab_focus.call_deferred()


func _open_phone() -> void:
	_refresh_phone()
	_phone.visible = true
	_main_box.modulate.a = 0.35


func _reset() -> void:
	Game.reset_progress()
	if _phone.visible:
		_refresh_phone()
