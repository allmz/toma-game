extends Node3D
## Базовый класс уровня: окружение, Тома, HUD, пауза и хелперы для сборки уровня из плейсхолдеров.
## Уровень наследует этот скрипт и переопределяет build().

const Barks = preload("res://scripts/audio/barks.gd")
const StageAudio = preload("res://scripts/audio/stage_audio.gd")
const Campaign = preload("res://scripts/story/campaign.gd")
const Util = preload("res://scripts/core/util.gd")
const Life = preload("res://scripts/core/life_kit.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const NormisScript = preload("res://scripts/enemies/normis.gd")
const Collectible = preload("res://scripts/objects/collectible.gd")
const TriggerZone = preload("res://scripts/objects/trigger_zone.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const PauseScript = preload("res://scripts/ui/pause_menu.gd")
const ItemPickupScript = preload("res://scripts/objects/item_pickup.gd")
const AttackWarning = preload("res://scripts/objects/aoe_marker.gd")

var level_id := "test"
var level_title := "Тестовая локация"
var environment_preset := "day"     # day | sunset | indoor | night
var spawn_position := Vector3(0, 1.2, 0)
var spawn_yaw := 0.0

var player: CharacterBody3D
var map_rect := Rect2()          # область для мини-карты (x, z); пусто — мини-карты нет
var map_height := 60.0           # высота камеры снимка карты (в помещениях — ниже потолка)
var hud: CanvasLayer
var completed := false
var story: CanvasLayer
var stage_audio: Node
var barks: Node

# Model, voice clip, health, melee damage.
const STREET_ENEMIES := {
	"apartment": ["repair_worker", "mob_stay", 8.0, 12.0],
	"yard": ["courtyard_local", "mob_stay", 9.0, 14.0],
	"loans": ["loan_clerk", "mob_loan", 9.0, 14.0],
	"turan": ["campus_student", "mob_class", 10.0, 14.0],
	"mall": ["mall_guard", "mob_sale", 11.0, 15.0],
	"pc_club": ["club_player", "mob_game", 10.0, 15.0],
	"basketball": ["court_referee", "mob_bet", 11.0, 16.0],
	"casino": ["casino_host", "mob_slots", 12.0, 16.0],
	"karaoke": ["karaoke_guest", "mob_drink", 11.0, 16.0],
	"concert": ["stage_crew", "mob_stage", 12.0, 16.0],
	"medeu": ["mountain_shade", "mob_stay", 12.0, 17.0],
	"heaven": ["sky_sentinel", "mob_sky", 13.0, 17.0],
}

var _movers: Array = []
var _time := 0.0
var _golden_index := 0
var _mat_cache := {}
var _instances := {}     # "путь|клетка" → [путь, [Transform3D…]] — см. add_instanced()


func _ready() -> void:
	Game.current_level = level_id
	_setup_environment()
	hud = HudScript.new()
	add_child(hud)
	stage_audio = StageAudio.new()
	add_child(stage_audio)
	stage_audio.start(level_id)
	hud.boss_started.connect(stage_audio.start_combat)
	hud.boss_ended.connect(stage_audio.stop_combat)
	add_child(PauseScript.new())
	barks = Barks.new()
	add_child(barks)
	build()
	_flush_instances()
	_optimize_meshes()
	_spawn_player()
	_warmup_attack_warning()
	hud.player = player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_big(level_title, 2.0)
	after_spawn()
	if Campaign.enabled():
		story = Campaign.new()
		add_child(story)
		play_opening.call_deferred()


## Переопредели: собрать геометрию уровня.
func build() -> void:
	pass


## Переопредели при необходимости: вызывается после появления Томы.
func after_spawn() -> void:
	pass


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = spawn_position
	add_child(player)
	player.cam_yaw = spawn_yaw
	player.message.connect(hud.show_message)


func _warmup_attack_warning() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Draw the transparent warning during the title card so its first visible use
	# in combat can reuse the same shader pipeline.
	var marker := AttackWarning.new()
	marker.warmup_only = true
	marker.color = Color(1, 1, 1, 0)
	marker.radius = 0.25
	var ahead := Basis(Vector3.UP, spawn_yaw) * Vector3.FORWARD
	marker.position = spawn_position + ahead * 1.8 - Vector3.UP * 0.75
	add_child(marker)


func complete_level(text := "УРОВЕНЬ ПРОЙДЕН!") -> void:
	if completed:
		return
	completed = true
	player.stop_dance()
	player.controls_enabled = false
	barks.stop()
	if story:
		await play_ending()
		Game.complete_level(level_id)
		if level_id not in ["medeu", "heaven"]:
			await story.fade(1.0, 0.55)
		Game.continue_campaign(level_id, true)
		return
	Game.complete_level(level_id)
	hud.show_big(text, 3.0)
	await get_tree().create_timer(3.0, false).timeout
	Game.continue_campaign(level_id, false)


func play_opening() -> void:
	await story.play(level_id + ".open")


func play_ending() -> void:
	await story.play(level_id + ".end")


# ================================================================ окружение

var _env: Environment
var _sun: DirectionalLight3D
var _indoor := false
var _base_ambient := 0.7


## Настройки окружения под выбранное качество (Game.quality, F9 переключает на лету).
func apply_quality() -> void:
	if _env == null:
		return
	var q := Game.quality
	var env := _env
	var indoor := _indoor
	env.ssao_enabled = q >= 1
	env.glow_enabled = q >= 1
	env.ssil_enabled = false
	env.sdfgi_enabled = q >= 2
	env.volumetric_fog_enabled = q >= 2
	if q >= 2:
		env.sdfgi_use_occlusion = true
		env.sdfgi_min_cell_size = 0.08 if indoor else 0.2
		env.sdfgi_cascades = 4 if indoor else 6
		env.sdfgi_energy = 1.7 if indoor else 1.0
		env.sdfgi_bounce_feedback = 0.6
		env.volumetric_fog_density = 0.012 if indoor else 0.003
		env.volumetric_fog_albedo = Color(1, 0.98, 0.95)
		env.volumetric_fog_gi_inject = 0.6
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_length = 40.0
		env.ambient_light_energy = _base_ambient
	else:
		# без глобального освещения комнаты темнеют — компенсируем мягким светом неба
		env.ambient_light_energy = _base_ambient * (2.1 if indoor else 1.5)
	if _sun:
		_sun.directional_shadow_max_distance = [30.0, 45.0, 60.0][q]
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		_sun.shadow_blur = 1.0 if q < 2 else 1.5
	for n in find_children("*", "MultiMeshInstance3D", true, false):
		if n.has_meta("small_decor"):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# у ламп тени только на «высоком»
	for l in find_children("*", "OmniLight3D", true, false):
		if l.has_meta("wants_shadow"):
			(l as OmniLight3D).shadow_enabled = q >= 2 and bool(l.get_meta("wants_shadow"))
	for l in find_children("*", "SpotLight3D", true, false):
		if l.has_meta("wants_shadow"):
			(l as SpotLight3D).shadow_enabled = q >= 2 and bool(l.get_meta("wants_shadow"))


## Мелочь дальше N метров не рисуем, у совсем мелкой — без теней. Сильно снижает число объектов.
func _optimize_meshes() -> void:
	var far := 70.0 if environment_preset != "indoor" else 30.0
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.top_level:
			continue
		if mi.get_parent() is Skeleton3D or _under_character(mi):
			continue
		var aabb := mi.get_aabb()
		var sz := (aabb.size * mi.global_basis.get_scale()).abs()
		var biggest := maxf(sz.x, maxf(sz.y, sz.z))
		if biggest < 0.35:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = far * 0.45
		elif biggest < 1.5:
			mi.visibility_range_end = far * 0.7
		elif biggest < 4.0:
			mi.visibility_range_end = far
		else:
			continue
		mi.visibility_range_end_margin = 3.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


func _under_character(n: Node) -> bool:
	var p := n.get_parent()
	while p and p != self:
		if p is CharacterBody3D or p is Area3D:
			return true
		p = p.get_parent()
	return false


func _setup_environment() -> void:
	## Освещение: всегда яркий ясный день (ночь — только в гонках, там своё окружение).
	## indoor — солнце светит в окна, остальное делает глобальное освещение (SDFGI) и туман-лучи.
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/core/day_sky.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.6
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.directional_shadow_max_distance = 60.0
	var indoor := environment_preset == "indoor"
	if indoor:
		sun.rotation_degrees = Vector3(-32, -55, 0)   # низкое солнце — длинные пятна света от окон
		sun.light_energy = 3.6
		env.ambient_light_energy = 0.55
		# в комнатах фон — тёплый, а не синее небо (иначе розовые обои уходят в бирюзу)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1.0, 0.93, 0.86)
		sun.light_volumetric_fog_energy = 2.5
	else:
		# тёплое солнце + голубоватые тени от неба — сочно, «по-летнему»
		sun.rotation_degrees = Vector3(-48, -35, 0)
		sun.light_energy = 1.9
		sun.light_color = Color(1.0, 0.92, 0.8)
		env.ambient_light_energy = 0.7
		sun.light_volumetric_fog_energy = 0.6

	# тонемаппинг: AgX (Godot 4.4+) — мягкие светлые, сочные цвета
	env.tonemap_mode = 4 if Engine.get_version_info().minor >= 4 else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.3 if indoor else 1.05
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18 if indoor else 1.3
	env.adjustment_contrast = 1.06 if indoor else 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	_env = env
	_sun = sun
	_indoor = indoor
	_base_ambient = env.ambient_light_energy
	apply_quality()
	if not indoor:
		env.fog_enabled = true
		env.fog_light_color = Color(0.7, 0.84, 1.0)
		env.fog_density = 0.0014
		env.fog_aerial_perspective = 0.7
		env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(sun)


# ================================================================ хелперы сборки

## color — Color или готовый Material (например, из tex_mat()).
func add_box(pos: Vector3, size: Vector3, color, rot_deg := Vector3.ZERO, parent: Node = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	if color is Material:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = color
		mi.mesh = bm
		body.add_child(mi)
	else:
		body.add_child(Util.box(size, color))
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	(parent if parent else self).add_child(body)
	return body


## Материал с бесшовной текстурой в мировых координатах (подходит для любых коробок без UV).
func tex_mat(png: String, tile_m := 2.0, tint := Color.WHITE, rough := 0.8) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [png, tile_m, tint]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(png)
	var nrm := png.replace("_albedo.png", "_normal.png")
	if nrm != png and ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm)
		m.normal_scale = 0.8
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile_m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


## 3D-модель из assets/models/... с коробкой-коллизией. pos — точка на полу (низ модели),
## size — габариты (по ним коллизия), rot_y — поворот в градусах.
func add_prop(model: String, pos: Vector3, size: Vector3, rot_y := 0.0, collide := true) -> Node3D:
	var path := model if model.begins_with("res://") else "res://assets/models/%s.glb" % model
	var root: Node3D
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		var rotated := size
		if absf(fmod(rot_y, 180.0)) > 45.0:
			rotated = Vector3(size.z, size.y, size.x)
		sh.size = rotated
		cs.shape = sh
		cs.position = Vector3(0, size.y / 2.0, 0)
		body.add_child(cs)
		root = body
	else:
		root = Node3D.new()
	root.position = pos
	add_child(root)
	var scene: PackedScene = load(path)
	if scene:
		var inst := scene.instantiate()
		inst.rotation_degrees.y = rot_y
		root.add_child(inst)
	return root


## Много одинаковых моделей без коллизии (окна, балконы, кондиционеры): копим, а после build()
## собираем в MultiMesh — одна отрисовка на материал на клетку 80×80 м вместо сотен узлов.
## Тени от этой мелочи — только на «высоком» качестве.
func add_instanced(model: String, pos: Vector3, rot_y := 0.0) -> void:
	var path := model if model.begins_with("res://") else "res://assets/models/%s.glb" % model
	var key := "%s|%d|%d" % [path, floori(pos.x / 80.0), floori(pos.z / 80.0)]
	if not _instances.has(key):
		_instances[key] = [path, []]
	_instances[key][1].append(Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)), pos))


func _flush_instances() -> void:
	var parts_cache := {}
	for key in _instances:
		var path: String = _instances[key][0]
		var xforms: Array = _instances[key][1]
		if not parts_cache.has(path):
			parts_cache[path] = _mesh_parts(path)
		for part in parts_cache[path]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xforms.size()
			for i in xforms.size():
				mm.set_instance_transform(i, (xforms[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.set_meta("small_decor", true)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Game.quality >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	_instances.clear()


func _mesh_parts(path: String) -> Array:
	var parts := []
	var scene: PackedScene = load(path)
	if scene == null:
		return parts
	var inst := scene.instantiate()
	_collect_parts(inst, Transform3D.IDENTITY, parts)
	inst.free()
	return parts


func _collect_parts(n: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append([(n as MeshInstance3D).mesh, t])
	for c in n.get_children():
		_collect_parts(c, t, out)


func add_deco(mesh: Node3D, pos: Vector3, rot_deg := Vector3.ZERO) -> Node3D:
	mesh.position = pos
	mesh.rotation_degrees = rot_deg
	add_child(mesh)
	return mesh


func add_sign(pos: Vector3, text: String, size := 72) -> Label3D:
	var l := Util.label3d(text, pos, size)
	add_child(l)
	return l


func add_light(pos: Vector3, color := Color(1, 0.85, 0.65), energy := 2.0, rng := 12.0, shadows := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.set_meta("wants_shadow", shadows)
	l.shadow_enabled = shadows and Game.quality >= 2
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)
	return l


func add_bueno(pos: Vector3, golden := false) -> Node:
	var c := Collectible.new()
	c.golden = golden
	c.position = pos
	if golden:
		c.key = "%s:%d" % [level_id, _golden_index]
		_golden_index += 1
		if Game.has_golden(c.key):
			c.free()
			return null
	add_child(c)
	return c


func add_bueno_line(a: Vector3, b: Vector3, count: int) -> void:
	for i in count:
		add_bueno(a.lerp(b, float(i) / maxf(count - 1, 1)))


func add_normis(pos: Vector3, label := "нормис", color := Color(0.85, 0.32, 0.3), size := 1.0, variant := "") -> Node:
	var e := NormisScript.new()
	e.position = pos
	e.label_text = label
	e.base_color = color
	e.size = size
	if size >= 0.7:
		e.drops = {"seeds": 0.35, "nails": 0.25, "bolts": 0.15}
		var style: Array = STREET_ENEMIES.get(level_id, STREET_ENEMIES.yard)
		var model_id: String = style[0] if variant.is_empty() else variant
		e.visual_scene = load("res://assets/models/enemies/%s.glb" % model_id)
		e.bark_line = style[1]
		e.bark_mixer = barks
		e.hp = style[2]
		e.damage = style[3]
	else:
		e.hp = 1
		e.damage = 5.0
		e.chase_radius = 4.0
		e.speed_chase = 2.8
		e.drop_bueno = 1
		e.speed_chase = 5.0
	add_child(e)
	return e


## Предмет для инвентаря (материалы для крафта и т.п.).
func add_item(id: String, pos: Vector3, count := 1) -> Node:
	var it := ItemPickupScript.new()
	it.item_id = id
	it.count = count
	it.position = pos
	add_child(it)
	return it


## Цель на мини-карте (зелёный флажок). Удаляй, когда цель выполнена.
func add_objective(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.add_to_group("map_objective")
	add_child(n)
	return n


func add_trigger(pos: Vector3, size: Vector3, callback: Callable, once := true) -> Area3D:
	var t := TriggerZone.new()
	t.position = pos
	t.size = size
	t.once = once
	t.callback = callback
	add_child(t)
	return t


func add_checkpoint(pos: Vector3, size := Vector3(4, 4, 4)) -> void:
	var p := pos
	add_trigger(pos, size, func(pl: Node) -> void:
		pl.set_checkpoint(p + Vector3(0, 0.5, 0))
		hud.show_message("Чекпоинт"))


func add_mover(a: Vector3, b: Vector3, size: Vector3, color: Color, speed: float) -> AnimatableBody3D:
	var mp := AnimatableBody3D.new()
	mp.sync_to_physics = true
	mp.position = a
	mp.add_child(Util.box(size, color))
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	mp.add_child(cs)
	add_child(mp)
	_movers.append({"node": mp, "a": a, "b": b, "speed": speed})
	return mp


func add_crate(pos: Vector3, size := 1.0, color := Color(0.75, 0.55, 0.3)) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = size
	rb.position = pos
	rb.add_child(Util.box(Vector3.ONE * size, color))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3.ONE * size
	cs.shape = sh
	rb.add_child(cs)
	add_child(rb)
	return rb


func add_rail(points: Array, color := Color(0.92, 0.92, 1.0), thickness := 0.14, posts := true) -> Path3D:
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

	var rail_mat := Util.make_mat(color, false)
	rail_mat.metallic = 0.6
	rail_mat.roughness = 0.35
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
		bm.size = Vector3(thickness, thickness, a.distance_to(b) + 0.03)
		bm.material = rail_mat
		seg.mesh = bm
		path.add_child(seg)
		if a.distance_to(b) > 0.01:
			seg.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
		since_post += step
		if posts and since_post >= 3.0 and a.y > 0.4:
			since_post = 0.0
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.12, a.y - 0.1, 0.12)
			pm.material = post_mat
			post.mesh = pm
			post.position = Vector3(a.x, (a.y - 0.1) * 0.5, a.z)
			path.add_child(post)
		d += step
	return path


func _physics_process(delta: float) -> void:
	_time += delta
	for m in _movers:
		var t := (sin(_time * m.speed * TAU) + 1.0) * 0.5
		(m.node as AnimatableBody3D).position = (m.a as Vector3).lerp(m.b, t)
