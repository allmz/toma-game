extends Node3D
## Гонка 1 — проспект Аль-Фараби. Тома на Porsche GT3 RS цвета Тиффани против трёх таксистов.
## 2 круга. Победа (1-е место) — уровень пройден, +20 Bueno.

const Util = preload("res://scripts/core/util.gd")
const Car = preload("res://scripts/race/car.gd")
const PauseScript = preload("res://scripts/ui/pause_menu.gd")
const Radio = preload("res://scripts/audio/radio.gd")

const LAPS := 2
const ROAD_W := 14.0
const LEVEL_ID := "race_alfarabi"

var track: Curve3D
var track_len := 1.0
var player_car: CharacterBody3D
var cars: Array = []
var camera: Camera3D
var radio: Node
var _radio_lbl: Label
var _radio_t := 0.0

var _state := "countdown"   # countdown | race | done
var _t := 3.5
var _race_time := 0.0
var _finish_order: Array = []

var _lbl_info: Label
var _lbl_big: Label
var _lbl_msg: Label
var _nitro_bar: ProgressBar


func _ready() -> void:
	Game.current_level = LEVEL_ID
	_env()
	_build_track()
	_build_scenery()
	_spawn_cars()
	_build_hud()
	add_child(PauseScript.new())
	radio = Radio.new()
	add_child(radio)
	radio.now_playing.connect(_on_now_playing)
	camera = Camera3D.new()
	camera.top_level = true
	camera.fov = 72.0
	add_child(camera)
	camera.current = true
	_snap_camera()


func _env() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.35, 0.75)
	sm.sky_horizon_color = Color(1.0, 0.62, 0.42)
	sm.ground_horizon_color = Color(1.0, 0.62, 0.42)
	sm.ground_bottom_color = Color(0.25, 0.2, 0.25)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.glow_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(1.0, 0.7, 0.55)
	env.fog_density = 0.002
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25, -60, 0)
	sun.light_color = Color(1.0, 0.78, 0.6)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)


# ---------------------------------------------------------------- трасса

func _track_points() -> Array:
	# прямоугольник со скруглениями ~ 240 × 120 м + шикана на обратной прямой
	return [
		Vector3(0, 0, 0), Vector3(0, 0, -60), Vector3(0, 0, -110),
		Vector3(15, 0, -135), Vector3(45, 0, -145), Vector3(75, 0, -135),
		Vector3(90, 0, -110), Vector3(90, 0, -70), Vector3(100, 0, -50), Vector3(90, 0, -30),
		Vector3(90, 0, 10), Vector3(75, 0, 35), Vector3(45, 0, 45), Vector3(12, 0, 42), Vector3(0, 0, 25),
	]


func _build_track() -> void:
	var pts := _track_points()
	track = Curve3D.new()
	track.bake_interval = 0.5
	var n := pts.size()
	for i in n + 1:
		var p: Vector3 = pts[i % n]
		var prev: Vector3 = pts[(i - 1 + n) % n]
		var next: Vector3 = pts[(i + 1) % n]
		var tan := (next - prev) * 0.25
		track.add_point(p, -tan, tan)
	track_len = track.get_baked_length()
	var path := Path3D.new()
	path.curve = track
	add_child(path)

	# земля
	_static_box(Vector3(45, -0.6, -50), Vector3(400, 1, 400), Color(0.33, 0.55, 0.3))

	var road_mat := Util.make_mat(Color(0.22, 0.22, 0.25))
	var wall_mat := Util.make_mat(Color(0.9, 0.9, 0.9))
	var wall_mat2 := Util.make_mat(Color(0.85, 0.2, 0.2))
	var step := 4.0
	var d := 0.0
	var i := 0
	while d < track_len:
		var a := track.sample_baked(d)
		var b := track.sample_baked(fposmod(d + step, track_len))
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var yaw := atan2(-dir.x, -dir.z)
		var seg_len := a.distance_to(b) + 1.2
		# асфальт
		var road := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ROAD_W, 0.2, seg_len)
		bm.material = road_mat
		road.mesh = bm
		road.position = mid + Vector3(0, -0.2, 0)
		road.rotation.y = yaw
		add_child(road)
		# отбойники
		for side in [-1.0, 1.0]:
			var wb := StaticBody3D.new()
			wb.position = mid + Vector3(-dir.z, 0, dir.x) * side * (ROAD_W / 2 + 0.4) + Vector3(0, 0.6, 0)
			wb.rotation.y = yaw
			var wm := MeshInstance3D.new()
			var wbm := BoxMesh.new()
			wbm.size = Vector3(0.6, 1.2, seg_len)
			wbm.material = wall_mat if i % 2 == 0 else wall_mat2
			wm.mesh = wbm
			wb.add_child(wm)
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(0.6, 1.2, seg_len)
			cs.shape = sh
			wb.add_child(cs)
			add_child(wb)
		# разметка
		if i % 2 == 0:
			var line := Util.box(Vector3(0.3, 0.02, 2.0), Color(1, 1, 1))
			line.position = mid + Vector3(0, -0.09, 0)
			line.rotation.y = yaw
			add_child(line)
		d += step
		i += 1

	# старт/финиш — «шахматка»
	var p0 := track.sample_baked(0.0)
	for k in 14:
		var sq := Util.box(Vector3(1.0, 0.03, 1.0), Color(1, 1, 1) if k % 2 == 0 else Color(0, 0, 0))
		sq.position = p0 + Vector3(-ROAD_W / 2 + 0.5 + k, -0.08, 0)
		add_child(sq)
	var arch_l := Util.box(Vector3(0.6, 7, 0.6), Color(0.15, 0.15, 0.15), p0 + Vector3(-ROAD_W / 2 - 1.2, 3.5, 0))
	var arch_r := Util.box(Vector3(0.6, 7, 0.6), Color(0.15, 0.15, 0.15), p0 + Vector3(ROAD_W / 2 + 1.2, 3.5, 0))
	var arch_t := Util.box(Vector3(ROAD_W + 3, 1.2, 0.6), Color(0.506, 0.847, 0.816), p0 + Vector3(0, 7, 0))
	add_child(arch_l)
	add_child(arch_r)
	add_child(arch_t)
	add_child(Util.label3d("СТАРТ / ФИНИШ", p0 + Vector3(0, 8.4, 0), 120))


func _static_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.add_child(Util.box(size, color))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	add_child(b)


func _build_scenery() -> void:
	# горы Алматы на горизонте
	for k in 7:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 70.0 + (k % 3) * 20.0
		cm.height = 90.0 + (k % 2) * 40.0
		cm.radial_segments = 6
		cm.material = Util.make_mat(Color(0.45, 0.5, 0.65))
		m.mesh = cm
		m.position = Vector3(-200 + k * 75.0, cm.height / 2 - 5, -330)
		add_child(m)
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.0
		cc.bottom_radius = cm.bottom_radius * 0.3
		cc.height = cm.height * 0.3
		cc.radial_segments = 6
		cc.material = Util.make_mat(Color(0.97, 0.97, 1.0))
		cap.mesh = cc
		cap.position = m.position + Vector3(0, cm.height * 0.35, 0)
		add_child(cap)
	# дома и деревья вдоль проспекта
	var d := 0.0
	var k := 0
	while d < track_len:
		var a := track.sample_baked(d)
		var b := track.sample_baked(fposmod(d + 1.0, track_len))
		var dir := (b - a).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		var out := 1.0 if k % 2 == 0 else -1.0
		var tp := a + side * out * (ROAD_W / 2 + 4.0)
		add_child(Util.cylinder(0.2, 3.0, Color(0.45, 0.3, 0.2), tp + Vector3(0, 1.5, 0)))
		add_child(Util.sphere(1.6, Color(0.2, 0.5 + (k % 3) * 0.08, 0.25), tp + Vector3(0, 3.8, 0)))
		if k % 3 == 0:
			var h := 12.0 + (k * 7) % 20
			var bp := a + side * out * (ROAD_W / 2 + 16.0)
			var colors := [Color(0.85, 0.8, 0.7), Color(0.7, 0.75, 0.85), Color(0.9, 0.7, 0.6)]
			add_child(Util.box(Vector3(10, h, 10), colors[k % 3], bp + Vector3(0, h / 2, 0)))
		d += 14.0
		k += 1
	add_child(Util.label3d("пр. АЛЬ-ФАРАБИ", track.sample_baked(60.0) + Vector3(10, 6, 0), 140))


# ---------------------------------------------------------------- машины

func _spawn_cars() -> void:
	var specs := [
		{"name": "Тома", "ai": false, "color": Color(0.506, 0.847, 0.816), "speed": 0.0},
		{"name": "Таксист Ерлан", "ai": true, "color": Color(1.0, 0.85, 0.1), "speed": 28.0},
		{"name": "Таксист Болат", "ai": true, "color": Color(1.0, 0.9, 0.3), "speed": 29.5},
		{"name": "Таксист Серик", "ai": true, "color": Color(0.95, 0.75, 0.15), "speed": 30.5},
	]
	var p0 := track.sample_baked(0.0)
	var t := track.sample_baked(2.0) - p0
	var yaw := atan2(-t.x, -t.z)
	for i in specs.size():
		var s: Dictionary = specs[i]
		var car := Car.new()
		car.is_ai = s.ai
		car.driver_name = s.name
		car.body_color = s.color
		car.ai_speed = s.speed
		car.track = track
		car.track_length = track_len
		car.lane = [-3.0, 3.0, -3.0, 3.0][i]
		var row := 1 + int(i / 2.0)
		var col := -3.0 if i % 2 == 0 else 3.0
		car.position = p0 + Vector3(col, 0.6, row * 7.0)
		car.rotation.y = yaw
		add_child(car)
		cars.append(car)
		if not s.ai:
			player_car = car


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ls := LabelSettings.new()
	ls.font_size = 28
	ls.outline_size = 8
	ls.outline_color = Color.BLACK
	_lbl_info = Label.new()
	_lbl_info.label_settings = ls
	_lbl_info.position = Vector2(24, 18)
	layer.add_child(_lbl_info)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.show_percentage = false
	_nitro_bar.position = Vector2(24, 182)
	_nitro_bar.custom_minimum_size = Vector2(260, 18)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.7, 1.0)
	fill.set_corner_radius_all(9)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(9)
	_nitro_bar.add_theme_stylebox_override("fill", fill)
	_nitro_bar.add_theme_stylebox_override("background", bg)
	layer.add_child(_nitro_bar)

	var big := LabelSettings.new()
	big.font_size = 110
	big.outline_size = 16
	big.outline_color = Color.BLACK
	_lbl_big = Label.new()
	_lbl_big.label_settings = big
	_lbl_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_lbl_big)

	var ms := LabelSettings.new()
	ms.font_size = 26
	ms.outline_size = 8
	ms.outline_color = Color.BLACK
	ms.font_color = Color(1, 0.95, 0.55)
	_lbl_msg = Label.new()
	_lbl_msg.label_settings = ms
	_lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_msg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lbl_msg.offset_top = 120
	layer.add_child(_lbl_msg)

	var hint := Label.new()
	var hs := LabelSettings.new()
	hs.font_size = 16
	hs.outline_size = 5
	hs.outline_color = Color.BLACK
	hint.label_settings = hs
	hint.text = "W/S — газ/тормоз   A/D — руль   Space — ручник (дрифт копит нитро)   Shift — нитро   R — на трассу   N — след. трек   M — радио вкл/выкл   Esc — пауза"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 24
	hint.offset_top = -36
	layer.add_child(hint)
	_lbl_msg.text = "Гонка 2 круга против таксистов. Приди первой!"

	var rpanel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.08, 0.75)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	rpanel.add_theme_stylebox_override("panel", sb)
	rpanel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rpanel.offset_left = -520
	rpanel.offset_right = -24
	rpanel.offset_top = 20
	layer.add_child(rpanel)
	_radio_lbl = Label.new()
	var rs := LabelSettings.new()
	rs.font_size = 20
	rs.font_color = Color(0.506, 0.847, 0.816)
	_radio_lbl.label_settings = rs
	_radio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_lbl.text = "Радио включится на старте"
	rpanel.add_child(_radio_lbl)


# ---------------------------------------------------------------- цикл гонки

func _physics_process(delta: float) -> void:
	for c in cars:
		c.update_progress()

	match _state:
		"countdown":
			_t -= delta
			_lbl_big.text = str(ceili(_t)) if _t > 0.5 else "ПОЕХАЛИ!"
			if _t <= 0.0:
				_state = "race"
				_lbl_big.text = ""
				_lbl_msg.text = ""
				for c in cars:
					c.controls_enabled = true
				radio.start()
		"race":
			_race_time += delta
			_rubber_band()
			for c in cars:
				if not c.finished and c.progress >= LAPS * track_len:
					c.finished = true
					c.finish_time = _race_time
					_finish_order.append(c)
					if c == player_car:
						_on_player_finished()
			if Input.is_action_just_pressed("reset") and player_car:
				player_car._reset_to_track()

	_update_hud()


func _rubber_band() -> void:
	for c in cars:
		if c.is_ai:
			var gap: float = c.progress - player_car.progress
			c.ai_bonus = clampf(-gap / 40.0, -3.0, 3.0)


func _position_of(car: Node) -> int:
	var sorted := cars.duplicate()
	sorted.sort_custom(func(a, b): return a.progress > b.progress)
	if car.finished:
		return _finish_order.find(car) + 1
	return sorted.find(car) + 1


func _update_hud() -> void:
	if player_car == null:
		return
	var lap := clampi(int(floor(player_car.progress / track_len)) + 1, 1, LAPS)
	var pos := _position_of(player_car)
	_lbl_info.text = "Круг %d / %d\nМесто %d / %d\n%d км/ч   %s\nНитро" % [
		lap, LAPS, pos, cars.size(), int(absf(player_car.speed) * 3.6),
		"%.1f с" % _race_time]
	_nitro_bar.value = player_car.nitro


func _on_now_playing(text: String) -> void:
	if _radio_lbl:
		_radio_lbl.text = text


func _on_player_finished() -> void:
	_state = "done"
	var place := _finish_order.find(player_car) + 1
	if place == 1:
		_lbl_big.text = "ПОБЕДА!"
		_lbl_msg.text = "Таксисты в шоке. +20 Bueno"
		Game.add_bueno(20)
		Game.add_golden("%s:0" % LEVEL_ID)
		Game.complete_level(LEVEL_ID)
		await get_tree().create_timer(4.0).timeout
		Game.set_meta("open_map", true)
		Game.go_to_menu()
	else:
		_lbl_big.text = "%d МЕСТО" % place
		_lbl_msg.text = "Надо прийти первой. Esc → «Заново»"


# ---------------------------------------------------------------- камера

func _snap_camera() -> void:
	if player_car == null:
		return
	var fwd: Vector3 = player_car.forward()
	camera.global_position = player_car.global_position - fwd * 9.0 + Vector3(0, 3.5, 0)
	camera.look_at(player_car.global_position + fwd * 4.0 + Vector3(0, 1, 0), Vector3.UP)


func _process(delta: float) -> void:
	if player_car == null:
		return
	var fwd: Vector3 = player_car.forward()
	var dist := 8.5 + absf(player_car.speed) * 0.06
	var target := player_car.global_position - fwd * dist + Vector3(0, 3.3, 0)
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-6.0 * delta))
	camera.look_at(player_car.global_position + fwd * 4.0 + Vector3(0, 1, 0), Vector3.UP)
	camera.fov = lerpf(camera.fov, 72.0 + (14.0 if player_car.boosting else 0.0), 1.0 - exp(-4.0 * delta))
