extends Node3D
## Гонка 1 — ночной проспект Аль-Фараби. Тома на спорткаре цвета Тиффани против пяти таксистов,
## в потоке мирных машин. 3 круга. Боты дожимают на прямых, блокируют и объезжают поток.
## Нитро: Shift; копится в дрифте (Space) и в «слипстриме» — за спиной соперника.
## Победа (1-е место) — уровень пройден, +20 Bueno.

const Campaign = preload("res://scripts/story/campaign.gd")
const Util = preload("res://scripts/core/util.gd")
const Car = preload("res://scripts/race/car.gd")
const PauseScript = preload("res://scripts/ui/pause_menu.gd")
const Radio = preload("res://scripts/audio/radio.gd")
const UIStyle = preload("res://scripts/ui/ui_style.gd")
const FancyBar = preload("res://scripts/ui/fancy_bar.gd")

## Машины (Tripo, без логотипов): у Томы — спорткар цвета Тиффани, у таксистов — то, на чём
## реально бомбят в Алматы: бюджетный седан, малолитражка, бизнес-седан, компактный седан.
## [путь, настоящая длина в метрах]
const PLAYER_CAR := ["res://assets/cars/player.glb", 4.5]
const TAXI_BUDGET := ["res://assets/cars/taxi_budget.glb", 4.5]     # «Кобальт»-класс
const TAXI_MINI := ["res://assets/cars/taxi_mini.glb", 3.5]         # «Матиз»-класс
const TAXI_MIDSIZE := ["res://assets/cars/taxi_midsize.glb", 4.85]  # «Соната»-класс
const TAXI_COMPACT := ["res://assets/cars/taxi_compact.glb", 4.6]   # «Элантра»-класс
const CROSSOVER := ["res://assets/cars/crossover.glb", 4.4]
const RIVAL_CARS := {"Ерлан": TAXI_BUDGET, "Болат": TAXI_MINI, "Серик": TAXI_COMPACT,
		"Дамир": TAXI_BUDGET, "Ахмед «Шумахер»": TAXI_MIDSIZE}
const TRAFFIC_CARS := [CROSSOVER, TAXI_COMPACT, TAXI_MINI, CROSSOVER, TAXI_MIDSIZE, TAXI_BUDGET, CROSSOVER]
const ROAD_W := 14.0
var race_id := "race_alfarabi"
var race_title := "Аль-Фараби"
var lap_count := 3

var track: Curve3D
var track_len := 1.0
var player_car: CharacterBody3D
var cars: Array = []
var camera: Camera3D
var radio: Node
var story: CanvasLayer
var _radio_lbl: Label
var _radio_t := 0.0

var _state := "countdown"   # countdown | race | done
var _t := 3.5
var _race_time := 0.0
var _finish_order: Array = []

var _lbl_big: Label
var _lbl_msg: Label
var _nitro_bar: Control
var _place_lbl: Label
var _lap_lbl: Label
var _speed_lbl: Label
var _time_lbl: Label
var _map: Control
var traffic: Array = []
var _slip_lbl: Label
var _race_environment: Environment
var _moon: DirectionalLight3D


func _ready() -> void:
	Game.current_level = race_id
	_env()
	_build_track()
	_build_scenery()
	_spawn_cars()
	_spawn_traffic()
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
	if Campaign.enabled():
		story = Campaign.new()
		add_child(story)


func _env() -> void:
	## Ночь: тёмно-синее небо со звёздами, оранжевые фонари, неон, мокрый асфальт.
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type sky;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	float y = EYEDIR.y;
	vec3 top = vec3(0.01, 0.015, 0.05);
	vec3 hor = vec3(0.10, 0.07, 0.18);
	vec3 c = mix(hor, top, smoothstep(-0.05, 0.5, y));
	// городская засветка у горизонта
	c += vec3(0.35, 0.16, 0.12) * pow(max(0.0, 1.0 - abs(y) * 6.0), 3.0) * 0.6;
	// звёзды
	vec2 uv = vec2(atan(EYEDIR.x, EYEDIR.z), asin(y)) * 160.0;
	float st = step(0.996, hash(floor(uv))) * smoothstep(0.05, 0.3, y);
	c += vec3(st) * (0.6 + 0.4 * sin(TIME * 2.0 + hash(floor(uv)) * 20.0));
	// луна
	vec3 md = normalize(vec3(-0.4, 0.35, -0.85));
	float m = smoothstep(0.9994, 0.9997, dot(EYEDIR, md));
	c += vec3(1.0, 0.97, 0.88) * m * 2.0 + vec3(0.25, 0.27, 0.35) * pow(max(dot(EYEDIR, md), 0.0), 200.0);
	COLOR = c;
}
"""
	sm.shader = sh
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.4, 0.65)
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = 4 if Engine.get_version_info().minor >= 4 else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.18, 0.12, 0.25)
	env.fog_density = 0.004
	env.ssao_enabled = Game.quality >= 1
	var we := WorldEnvironment.new()
	we.environment = env
	_race_environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-35, 160, 0)
	moon.light_color = Color(0.55, 0.62, 0.9)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)
	_moon = moon
	apply_quality()


func apply_quality() -> void:
	if not _race_environment or not _moon:
		return
	_race_environment.ssao_enabled = Game.quality >= 1
	_race_environment.glow_enabled = Game.quality >= 1
	_moon.shadow_enabled = Game.quality >= 1
	_moon.directional_shadow_max_distance = 55.0 if Game.quality >= 2 else 40.0


# ---------------------------------------------------------------- трасса

func _track_points() -> Array:
	# прямоугольник со скруглениями ~ 240 × 120 м + шикана на обратной прямой
	return [
		Vector3(0, 0, -28), Vector3(0, 0, -60), Vector3(0, 0, -110),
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
	_static_box(Vector3(45, -0.6, -50), Vector3(400, 1, 400), Color(0.07, 0.1, 0.08))

	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.11, 0.11, 0.13)
	road_mat.roughness = 0.22                     # мокрый асфальт — бликует от фонарей
	road_mat.metallic = 0.15
	var wall_mat := Util.make_mat(Color(0.85, 0.85, 0.88))
	var wall_mat2 := Util.glow_mat(Color(1.0, 0.25, 0.35), 0.6)
	_build_road_surface(road_mat)
	var barriers := StaticBody3D.new()
	barriers.name = "Guardrails"
	add_child(barriers)
	var barrier_xforms: Array[Transform3D] = []
	var reflectors: Array[Transform3D] = []
	var stripes: Array[Transform3D] = []
	var stripe_mat := Util.make_mat(Color(0.91, 0.93, 0.96), false)
	var step := 4.0
	var d := 0.0
	var i := 0
	while d < track_len:
		var a := track.sample_baked(d)
		var b := track.sample_baked(minf(d + step, track_len))
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var yaw := atan2(-dir.x, -dir.z)
		var basis := Basis(Vector3.UP, yaw)
		var seg_len := a.distance_to(b) + 0.52
		for side in [-1.0, 1.0]:
			var at: Vector3 = mid + Vector3(-dir.z, 0, dir.x) * side * (ROAD_W * 0.5 + 0.40) + Vector3(0, 0.6, 0)
			var size := Vector3(0.6, 1.2, seg_len)
			var xf := Transform3D(basis.scaled_local(size), at)
			(barrier_xforms if i % 2 == 0 else reflectors).append(xf)
			var collision := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = size
			collision.shape = box
			collision.transform = Transform3D(basis, at)
			barriers.add_child(collision)
		if i % 2 == 0:
			stripes.append(Transform3D(basis.scaled_local(Vector3(0.30, 0.014, 2.0)), Vector3(mid.x, -0.045, mid.z)))
		d += step
		i += 1
	_add_box_batch(wall_mat, barrier_xforms)
	_add_box_batch(wall_mat2, reflectors)
	_add_box_batch(stripe_mat, stripes)

	# старт/финиш — «шахматка»
	var p0 := track.sample_baked(0.0)
	for k in 14:
		var sq := Util.box(Vector3(1.0, 0.03, 1.0), Color(1, 1, 1) if k % 2 == 0 else Color(0, 0, 0))
		sq.position = p0 + Vector3(-ROAD_W / 2 + 0.5 + k, -0.038, 0)
		add_child(sq)
	var arch_l := Util.box(Vector3(0.6, 7, 0.6), Color(0.15, 0.15, 0.15), p0 + Vector3(-ROAD_W / 2 - 1.2, 3.5, 0))
	var arch_r := Util.box(Vector3(0.6, 7, 0.6), Color(0.15, 0.15, 0.15), p0 + Vector3(ROAD_W / 2 + 1.2, 3.5, 0))
	var arch_t := Util.box(Vector3(ROAD_W + 3, 1.2, 0.6), Color(0.506, 0.847, 0.816), p0 + Vector3(0, 7, 0))
	add_child(arch_l)
	add_child(arch_r)
	add_child(arch_t)
	add_child(Util.label3d("СТАРТ / ФИНИШ", p0 + Vector3(0, 8.4, 0), 120))


func _build_road_surface(material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var sections := ceili(track_len / 2.0)
	for i in sections + 1:
		var offset := float(i) * track_len / sections
		var p := track.sample_baked(offset)
		var prev := track.sample_baked(fposmod(offset - 0.5, track_len))
		var next := track.sample_baked(fposmod(offset + 0.5, track_len))
		var tangent := (next - prev).normalized()
		var side := Vector3(-tangent.z, 0, tangent.x)
		for direction in [-1.0, 1.0]:
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2((direction + 1.0) * 0.5, offset * 0.2))
			surface.add_vertex(p + side * direction * (ROAD_W * 0.5 + 0.25) + Vector3.DOWN * 0.065)
	for i in sections:
		var left := i * 2
		for index in [left, left + 2, left + 1, left + 1, left + 2, left + 3]:
			surface.add_index(index)
	var road := MeshInstance3D.new()
	road.mesh = surface.commit()
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)


func _add_box_batch(material: Material, placements: Array[Transform3D]) -> void:
	var mesh := BoxMesh.new()
	mesh.material = material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = placements.size()
	for i in placements.size():
		multi.set_instance_transform(i, placements[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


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


const WINDOWS_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec3 wall = vec3(0.12, 0.12, 0.16);
uniform float seed = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
varying vec3 wpos;
varying vec3 wnorm;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec2 g = abs(wnorm.x) > 0.5 ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	vec2 cell = floor(g / vec2(2.2, 3.0));
	vec2 f = fract(g / vec2(2.2, 3.0));
	float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.8);
	float lit = step(0.55, hash(cell));
	vec3 warm = mix(vec3(1.0, 0.75, 0.4), vec3(0.6, 0.85, 1.0), step(0.85, hash(cell + 3.0)));
	ALBEDO = wall;
	ROUGHNESS = 0.8;
	if (abs(wnorm.y) < 0.5) {
		EMISSION = warm * win * lit * 2.2;
		ALBEDO = mix(wall, vec3(0.05, 0.06, 0.1), win * (1.0 - lit));
	}
}
"""

func _build_scenery() -> void:
	# горы Алматы на горизонте — тёмные силуэты
	for k in 7:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 70.0 + (k % 3) * 20.0
		cm.height = 90.0 + (k % 2) * 40.0
		cm.radial_segments = 6
		cm.material = Util.make_mat(Color(0.05, 0.06, 0.12))
		m.mesh = cm
		m.position = Vector3(-200 + k * 75.0, cm.height / 2 - 5, -330)
		add_child(m)
	var wsh := Shader.new()
	wsh.code = WINDOWS_SHADER
	var lamp_head := Util.glow_mat(Color(1.0, 0.75, 0.4), 4.0)
	var pole_mat := Util.make_mat(Color(0.2, 0.2, 0.23))
	var neon := [Color(1.0, 0.2, 0.6), Color(0.2, 0.9, 1.0), Color(0.6, 0.3, 1.0), Color(1.0, 0.7, 0.1)]
	var signs := ["ШАУРМА 24", "КАЗИНО", "ТЦ «ДОСТЫК»", "АПТЕКА", "КАРАОКЕ", "BUENO"]
	var d := 0.0
	var k := 0
	while d < track_len:
		var a := track.sample_baked(d)
		var b := track.sample_baked(fposmod(d + 1.0, track_len))
		var dir := (b - a).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		var out := 1.0 if k % 2 == 0 else -1.0
		# фонарь: столб + светящаяся голова; настоящий свет — через один
		var lp := a + side * out * (ROAD_W / 2 + 1.6)
		var pole := Util.cylinder(0.12, 7.0, Color.WHITE, lp + Vector3(0, 3.5, 0))
		pole.material_override = pole_mat
		add_child(pole)
		var head := Util.box(Vector3(0.9, 0.18, 0.4), Color.WHITE, lp + Vector3(0, 7.0, 0) - side * out * 0.6)
		head.material_override = lamp_head
		add_child(head)
		if k % 2 == 0:
			var l := OmniLight3D.new()
			l.position = lp + Vector3(0, 6.2, 0) - side * out * 1.5
			l.light_color = Color(1.0, 0.72, 0.42)
			l.light_energy = 2.2
			l.omni_range = 16.0
			l.omni_attenuation = 1.2
			l.shadow_enabled = false
			add_child(l)
		# дома с огнями в окнах
		if k % 2 == 1:
			var h := 14.0 + (k * 7) % 28
			var w := 12.0 + (k % 3) * 4.0
			var bp := a + side * out * (ROAD_W / 2 + 14.0 + (k % 3) * 3.0)
			var bmesh := Util.box(Vector3(w, h, 10), Color.WHITE, bp + Vector3(0, h / 2, 0))
			var bm := ShaderMaterial.new()
			bm.shader = wsh
			bm.set_shader_parameter("seed", float(k) * 1.37)
			bm.set_shader_parameter("wall", Vector3(0.1 + (k % 3) * 0.03, 0.1, 0.14 + (k % 2) * 0.03))
			bmesh.material_override = bm
			bmesh.rotation.y = atan2(-dir.x, -dir.z)
			add_child(bmesh)
			# неоновая вывеска на каждом третьем доме
			if k % 3 == 1:
				var sign := Label3D.new()
				sign.text = signs[k % signs.size()]
				sign.font = UIStyle.font(900)
				sign.font_size = 160
				sign.pixel_size = 0.012
				sign.modulate = neon[k % neon.size()] * 2.2
				sign.outline_size = 0
				sign.position = bp + Vector3(0, minf(h - 2.0, 7.0), 0) - side * out * 5.1
				sign.rotation.y = atan2(-side.x * out, -side.z * out) + PI
				sign.double_sided = false
				add_child(sign)
		d += 16.0
		k += 1
	add_child(Util.label3d("пр. АЛЬ-ФАРАБИ", track.sample_baked(60.0) + Vector3(10, 6, 0), 140))


# ---------------------------------------------------------------- машины

func _spawn_cars() -> void:
	var specs := [
		{"name": "Тома", "ai": false, "color": Color(0.506, 0.847, 0.816), "speed": 0.0},
		{"name": "Ерлан", "ai": true, "color": Color(1.0, 0.85, 0.1), "speed": 28.5},
		{"name": "Болат", "ai": true, "color": Color(1.0, 0.9, 0.3), "speed": 29.7},
		{"name": "Серик", "ai": true, "color": Color(0.95, 0.75, 0.15), "speed": 30.7},
		{"name": "Дамир", "ai": true, "color": Color(1.0, 0.8, 0.2), "speed": 31.5},
		{"name": "Ахмед «Шумахер»", "ai": true, "color": Color(1.0, 0.65, 0.1), "speed": 32.8},
	]
	# Тома стартует последней — придётся обгонять всех
	var order := [1, 2, 3, 4, 5, 0]
	for slot in order.size():
		var i: int = order[slot]
		var s: Dictionary = specs[i]
		var car := Car.new()
		car.is_ai = s.ai
		car.driver_name = s.name
		car.body_color = s.color
		car.ai_speed = s.speed
		car.track = track
		car.track_length = track_len
		car.headlights = not s.ai
		var spec: Array = RIVAL_CARS.get(s.name, TAXI_BUDGET) if s.ai else PLAYER_CAR
		car.model_path = spec[0]
		car.model_length = spec[1]
		var col := -3.0 if slot % 2 == 0 else 3.0
		car.lane = col
		car.target_lane = col
		var offset := track_len - (6.0 + slot * 6.5)
		var grid := track.sample_baked(offset)
		var tangent := (track.sample_baked(offset + 1.0) - grid).normalized()
		var right := Vector3(-tangent.z, 0, tangent.x)
		car.position = grid + right * col + Vector3(0, 0.6, 0)
		car.rotation.y = atan2(-tangent.x, -tangent.z)
		add_child(car)
		cars.append(car)
		if not s.ai:
			player_car = car


func _spawn_traffic() -> void:
	## Мирный поток: медленные машины по своей полосе, их надо объезжать.
	var n := 5
	var colors := [Color(0.7, 0.7, 0.75), Color(0.3, 0.35, 0.5), Color(0.6, 0.2, 0.2), Color(0.9, 0.9, 0.85), Color(0.2, 0.2, 0.22)]
	for i in n:
		var car := Car.new()
		car.is_ai = true
		car.is_traffic = true
		car.driver_name = ""
		car.body_color = colors[i % colors.size()]
		car.ai_speed = randf_range(13.0, 18.0)
		car.track = track
		car.track_length = track_len
		var tspec: Array = TRAFFIC_CARS[i % TRAFFIC_CARS.size()]
		car.model_path = tspec[0]
		car.model_length = tspec[1]
		var off := track_len * (0.12 + float(i) / n * 0.85)
		var lane := -3.5 if i % 2 == 0 else 3.5
		car.lane = lane
		car.target_lane = lane
		var p := track.sample_baked(off)
		var p2 := track.sample_baked(fposmod(off + 2.0, track_len))
		var dir := (p2 - p).normalized()
		car.position = p + Vector3(-dir.z, 0, dir.x) * -lane + Vector3(0, 0.6, 0)
		car.rotation.y = atan2(-dir.x, -dir.z)
		add_child(car)
		traffic.append(car)


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	# место — крупно слева сверху
	_place_lbl = UIStyle.label("6/6", 86, UIStyle.CREAM, 900)
	_place_lbl.position = Vector2(30, 14)
	layer.add_child(_place_lbl)
	_lap_lbl = UIStyle.label("КРУГ 1/3", 26, UIStyle.TIFFANY)
	_lap_lbl.position = Vector2(36, 120)
	layer.add_child(_lap_lbl)
	_time_lbl = UIStyle.label("0.0", 22, UIStyle.CREAM, 700)
	_time_lbl.position = Vector2(36, 158)
	layer.add_child(_time_lbl)
	# спидометр и нитро — справа снизу
	_speed_lbl = UIStyle.label("0", 90, UIStyle.CREAM, 900)
	_speed_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_speed_lbl.offset_left = -330
	_speed_lbl.offset_top = -210
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_lbl.size = Vector2(240, 110)
	layer.add_child(_speed_lbl)
	var kmh := UIStyle.label("км/ч", 22, UIStyle.TIFFANY)
	kmh.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	kmh.offset_left = -84
	kmh.offset_top = -132
	layer.add_child(kmh)
	_nitro_bar = FancyBar.new()
	_nitro_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_nitro_bar.offset_left = -360
	_nitro_bar.offset_right = -40
	_nitro_bar.offset_top = -84
	_nitro_bar.offset_bottom = -58
	_nitro_bar.color_a = Color(0.25, 0.65, 1.0)
	_nitro_bar.color_b = Color(0.55, 0.95, 1.0)
	_nitro_bar.segments = 5
	layer.add_child(_nitro_bar)
	var nl := UIStyle.label("НИТРО  Shift", 16, Color(0.6, 0.9, 1.0))
	nl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nl.offset_left = -356
	nl.offset_top = -50
	layer.add_child(nl)
	_slip_lbl = UIStyle.label("СЛИПСТРИМ +НИТРО", 20, Color(0.6, 0.95, 1.0))
	_slip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_slip_lbl.offset_left = -360
	_slip_lbl.offset_top = -250
	_slip_lbl.visible = false
	layer.add_child(_slip_lbl)

	_lbl_big = UIStyle.label("", 120, UIStyle.CREAM, 900)
	_lbl_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_lbl_big)
	_lbl_msg = UIStyle.label("", 26, UIStyle.YELLOW, 700)
	_lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_msg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lbl_msg.offset_top = 120
	layer.add_child(_lbl_msg)
	var hint := UIStyle.label("W/S газ-тормоз   A/D руль   Space ручник (дрифт копит нитро)   Shift нитро   R на трассу   N след. трек   M радио   Esc пауза", 14, Color(1, 1, 1, 0.75), 500, "Rubik")
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 24
	hint.offset_top = -36
	layer.add_child(hint)
	_lbl_msg.text = "%s · %d круга" % [race_title, lap_count]

	var rpanel := PanelContainer.new()
	var sb := UIStyle.box(Color(0.06, 0.05, 0.12, 0.8), 16, UIStyle.INK, 3, 4)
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
	_radio_lbl = UIStyle.label("Радио включится на старте", 18, UIStyle.TIFFANY, 600, "Rubik")
	_radio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rpanel.add_child(_radio_lbl)

	# мини-карта трассы
	_map = _TrackMap.new()
	_map.race = self
	_map.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_map.offset_left = 24
	_map.offset_right = 284
	_map.offset_top = -330
	_map.offset_bottom = -60
	layer.add_child(_map)


class _TrackMap extends Control:
	const UIS = preload("res://scripts/ui/ui_style.gd")
	var race: Node
	var _pts := PackedVector2Array()
	var _rect := Rect2()

	func _process(_d: float) -> void:
		queue_redraw()

	func _to(p: Vector3) -> Vector2:
		var s := minf(size.x / _rect.size.x, size.y / _rect.size.y) * 0.9
		var c := size / 2.0
		return c + (Vector2(p.x, p.z) - _rect.get_center()) * s

	func _draw() -> void:
		if race == null or race.track == null:
			return
		if _pts.is_empty():
			var mn := Vector2(INF, INF)
			var mx := Vector2(-INF, -INF)
			var d := 0.0
			var raw := []
			while d < race.track_len:
				var p: Vector3 = race.track.sample_baked(d)
				raw.append(p)
				mn = mn.min(Vector2(p.x, p.z))
				mx = mx.max(Vector2(p.x, p.z))
				d += 4.0
			_rect = Rect2(mn, mx - mn)
			for p in raw:
				_pts.append(_to(p))
			_pts.append(_pts[0])
		draw_polyline(_pts, UIS.INK, 14.0, true)
		draw_polyline(_pts, Color(0.75, 0.75, 0.85), 7.0, true)
		draw_circle(_pts[0], 6, UIS.CREAM)
		for c in race.traffic:
			draw_circle(_to(c.global_position), 4, Color(0.6, 0.6, 0.65))
		for c in race.cars:
			if c == race.player_car:
				continue
			draw_circle(_to(c.global_position), 7, UIS.INK)
			draw_circle(_to(c.global_position), 5, UIS.YELLOW)
		if race.player_car:
			var pp := _to(race.player_car.global_position)
			draw_circle(pp, 10, UIS.INK)
			draw_circle(pp, 7.5, UIS.PINK)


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
				if not c.finished and c.progress >= lap_count * track_len:
					c.finished = true
					c.finish_time = _race_time
					_finish_order.append(c)
					if c == player_car:
						_on_player_finished()
			if Input.is_action_just_pressed("reset") and player_car:
				player_car._reset_to_track()

	_update_hud()


func _rubber_band() -> void:
	## Резинка: отставшие боты подтягиваются, ушедшие далеко вперёд — чуть сбавляют.
	## Бонус ограничен, чтобы нитро Томы давало шанс на обгон.
	for c in cars:
		if c.is_ai:
			var gap: float = c.progress - player_car.progress
			c.ai_bonus = clampf(-gap / 35.0, -3.0, 1.5)
	# перестроения ботов: объехать поток, а если Тома сзади вплотную — закрыть ей полосу
	var p_off := track.get_closest_offset(player_car.global_position)
	var p_lane := _lane_of(player_car, p_off)
	for c in cars:
		if not c.is_ai:
			continue
		var off := track.get_closest_offset(c.global_position)
		var want: float = c.target_lane
		for t in traffic:
			var dt := fposmod(track.get_closest_offset(t.global_position) - off, track_len)
			if dt < 22.0 and absf(t.lane - c.lane) < 2.5:
				want = -t.lane
		var behind := fposmod(off - p_off, track_len)
		if behind > 3.0 and behind < 14.0 and c.ai_speed >= 31.5:
			want = clampf(p_lane, -3.5, 3.5)        # блок
		c.target_lane = want
	# слипстрим: за спиной соперника копится нитро
	var slip := false
	for c in cars:
		if c == player_car:
			continue
		var ahead := fposmod(track.get_closest_offset(c.global_position) - p_off, track_len)
		if ahead > 2.0 and ahead < 13.0 and absf(_lane_of(c, ahead + p_off) - p_lane) < 2.0:
			slip = true
	if slip:
		player_car.nitro = minf(player_car.nitro + 14.0 * get_physics_process_delta_time(), 100.0)
	_slip_lbl.visible = slip


func _lane_of(car: Node3D, off: float) -> float:
	var p := track.sample_baked(fposmod(off, track_len))
	var p2 := track.sample_baked(fposmod(off + 1.0, track_len))
	var dir := (p2 - p).normalized()
	var right := Vector3(-dir.z, 0, dir.x) * -1.0
	return (car.global_position - p).dot(right)


func _position_of(car: Node) -> int:
	var sorted := cars.duplicate()
	sorted.sort_custom(func(a, b): return a.progress > b.progress)
	if car.finished:
		return _finish_order.find(car) + 1
	return sorted.find(car) + 1


func _update_hud() -> void:
	if player_car == null:
		return
	var lap := clampi(int(floor(player_car.progress / track_len)) + 1, 1, lap_count)
	var pos := _position_of(player_car)
	_place_lbl.text = "%d/%d" % [pos, cars.size()]
	_place_lbl.label_settings.font_color = UIStyle.YELLOW if pos == 1 else UIStyle.CREAM
	_lap_lbl.text = "КРУГ %d/%d" % [lap, lap_count]
	_time_lbl.text = "%d:%04.1f" % [int(_race_time) / 60, fmod(_race_time, 60.0)]
	_speed_lbl.text = str(int(absf(player_car.speed) * 3.6))
	_nitro_bar.value = player_car.nitro
	_nitro_bar.pulse = player_car.boosting


func _on_now_playing(text: String) -> void:
	if _radio_lbl:
		_radio_lbl.text = text


func _on_player_finished() -> void:
	_state = "done"
	var place := _finish_order.find(player_car) + 1
	Game.complete_level(race_id)
	if place == 1:
		_lbl_big.text = "ПОБЕДА!"
		if Game.add_golden("%s:0" % race_id):
			Game.add_bueno(20)
			Game.save_game()
			_lbl_msg.text = "+20 Bueno"
	else:
		_lbl_big.text = "%d МЕСТО" % place
		_lbl_msg.text = "Гонка пройдена"
	await get_tree().create_timer(0.85 if story else 4.0).timeout
	if story:
		await story.play(race_id + ".end")
		await story.fade(1.0, 0.55)
	_continue_after_race()


func _continue_after_race() -> void:
	Game.continue_campaign(race_id, story != null)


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
