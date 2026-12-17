extends "res://scripts/core/level_base.gd"
const AoeMarker = preload("res://scripts/objects/aoe_marker.gd")
## Игровые маршруты для локаций 3–4 и 6–14. Каждый вариант имеет собственную
## геометрию, цвет, препятствия и арену. Сюжетные сцены добавляются позже.

@export var route_id := "loans"

const ROUTES := {
	"loans": {"title": "Микрозаймы", "kind": "office", "boss": "Коллектор", "color": Color(0.95, 0.77, 0.31), "enemy": "менеджер", "reward": "tape"},
	"turan": {"title": "Turan University", "kind": "campus", "boss": "Сымбат", "color": Color(0.46, 0.72, 0.89), "enemy": "староста", "reward": "bolts"},
	"mall": {"title": "ТРЦ", "kind": "mall", "boss": "Консультантка", "color": Color(0.95, 0.51, 0.72), "enemy": "охранник", "reward": "tape"},
	"pc_club": {"title": "Компьютерный клуб", "kind": "pc", "boss": "Киберкотлета", "color": Color(0.49, 0.73, 0.82), "enemy": "геймер", "reward": "bolts"},
	"basketball": {"title": "Баскетбольная площадка", "kind": "court", "boss": "Аружан", "color": Color(0.94, 0.54, 0.27), "enemy": "букмекер", "reward": "seeds"},
	"casino": {"title": "Подпольное казино", "kind": "casino", "boss": "Однорукий бандит", "color": Color(0.73, 0.47, 0.81), "enemy": "охранник", "reward": "tape"},
	"karaoke": {"title": "Караоке-бар", "kind": "karaoke", "boss": "Бармен", "color": Color(0.89, 0.48, 0.63), "enemy": "гость", "reward": "seeds"},
	"concert": {"title": "Концерт", "kind": "concert", "boss": "Амина", "color": Color(0.39, 0.75, 0.77), "enemy": "охрана", "reward": "bolts"},
	"medeu": {"title": "Дорога в горы", "kind": "mountain", "boss": "Вака 10000", "color": Color(0.53, 0.76, 0.70), "enemy": "тень", "reward": "seeds"},
	"heaven": {"title": "Небеса", "kind": "heaven", "boss": "Архангел", "color": Color(0.95, 0.85, 0.53), "enemy": "ангел", "reward": "seeds"},
}

var _cfg: Dictionary
var _gate: StaticBody3D
var _boss: CharacterBody3D
var _boss_started := false
var _lecture_index := 0
var _lecture_time := 0.0
var _lecture_gate: StaticBody3D
const LECTURE_Z := [10.0, 29.0, 48.0]
var _call_cooldown := 2.5


func _ready() -> void:
	_cfg = ROUTES.get(route_id, ROUTES.loans)
	level_id = route_id
	level_title = _cfg.title
	environment_preset = "day"
	spawn_position = Vector3(0, 1.2, 3)
	spawn_yaw = PI
	super._ready()


func build() -> void:
	var accent: Color = _cfg.color
	var floor_mat := Util.make_mat(accent.darkened(0.53))
	var wall_mat := Util.make_mat(accent.lightened(0.16))
	var trim_mat := Util.make_mat(accent)
	# Три коротких разрыва пола дают маршрут с прыжками; боковые платформы
	# оставляют простой обход. Последний участок — закрываемая босс-арена.
	for segment in [[0.0, 17.0], [20.0, 36.0], [39.0, 55.0], [58.0, 96.0]]:
		var a: float = segment[0]
		var b: float = segment[1]
		add_box(Vector3(0, -0.45, (a + b) * 0.5), Vector3(18, 0.9, b - a), floor_mat)
	for z in [18.5, 37.5, 56.5]:
		add_box(Vector3(-5.2, 0.20, z), Vector3(3.2, 0.4, 3.5), trim_mat)
		add_box(Vector3(4.8, 0.55, z), Vector3(2.3, 1.1, 2.3), wall_mat)
		add_bueno(Vector3(-5.2, 1.0, z))
		add_bueno(Vector3(4.8, 1.7, z))
	for side in [-1, 1]:
		add_box(Vector3(side * 9.3, 2.3, 48), Vector3(0.6, 4.6, 96), wall_mat)
		for z in range(8, 92, 12):
			add_box(Vector3(side * 8.9, 0.12, z), Vector3(0.4, 0.24, 2.5), trim_mat)
	add_box(Vector3(0, 2.3, -0.3), Vector3(19, 4.6, 0.5), wall_mat)
	add_box(Vector3(0, 2.3, 96.3), Vector3(19, 4.6, 0.5), wall_mat)
	_build_theme(accent)
	for spec in [[-2.5, 1.5, 12], [3.5, 1.5, 31], [-3.0, 1.5, 49]]:
		var e = add_normis(Vector3(spec[0], spec[1], spec[2]), _cfg.enemy, accent.darkened(0.18), 1.0)
		e.chase_radius = 9.0
	for z in [6, 10, 24, 28, 43, 47, 61, 85]:
		add_bueno(Vector3(0, 0.8, z))
	add_bueno(Vector3(6, 1.0, 68), true)
	add_checkpoint(Vector3(0, 1.5, 58), Vector3(14, 3, 4))
	if route_id == "turan":
		_lecture_gate = add_box(Vector3(0, 2.25, 57), Vector3(17.5, 4.5, 0.5), wall_mat)
		for z in LECTURE_Z:
			add_box(Vector3(0, 0.04, z), Vector3(3.8, 0.08, 3.8), trim_mat)
	_gate = add_box(Vector3(0, 2.25, 76), Vector3(17.5, 4.5, 0.5), trim_mat)
	_build_boss(accent)
	add_trigger(Vector3(0, 1.5, 61), Vector3(16, 3, 3), _start_boss)
	add_trigger(Vector3(0, 1.5, 91), Vector3(16, 3, 5), _finish_route, false)
	add_objective(Vector3(0, 0, 70))
	map_rect = Rect2(-13, -2, 26, 100)
	map_height = 38.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if route_id == "loans" and _boss_started and is_instance_valid(_boss) and is_instance_valid(player):
		_call_cooldown -= delta
		if _call_cooldown <= 0.0 and _boss.global_position.distance_to(player.global_position) < 22.0:
			_call_cooldown = 4.8
			var ring := AoeMarker.new()
			ring.position = Vector3(player.global_position.x, 0.0, player.global_position.z)
			ring.radius = 2.3
			ring.delay = 1.25
			ring.damage = 12.0
			ring.color = Color(1.0, 0.78, 0.18)
			add_child(ring)
	if route_id != "turan" or _lecture_index >= LECTURE_Z.size() or not is_instance_valid(player):
		return
	var goal := Vector2(0.0, LECTURE_Z[_lecture_index])
	var here := Vector2(player.global_position.x, player.global_position.z)
	if here.distance_to(goal) > 1.9 or player.global_position.y > 2.0:
		_lecture_time = 0.0
		return
	_lecture_time += delta
	if _lecture_time >= 3.5:
		_lecture_time = 0.0
		_lecture_index += 1
		hud.show_message("Пара %d/3" % _lecture_index, 2.0)
		if _lecture_index == LECTURE_Z.size():
			_lecture_gate.queue_free()


func _build_theme(accent: Color) -> void:
	var k: String = _cfg.kind
	var dark := accent.darkened(0.5)
	var pale := accent.lightened(0.34)
	match k:
		"office", "campus":
			for z in [10, 29, 48]:
				for x in [-6.0, 5.5]:
					add_box(Vector3(x, 0.55, z), Vector3(2.5, 1.1, 1.15), dark)
					add_box(Vector3(x, 1.15, z), Vector3(2.8, 0.12, 1.5), pale)
					add_box(Vector3(x, 1.65, z - 0.3), Vector3(0.8, 0.75, 0.1), Color(0.12, 0.16, 0.22))
			if k == "campus":
				for z in [4, 25, 45, 65, 86]:
					for x in [-7.8, 7.8]: add_box(Vector3(x, 2.5, z), Vector3(0.65, 5.0, 0.65), pale)
		"mall":
			for z in [10, 26, 44, 62, 84]:
				for x in [-6.0, 6.0]:
					add_box(Vector3(x, 1.0, z), Vector3(3.0, 2.0, 2.0), pale)
					add_box(Vector3(x, 2.15, z), Vector3(3.4, 0.25, 2.4), accent)
		"pc":
			for z in [8, 25, 43, 60, 82]:
				for x in [-6.0, 6.0]:
					add_box(Vector3(x, 0.6, z), Vector3(2.5, 1.2, 1.0), dark)
					add_box(Vector3(x, 1.55, z), Vector3(1.55, 0.85, 0.10), Color(0.06, 0.2, 0.28))
		"court":
			for z in [13, 53, 82]:
				add_box(Vector3(0, 3.5, z), Vector3(0.14, 7, 0.14), dark)
				add_box(Vector3(0, 5.8, z + 0.6), Vector3(1.8, 1.15, 0.15), pale)
				add_box(Vector3(0, 4.9, z + 1.0), Vector3(0.9, 0.1, 0.9), accent)
		"casino", "karaoke", "concert":
			for z in [11, 30, 50, 83]:
				for x in [-6.0, 6.0]:
					add_box(Vector3(x, 0.48, z), Vector3(2.5, 0.96, 1.5), dark)
					add_box(Vector3(x, 1.05, z), Vector3(2.8, 0.12, 1.8), accent)
			add_box(Vector3(0, 0.45, 69), Vector3(8, 0.9, 7), dark)
		"mountain", "heaven":
			for z in [8, 25, 43, 60, 84]:
				for x in [-7.5, 7.5]:
					add_box(Vector3(x, 1.6, z), Vector3(1.4, 3.2, 1.4), pale)
					add_box(Vector3(x, 3.3, z), Vector3(2.0, 0.3, 2.0), accent)


func _build_boss(accent: Color) -> void:
	_boss = NormisScript.new()
	_boss.position = Vector3(0, 1.2, 68)
	_boss.label_text = _cfg.boss
	_boss.base_color = accent
	_boss.size = 1.15
	if route_id in ["loans", "turan", "basketball", "concert"]:
		_boss.rig_id = {"loans": "collector", "turan": "symbat", "basketball": "aruzhan", "concert": "amina"}[route_id]
	_boss.hp = 28.0
	_boss.max_hp = 28.0
	_boss.damage = 14.0
	_boss.speed_chase = 4.3
	_boss.chase_radius = 0.0
	_boss.drop_bueno = 8
	add_child(_boss)
	_boss.defeated.connect(_boss_defeated)
	_boss.hp_changed.connect(hud.set_boss_hp)


func _start_boss(_p: Node) -> void:
	if _boss_started or not is_instance_valid(_boss): return
	_boss_started = true
	_boss.chase_radius = 25.0
	hud.show_boss(_cfg.boss.to_upper(), _boss.max_hp, "ОПАСНЫЙ", 4)


func _boss_defeated() -> void:
	hud.hide_boss()
	_gate.queue_free()
	Game.add_bueno(10)
	add_item(_cfg.reward, Vector3(0, 0.6, 69))
	add_bueno(Vector3(0, 1.2, 69), true)


func _finish_route(_p: Node) -> void:
	if is_instance_valid(_gate) and not _gate.is_queued_for_deletion(): return
	complete_level()
