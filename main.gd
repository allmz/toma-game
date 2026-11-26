extends Node3D
## Тестовая локация: собирает уровень из плейсхолдеров кодом.
## Зоны: рампы, прыжковая цепочка, движущаяся платформа, рельса для гринда,
## комната для гнома, ящики с физикой, арена с нормисами, душ.

const Util = preload("res://util.gd")
const PlayerScript = preload("res://player.gd")
const EnemyScript = preload("res://enemy.gd")
const Collectible = preload("res://collectible.gd")

const GROUND := Color(0.32, 0.68, 0.28)
const STONE := Color(0.78, 0.72, 0.62)
const PINK := Color(1.0, 0.55, 0.75)
const PURPLE := Color(0.6, 0.45, 0.95)
const ORANGE := Color(1.0, 0.65, 0.25)

var player: CharacterBody3D
var golden_total := 0

var _hud: Label
var _msg: Label
var _msg_t := 0.0
var _movers: Array = []
var _time := 0.0


func _ready() -> void:
	randomize()
	_setup_input()
	_setup_environment()
	_build_level()
	_spawn_player()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	show_message("Тестовая локация. Esc — отпустить мышь")


# ================================================================ ввод

func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("attack", [KEY_F])
	_add_keys("ult", [KEY_Q])
	_add_keys("reset", [KEY_R])
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mb)


# ================================================================ окружение

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.55, 1.0)
	sm.sky_horizon_color = Color(0.75, 0.88, 1.0)
	sm.ground_horizon_color = Color(0.75, 0.88, 1.0)
	sm.ground_bottom_color = Color(0.35, 0.5, 0.35)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.25
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)


# ================================================================ хелперы

func add_box(pos: Vector3, size: Vector3, color: Color, rot_deg := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = Util.make_mat(color)
	mi.mesh = bm
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


func add_sign(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = 72
	l.outline_size = 14
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)


func add_bueno(pos: Vector3, golden := false) -> void:
	var c := Collectible.new()
	c.golden = golden
	c.position = pos
	add_child(c)
	if golden:
		golden_total += 1


func add_mover(a: Vector3, b: Vector3, size: Vector3, color: Color, speed: float) -> void:
	var mp := AnimatableBody3D.new()
	mp.sync_to_physics = true
	mp.position = a
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = Util.make_mat(color)
	mi.mesh = bm
	mp.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	mp.add_child(cs)
	add_child(mp)
	_movers.append({"node": mp, "a": a, "b": b, "speed": speed})


func add_rail(points: Array) -> void:
	var path := Path3D.new()
	var curve := Curve3D.new()
	curve.bake_interval = 0.2
	for i in points.size():
		var p: Vector3 = points[i]
		var t := Vector3.ZERO
		if i > 0 and i < points.size() - 1:
			t = (points[i + 1] - points[i - 1]) * 0.25
		curve.add_point(p, -t, t)
	path.curve = curve
	path.add_to_group("rails")
	add_child(path)

	var rail_mat := Util.make_mat(Color(0.92, 0.92, 1.0), false)
	rail_mat.metallic = 0.8
	rail_mat.roughness = 0.3
	var post_mat := Util.make_mat(Color(0.4, 0.4, 0.5))
	var total := curve.get_baked_length()
	var step := 0.5
	var d := 0.0
	var since_post := 0.0
	while d < total:
		var a := curve.sample_baked(d)
		var b := curve.sample_baked(minf(d + step, total))
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.14, a.distance_to(b) + 0.03)
		bm.material = rail_mat
		seg.mesh = bm
		path.add_child(seg)
		if a.distance_to(b) > 0.01:
			seg.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
		since_post += step
		if since_post >= 3.0 and a.y > 0.4:
			since_post = 0.0
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.12, a.y - 0.1, 0.12)
			pm.material = post_mat
			post.mesh = pm
			post.position = Vector3(a.x, (a.y - 0.1) * 0.5, a.z)
			path.add_child(post)
		d += step


# ================================================================ уровень

func _build_level() -> void:
	# земля
	add_box(Vector3(0, -0.5, 0), Vector3(100, 1, 100), GROUND)
	add_sign(Vector3(0, 3.2, -3), "ТЕСТОВАЯ ЛОКАЦИЯ")

	# --- 1. Рампы: 20° (можно забежать) и 55° (скользко)
	add_box(Vector3(0, 1.82, -10), Vector3(4, 0.5, 12), STONE, Vector3(20, 0, 0))
	add_box(Vector3(0, 3.6, -19), Vector3(6, 0.5, 6), STONE)
	add_box(Vector3(6, 4.6, -10), Vector3(3, 0.5, 12), Color(0.75, 0.7, 0.65), Vector3(55, 0, 0))
	add_sign(Vector3(0, 2.6, -5), "рампа 20°")
	add_sign(Vector3(6, 2.6, -5), "55° — не забежать")
	for i in 4:
		add_bueno(Vector3(0, 1.4 + i * 0.9, -6.5 - i * 2.5))

	# --- 2. Прыжковая цепочка
	var plats := [Vector3(0, 4.5, -25), Vector3(3, 5.5, -30), Vector3(-1, 6.5, -35), Vector3(2, 8.0, -40)]
	for p in plats:
		add_box(p, Vector3(3, 0.5, 3), PINK)
		add_bueno(p + Vector3(0, 1.0, 0))
	add_sign(Vector3(0, 7.5, -25), "прыжки / двойной прыжок")

	# --- 3. Движущаяся платформа + финиш с золотым Bueno
	add_mover(Vector3(2, 8.0, -46), Vector3(12, 8.0, -46), Vector3(3, 0.5, 3), PURPLE, 0.12)
	add_box(Vector3(17, 8.0, -46), Vector3(5, 0.5, 5), ORANGE)
	add_bueno(Vector3(17, 9.3, -46), true)
	add_sign(Vector3(17, 11, -46), "ФИНИШ")

	# --- 4. Рельса для гринда
	add_rail([
		Vector3(6, 1.2, 4), Vector3(14, 2.2, 5), Vector3(22, 3.8, 1),
		Vector3(28, 4.5, -7), Vector3(28, 3.5, -17), Vector3(22, 2.0, -24), Vector3(15, 1.0, -26),
	])
	add_sign(Vector3(6, 3.5, 4), "РЕЛЬСА: запрыгни сверху")
	for p in [Vector3(14, 3.2, 5), Vector3(22, 4.8, 1), Vector3(28, 5.5, -7), Vector3(28, 4.5, -17), Vector3(22, 3.0, -24)]:
		add_bueno(p)

	# --- 5. Комната гнома: вход только через низкую дыру (0.7 м)
	var c := Vector3(-20, 0, -8)
	var wall_h := 6.0
	add_box(c + Vector3(0, wall_h / 2, -3), Vector3(6.4, wall_h, 0.4), STONE)            # задняя
	add_box(c + Vector3(-3, wall_h / 2, 0), Vector3(0.4, wall_h, 6.4), STONE)            # левая
	add_box(c + Vector3(3, wall_h / 2, 0), Vector3(0.4, wall_h, 6.4), STONE)             # правая
	add_box(c + Vector3(-1.95, wall_h / 2, 3), Vector3(2.5, wall_h, 0.4), STONE)         # перед слева
	add_box(c + Vector3(1.95, wall_h / 2, 3), Vector3(2.5, wall_h, 0.4), STONE)          # перед справа
	add_box(c + Vector3(0, 0.7 + (wall_h - 0.7) / 2, 3), Vector3(1.4, wall_h - 0.7, 0.4), STONE)  # над дырой
	add_box(c + Vector3(0, wall_h + 0.2, 0), Vector3(6.4, 0.4, 6.4), STONE)              # крыша
	add_bueno(c + Vector3(0, 0.8, -1), true)
	add_sign(c + Vector3(0, wall_h + 1.2, 3), "КОМНАТА ГНОМА: Q")

	# --- 6. Ящики с физикой
	for x in 3:
		for y in 3:
			var rb := RigidBody3D.new()
			rb.mass = 1.0
			rb.position = Vector3(-10 + x * 1.05, 0.5 + y * 1.0, 6)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1, 1, 1)
			bm.material = Util.make_mat(Color(0.75, 0.55, 0.3))
			mi.mesh = bm
			rb.add_child(mi)
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(1, 1, 1)
			cs.shape = sh
			rb.add_child(cs)
			add_child(rb)
	add_sign(Vector3(-9, 4.2, 6), "ящики: толкай и бей (F)")

	# --- 7. Арена нормисов
	add_sign(Vector3(0, 3.5, 18), "НОРМИСЫ")
	for p in [Vector3(0, 1.0, 20), Vector3(3, 1.0, 22), Vector3(-3, 1.0, 22)]:
		var e := EnemyScript.new()
		e.position = p
		add_child(e)

	# --- 8. Душ (гэг)
	var s := Vector3(10, 0, 14)
	add_box(s + Vector3(0, 1.25, -0.8), Vector3(1.8, 2.5, 0.15), Color(0.8, 0.95, 1.0))
	add_box(s + Vector3(-0.9, 1.25, 0), Vector3(0.15, 2.5, 1.6), Color(0.8, 0.95, 1.0))
	add_box(s + Vector3(0.9, 1.25, 0), Vector3(0.15, 2.5, 1.6), Color(0.8, 0.95, 1.0))
	add_sign(s + Vector3(0, 3.2, 0), "ДУШ")
	var shower := Area3D.new()
	shower.position = s + Vector3(0, 1, 0)
	var scs := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	sbox.size = Vector3(1.6, 2, 1.4)
	scs.shape = sbox
	shower.add_child(scs)
	add_child(shower)
	shower.body_entered.connect(func(b: Node) -> void:
		if b == player:
			show_message("*включает душ*... воды нет. Фу, буду грязнулькой"))


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = Vector3(0, 1.2, 2)
	add_child(player)
	player.message.connect(show_message)


# ================================================================ HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var ls := LabelSettings.new()
	ls.font_size = 26
	ls.outline_size = 8
	ls.outline_color = Color(0, 0, 0)

	_hud = Label.new()
	_hud.label_settings = ls
	_hud.position = Vector2(24, 16)
	layer.add_child(_hud)

	var hint := Label.new()
	var hs := LabelSettings.new()
	hs.font_size = 18
	hs.outline_size = 6
	hs.outline_color = Color(0, 0, 0)
	hint.label_settings = hs
	hint.text = "WASD — бег   Shift — спринт   Space — прыжок (2 раза — двойной)   F / ЛКМ — удар   Q — гном   R — респаун   Esc — мышь"
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 24
	hint.offset_top = -44
	layer.add_child(hint)

	_msg = Label.new()
	var ms := LabelSettings.new()
	ms.font_size = 34
	ms.outline_size = 10
	ms.outline_color = Color(0, 0, 0)
	ms.font_color = Color(1, 0.95, 0.5)
	_msg.label_settings = ms
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.anchor_left = 0.0
	_msg.anchor_right = 1.0
	_msg.offset_top = 120
	layer.add_child(_msg)


func show_message(text: String) -> void:
	if _msg:
		_msg.text = text
	_msg_t = 3.0


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg.text = ""
	if player and _hud:
		var ult_txt := "%d%%" % int(player.ult)
		if player.is_gnome:
			ult_txt = "ГНОМ %.1f с" % maxf(player.gnome_timer, 0.0)
		elif player.ult >= 100.0:
			ult_txt = "ГОТОВА [Q]"
		_hud.text = "Bueno: %d     Золотые: %d / %d\nHP: %d\nУльта: %s%s" % [
			player.bueno, player.golden_bueno, golden_total, int(player.hp), ult_txt,
			"\nГРИНД!" if player.grinding else ""]


func _physics_process(delta: float) -> void:
	_time += delta
	for m in _movers:
		var t := (sin(_time * m.speed * TAU) + 1.0) * 0.5
		(m.node as AnimatableBody3D).position = (m.a as Vector3).lerp(m.b, t)
