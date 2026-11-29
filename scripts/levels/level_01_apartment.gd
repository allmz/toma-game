extends "res://scripts/core/level_base.gd"
## Уровень 1 — Квартира. Обучение: бег, прыжки, двойной прыжок, гринд по карнизу, удары по тараканам.
## Сюжет уровня: Тома идёт к выходу → дверь заперта, ключи у кровати → берёт ключи → просыпается
## босс «Кровать» → победа → дверь открыта → выход.
##
## План квартиры (вид сверху, -Z — «север»):
##   Спальня x -10..10, z -10..10  |  Коридор x 10..30, z -3..3  |  Ванная x 14..24, z -13..-3
##   Кухня x 14..30, z 3..19       |  Входная дверь на x = 30 в конце коридора

const Shower = preload("res://scripts/objects/shower.gd")
const BossBed = preload("res://scripts/enemies/boss_bed.gd")

const WALL := Color(0.93, 0.86, 0.78)
const T := "res://assets/textures/"
const WALL_H := 7.0
const CARPET := Color(0.85, 0.6, 0.75)
const WOOD := Color(0.72, 0.5, 0.32)
const TILE := Color(0.55, 0.78, 0.9)
const KITCHEN := Color(0.95, 0.92, 0.8)
const FURN := Color(0.62, 0.42, 0.28)
const WHITE := Color(0.95, 0.95, 0.95)

var boss: StaticBody3D
var _door: StaticBody3D
var _keys: Node3D
var _has_keys := false
var _keys_revealed := false


func _init() -> void:
	level_id = "apartment"
	level_title = "1. Квартира"
	environment_preset = "indoor"
	spawn_position = Vector3(0, 1.2, 3)
	spawn_yaw = 0.0


func build() -> void:
	_build_shell()
	_build_bedroom()
	_build_corridor()
	_build_bathroom()
	_build_kitchen()


func after_spawn() -> void:
	player.ult_passive = 3.0
	hud.show_message("Тома проснулась. Пора в рехаб! Найди выход (дверь в конце коридора)", 5.0)


# ---------------------------------------------------------------- стены и полы

func _wall_x(z: float, x0: float, x1: float, gaps: Array = []) -> void:
	## стена вдоль X на линии z, с проёмами gaps = [[x_from, x_to], ...]
	var cuts: Array = [x0]
	for g in gaps:
		cuts.append(g[0])
		cuts.append(g[1])
	cuts.append(x1)
	for i in range(0, cuts.size(), 2):
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a > 0.05:
			add_box(Vector3((a + b) / 2, WALL_H / 2, z), Vector3(b - a, WALL_H, 0.4), _wall_mat())
	for g in gaps:   # перемычка над проёмом
		add_box(Vector3((g[0] + g[1]) / 2.0, WALL_H - 1.0, z), Vector3(g[1] - g[0], 2.0, 0.4), _wall_mat())


func _wall_z(x: float, z0: float, z1: float, gaps: Array = []) -> void:
	var cuts: Array = [z0]
	for g in gaps:
		cuts.append(g[0])
		cuts.append(g[1])
	cuts.append(z1)
	for i in range(0, cuts.size(), 2):
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a > 0.05:
			add_box(Vector3(x, WALL_H / 2, (a + b) / 2), Vector3(0.4, WALL_H, b - a), _wall_mat())
	for g in gaps:
		add_box(Vector3(x, WALL_H - 1.0, (g[0] + g[1]) / 2.0), Vector3(0.4, 2.0, g[1] - g[0]), _wall_mat())


func _wall_mat() -> Material:
	return tex_mat(T + "wallpaper.png", 3.0, Color.WHITE, 0.9)


func _build_shell() -> void:
	# полы
	add_box(Vector3(0, -0.25, 0), Vector3(20, 0.5, 20), tex_mat(T + "carpet_pink.png", 4.0, Color.WHITE, 1.0))
	add_box(Vector3(20, -0.25, 0), Vector3(20, 0.5, 6), tex_mat(T + "wood_floor.png", 4.0, Color.WHITE, 0.5))
	add_box(Vector3(19, -0.25, -8), Vector3(10, 0.5, 10), tex_mat(T + "tiles_blue.png", 3.0, Color.WHITE, 0.3))
	add_box(Vector3(22, -0.25, 11), Vector3(16, 0.5, 16), tex_mat(T + "kitchen_checker.png", 4.0, Color.WHITE, 0.4))
	add_box(Vector3(36, -0.25, 0), Vector3(12, 0.5, 10), tex_mat(T + "concrete.png", 4.0))   # лестничная площадка

	# спальня
	_wall_x(-10, -10, 10)
	_wall_x(10, -10, 10)
	_wall_z(-10, -10, 10)
	_wall_z(10, -10, 10, [[-2.5, 2.5]])
	# коридор
	_wall_x(-3, 10, 30, [[16, 20]])
	_wall_x(3, 10, 30, [[19, 23]])
	# ванная
	_wall_z(14, -13, -3)
	_wall_z(24, -13, -3)
	_wall_x(-13, 14, 24)
	# кухня
	_wall_z(14, 3, 19)
	_wall_z(30, 3, 19)
	_wall_x(19, 14, 30)
	# торец коридора — проём под входную дверь
	_wall_z(30, -3, 3, [[-1.5, 1.5]])
	# площадка за дверью
	_wall_x(-5, 30, 42)
	_wall_x(5, 30, 42)
	_wall_z(42, -5, 5)

	_door = add_prop("apartment/front_door", Vector3(30, 0, 0), Vector3(0.3, 5, 3))
	add_sign(Vector3(29.5, 5.6, 0), "ВЫХОД", 64)
	add_trigger(Vector3(28.6, 1.5, 0), Vector3(2, 3, 3), _on_door_touch, false)
	add_trigger(Vector3(38, 1.5, 0), Vector3(4, 3, 8), func(_p: Node) -> void: complete_level("КВАРТИРА ПРОЙДЕНА!"))

	for spec in [[Vector3(0, 5.2, 2), Color(1, 0.85, 0.7), 3.5, 20.0], [Vector3(20, 5.2, 0), Color(1, 0.9, 0.75), 2.0, 12.0],
			[Vector3(19, 5.2, -8), Color(0.85, 0.92, 1.0), 2.8, 13.0], [Vector3(22, 5.2, 11), Color(1, 0.95, 0.85), 3.2, 18.0]]:
		add_light(spec[0], spec[1], spec[2], spec[3], true)
		add_prop("apartment/ceiling_lamp", spec[0] + Vector3(0, 0.3, 0), Vector3.ONE, 0.0, false)
	add_light(Vector3(36, 6, 0), Color(0.8, 1.0, 0.8), 2.0, 10.0)


# ---------------------------------------------------------------- спальня + босс

func _build_bedroom() -> void:
	boss = BossBed.new()
	boss.position = Vector3(0, 0, -6)
	add_child(boss)
	boss.said.connect(hud.show_message)
	boss.hp_changed.connect(hud.set_boss_hp)
	boss.defeated.connect(_on_boss_defeated)

	# тумбочка у кровати (тут потом появятся ключи)
	add_prop("apartment/nightstand", Vector3(3.4, 0, -8.5), Vector3(1.2, 1.0, 1.0))

	# шкаф + путь наверх: стол → полка → шкаф (золотой Bueno)
	add_prop("apartment/desk", Vector3(-6.5, 0, -8.6), Vector3(3.0, 1.0, 1.6))
	add_prop("apartment/shelf", Vector3(-9.1, 2.45, -5.5), Vector3(1.4, 0.3, 2.4))
	add_prop("apartment/wardrobe", Vector3(-8.9, 0, 1.5), Vector3(1.8, 4.5, 3.0))
	add_prop("apartment/rug", Vector3(0, 0, 4.5), Vector3(8, 0.05, 5), 0.0, false)
	add_prop("apartment/plant", Vector3(8.5, 0, 8.5), Vector3(1, 2.2, 1))
	add_prop("apartment/plant", Vector3(-8.5, 0, 8.5), Vector3(1, 2.2, 1))
	add_bueno(Vector3(-6.5, 1.7, -8.6))
	add_bueno(Vector3(-9.1, 3.4, -5.5))
	add_bueno(Vector3(-8.9, 5.3, 1.5), true)

	# телефон на полу, ковёр-бонусы
	add_bueno_line(Vector3(-3, 0.6, 6), Vector3(5, 0.6, 6), 5)
	add_sign(Vector3(-8.9, 6.2, 1.5), "двойной прыжок: Space в воздухе", 40)

	# окно (декор)
	add_prop("apartment/window", Vector3(3, 2.0, 9.75), Vector3(6, 3, 0.2), 180.0, false)


func _on_door_touch(_p: Node) -> void:
	if boss.state == BossBed.State.DEAD:
		return
	if _has_keys:
		return
	if not _keys_revealed:
		_keys_revealed = true
		hud.show_message("Дверь закрыта. Где ключи?.. Наверное, на тумбочке у кровати", 4.0)
		_spawn_keys()
	else:
		hud.show_message("Ключи на тумбочке у кровати", 2.5)


func _spawn_keys() -> void:
	_keys = Node3D.new()
	_keys.position = Vector3(3.4, 1.4, -8.5)
	_keys.add_child(Util.box(Vector3(0.4, 0.08, 0.15), Color(1, 0.85, 0.2)))
	_keys.add_child(Util.label3d("КЛЮЧИ", Vector3(0, 0.6, 0), 48))
	add_child(_keys)
	add_trigger(_keys.position, Vector3(2.2, 2.0, 2.2), _on_keys_taken)


func _on_keys_taken(_p: Node) -> void:
	_has_keys = true
	_keys.queue_free()
	Game.give_item("Ключи от квартиры")
	player.set_checkpoint(Vector3(0, 1.2, 6))
	hud.show_boss("КРОВАТЬ", BossBed.MAX_HP)
	boss.wake_up()


func _on_boss_defeated() -> void:
	hud.hide_boss()
	Game.add_bueno(10)
	_door.queue_free()
	await get_tree().create_timer(2.5).timeout
	hud.show_message("Дверь открыта! Беги к выходу в конце коридора", 4.0)


# ---------------------------------------------------------------- коридор

func _build_corridor() -> void:
	add_prop("apartment/shoe_rack", Vector3(11.5, 0, -2.2), Vector3(2.0, 1.0, 1.2))
	add_rail([Vector3(12, 2.0, -2.5), Vector3(20, 2.6, -2.5), Vector3(28, 2.0, -2.5)],
			Color(0.85, 0.75, 0.4), 0.12, false)                                    # карниз-рельса
	add_sign(Vector3(12, 4.0, -2.2), "КАРНИЗ: запрыгни и скользи", 40)
	add_bueno_line(Vector3(13, 3.3, -2.5), Vector3(27, 3.3, -2.5), 8)
	add_checkpoint(Vector3(12, 1.5, 0), Vector3(2, 3, 5))


# ---------------------------------------------------------------- ванная

func _build_bathroom() -> void:
	var shower := Shower.new()
	shower.reason = "отключили горячую воду"
	shower.position = Vector3(22.6, 0, -11.6)
	shower.rotation_degrees = Vector3(0, 180, 0)
	add_child(shower)

	add_prop("apartment/bathtub", Vector3(16.4, 0, -10.5), Vector3(4.0, 1.2, 2.0))
	add_bueno_line(Vector3(15, 1.6, -10.5), Vector3(17.8, 1.6, -10.5), 3)
	add_prop("apartment/washing_machine", Vector3(19.5, 0, -12.3), Vector3(1.4, 1.0, 1.0))
	add_prop("apartment/sink", Vector3(22.8, 0, -5.2), Vector3(1.4, 2.0, 1.0), 180.0)
	add_prop("apartment/bath_shelf", Vector3(23.4, 2.45, -8.0), Vector3(0.8, 0.3, 1.6))
	add_prop("apartment/bath_cabinet", Vector3(23.4, 3.8, -10.5), Vector3(0.9, 1.6, 1.6))
	add_bueno(Vector3(23.4, 6.0, -10.5), true)
	add_normis(Vector3(18, 0.6, -6), "таракан", Color(0.35, 0.2, 0.1), 0.4)


# ---------------------------------------------------------------- кухня

func _build_kitchen() -> void:
	add_prop("apartment/kitchen_table", Vector3(22, 0, 12), Vector3(5, 1.1, 3))
	add_prop("apartment/chair", Vector3(19, 0, 12), Vector3(1, 0.7, 1), 90.0)
	add_prop("apartment/chair", Vector3(25, 0, 12), Vector3(1, 0.7, 1), -90.0)
	add_prop("apartment/counter", Vector3(29.1, 0, 11), Vector3(1.4, 1.1, 10))
	add_prop("apartment/upper_cabinet", Vector3(29.4, 3.05, 8), Vector3(0.8, 0.3, 4))
	add_prop("apartment/fridge", Vector3(29.0, 0, 17.4), Vector3(1.6, 4.5, 2.0))
	add_prop("apartment/plant", Vector3(15, 0, 18), Vector3(1, 2.2, 1))
	add_bueno(Vector3(29.0, 5.3, 17.4), true)
	add_bueno_line(Vector3(20, 1.7, 12), Vector3(24, 1.7, 12), 4)
	add_bueno(Vector3(29.4, 4.0, 8))
	for p in [Vector3(18, 0.6, 7), Vector3(24, 0.6, 16), Vector3(20, 0.6, 16)]:
		add_normis(p, "таракан", Color(0.35, 0.2, 0.1), 0.4)
	add_sign(Vector3(22, 4, 10.5), "ТАРАКАНЫ! Бей: F / ЛКМ", 44)
