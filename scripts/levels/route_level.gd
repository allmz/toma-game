extends "res://scripts/core/level_base.gd"
const RehabRoom = preload("res://scripts/story/rehab_room.gd")
const ALMAZ_GOD = preload("res://assets/models/routes/almaz_god.glb")
const WAKA = preload("res://assets/models/items/vaka.glb")
const AoeMarker = preload("res://scripts/objects/aoe_marker.gd")
const RouteDressing = preload("res://scripts/levels/route_dressing.gd")
const ARENA_MODELS := {
	"mall": preload("res://assets/models/enemies/consultant.glb"),
	"pc_club": preload("res://assets/models/enemies/cyber_champion.glb"),
	"casino": preload("res://assets/models/routes/slot.glb"),
	"karaoke": preload("res://assets/models/enemies/bartender.glb"),
	"medeu": WAKA,
	"heaven": preload("res://assets/models/enemies/sky_archangel.glb"),
}
const ARENA_VOICES := {"turan": "symbat", "basketball": "aruzhan", "concert": "amina"}
const DEPARTURES := {
	"loans": ["ВЫХОД К ТУРАНУ", Color(0.40, 0.72, 0.95)],
	"turan": ["ПАРКОВКА", Color(0.35, 0.85, 0.78)],
	"mall": ["ПРОХОД К КОМПЬЮТЕРНОМУ КЛУБУ", Color(0.32, 0.81, 0.88)],
	"pc_club": ["ВЫХОД К ПЛОЩАДКЕ", Color(1.0, 0.63, 0.34)],
	"basketball": ["ПОДПОЛЬНОЕ КАЗИНО", Color(0.87, 0.49, 0.88)],
	"casino": ["ВЫЕЗД НА КОК-ТОБЕ", Color(0.97, 0.74, 0.38)],
	"karaoke": ["ПРОХОД НА КОНЦЕРТ", Color(0.45, 0.87, 0.86)],
	"concert": ["ВЫЕЗД НА МЕДЕУ", Color(0.62, 0.84, 0.75)],
}
## Игровые маршруты для локаций 3–4 и 6–14. Каждый вариант имеет собственную
## геометрию, цвет, препятствия, арену и сюжет.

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

const PROP_SIZES := {
	"office": Vector3(2.35, 1.08, 1.0),
	"lecture": Vector3(2.65, 0.98, 1.35),
	"mall": Vector3(2.4, 1.85, 1.17),
	"pc": Vector3(2.2, 1.42, 0.91),
	"court": Vector3(0.42, 3.48, 0.42),
	"slot": Vector3(1.48, 2.08, 0.87),
	"bar": Vector3(2.76, 1.45, 0.92),
	"speaker": Vector3(0.85, 2.44, 0.78),
}
const FLOOR_TEXTURE := {
	"office": "linoleum", "campus": "parquet", "mall": "metro_tiles",
	"pc": "carpet", "court": "rubber", "casino": "carpet",
	"karaoke": "wood_dark", "concert": "concrete", "mountain": "concrete",
	"heaven": "paint_white",
}
const CROSSINGS := {
	"loans": [-5.2, 4.3, -4.8], "turan": [0.0, 0.0, 0.0],
	"mall": [0.0, 5.8, -5.8], "pc_club": [-6.0, 0.0, 6.0],
	"basketball": [0.0, 0.0, 0.0], "casino": [-4.8, 4.8, 0.0],
	"karaoke": [5.8, 2.0, -5.8], "concert": [-5.8, 0.0, 5.8],
	"medeu": [5.4, -5.4, 4.8], "heaven": [-4.6, 4.6, -4.6],
}
const LECTURE_Z := [10.0, 29.0, 48.0]
const STAGE_PRIZES := {
	"loans": ["gold_chain"], "turan": ["student_id", "pointer"],
	"mall": ["earbuds"], "pc_club": ["nunchaku"],
	"basketball": ["basketball"], "concert": ["microphone"],
}

var _cfg: Dictionary
var _gate: StaticBody3D
var _boss: CharacterBody3D
var _boss_started := false
var _taunt_in := 0.85
var _taunt_index := 1
var _lecture_index := 0
var _visited_lectures: Array[bool] = [false, false, false]
var _lecture_indicator: Node3D
var _call_cooldown := 2.5
var _attack_index := 0
var _arena_objective: Node3D
var _exit_objective: Node3D
var _boss_cleared := false
var _heaven_phase := 0
var _guards_alive := 0
var _boss_down := false
var _god: Node3D
var _discarded_waka: Node3D
var _ball: Node3D
var _smoke_hazards: Array[Vector4] = []
var _smoke_motion: ParticleProcessMaterial
var _casino_claimed := false
var _rendered_prop := {}

func _ready() -> void:
	_cfg = ROUTES.get(route_id, ROUTES.loans)
	level_id = route_id
	level_title = _cfg.title
	environment_preset = "day"
	spawn_position = Vector3(0, 1.2, 3)
	spawn_yaw = PI
	super._ready()


func after_spawn() -> void:
	player._body.rotation.y = spawn_yaw
	if route_id == "heaven":
		player.gnome_attack = _gnome_strike
	elif route_id == "medeu" and DisplayServer.get_name() != "headless":
		_spawn_smoke(spawn_position + Vector3(0, -0.8, 2.5), true)


func build() -> void:
	var accent: Color = _cfg.color
	var texture: String = FLOOR_TEXTURE[_cfg.kind]
	var floor_mat := tex_mat("res://assets/textures/v2/%s_albedo.png" % texture, 2.1, accent.lightened(0.55))
	var wall_mat := tex_mat("res://assets/textures/v2/paint_white_albedo.png", 3.0, accent.lightened(0.56))
	var trim_mat := Util.make_mat(accent)
	var segments := [[0.0, 17.0], [20.0, 36.0], [39.0, 55.0], [58.0, 96.0]]
	for i in segments.size():
		var start: float = segments[i][0]
		var end: float = segments[i][1]
		var ground := _ground_y((start + end) * 0.5)
		var wide := 18.0 if i == 3 else _floor_width()
		add_box(Vector3(0, ground - 0.45, (start + end) * 0.5), Vector3(wide, 0.9, end - start), floor_mat)
	_build_crossings(trim_mat)
	_build_shell(wall_mat, trim_mat)
	_build_theme(accent)
	for spec in [[-2.5, 12], [3.5, 31], [-3.0, 49]]:
		var enemy = add_normis(Vector3(spec[0], _ground_y(spec[1]) + 1.2, spec[1]), _cfg.enemy, accent.darkened(0.18), 1.0)
		enemy.chase_radius = 9.0
	for z in [6, 10, 24, 28, 43, 47, 61, 85]:
		add_bueno(Vector3(0, _ground_y(z) + 0.8, z))
	var arena := _ground_y(68.0)
	add_bueno(Vector3(6, arena + 1.0, 68), true)
	add_checkpoint(Vector3(0, arena + 1.0, 59), Vector3(14, 3, 2))
	if route_id == "turan":
		for room in LECTURE_Z.size():
			var z: float = LECTURE_Z[room]
			add_deco(Util.box(Vector3(4.2, 0.016, 4.6), accent.lightened(0.24)), Vector3(0, 0.012, z))
			add_sign(Vector3(0, 3.05, z - 1.7), "АУДИТОРИЯ %d" % (room + 1), 38)
			add_trigger(Vector3(0, 3.0, z), Vector3(18.0, 8.0, 6.0), _visit_lecture.bind(room))
		_lecture_indicator = add_objective(Vector3(0, 0, LECTURE_Z[0]))
	_build_arena_gate(arena, wall_mat, trim_mat)
	_build_boss(accent)
	RouteDressing.new().build(self, route_id, accent)
	add_trigger(Vector3(0, arena + 2.4, 62), Vector3(18, 7, 3), _start_boss, route_id != "turan")
	add_trigger(Vector3(0, arena + 1.5, 79), Vector3(16, 3, 3), _passed_arena_gate)
	var exit_width := 16.0
	if DEPARTURES.has(route_id):
		_build_departure(wall_mat)
		exit_width = 5.0
	add_trigger(Vector3(0, arena + 2.4, 91), Vector3(exit_width, 7, 4), _finish_route, false)
	_arena_objective = add_objective(Vector3(0, arena, 70))
	_arena_objective.visible = route_id != "turan"
	_exit_objective = add_objective(Vector3(0, arena, 76))
	_exit_objective.hide()
	map_rect = Rect2(-13, -2, 26, 100)
	map_height = 42.0


func _build_arena_gate(floor_y: float, wall: Material, trim: Material) -> void:
	var metal := Util.make_mat(Color(0.20, 0.23, 0.28), false)
	for side in [-1.0, 1.0]:
		add_box(Vector3(side * 5.5, floor_y + 3.3, 76), Vector3(7.0, 6.6, 0.52), wall)
		add_box(Vector3(side * 2.05, floor_y + 2.2, 75.66), Vector3(0.27, 4.4, 0.23), trim)
	add_box(Vector3(0, floor_y + 5.5, 76), Vector3(4.2, 2.2, 0.53), wall)
	add_box(Vector3(0, floor_y + 4.46, 75.65), Vector3(4.25, 0.26, 0.25), trim)
	_gate = add_box(Vector3(0, floor_y + 2.20, 76), Vector3(4.15, 4.4, 0.50), metal)
	for y in [-1.68, -1.10, -0.52, 0.06, 0.64, 1.22, 1.8]:
		_gate.add_child(Util.box(Vector3(4.07, 0.065, 0.053), _cfg.color.darkened(0.30), Vector3(0, y, -0.26)))
	var status_light := Util.box(Vector3(0.18, 0.12, 0.04), Color.WHITE, Vector3(0, 1.98, -0.28))
	status_light.material_override = Util.glow_mat(_cfg.color.lightened(0.34), 1.2)
	_gate.add_child(status_light)


func _ground_y(z: float) -> float:
	if route_id == "medeu":
		return 1.4 * (int(z >= 20.0) + int(z >= 39.0) + int(z >= 58.0))
	return 0.0


func _floor_width() -> float:
	return 14.0 if route_id in ["medeu", "heaven", "pc_club"] else 18.0


func _build_crossings(material: Material) -> void:
	for i in 3:
		var z: float = [18.5, 37.5, 56.5][i]
		var x: float = CROSSINGS[route_id][i]
		var ground := _ground_y(z)
		var rise := 0.7 if route_id == "medeu" else 0.42
		match route_id:
			"turan":
				add_box(Vector3(0.0, -.14, z), Vector3(4.65, .28, 3.35), material)
				for side in [-1.0, 1.0]:
					add_deco(Util.box(Vector3(.11, .035, 3.25), Color(.89, .94, .96)),
						Vector3(side * 2.18, .025, z))
			"mall":
				# Escalator steps leave a faster jump down the other side.
				for j in 7:
					add_box(Vector3(x, (j + 1) * 0.09, z - 1.5 + j * 0.5), Vector3(3.2, (j + 1) * 0.18, 0.51), material)
				add_rail([Vector3(x - 1.5, 1, z - 2), Vector3(x - 1.5, 2, z + 2)], _cfg.color)
			"concert", "heaven":
				add_mover(Vector3(-3.6, -0.24, z), Vector3(3.6, 0.25, z), Vector3(2.8, 0.38, 2.6), _cfg.color, 0.26)
			_:
				add_box(Vector3(x, ground + rise - 0.20, z), Vector3(3.0, 0.4, 2.7), material)
		if route_id == "heaven":
			add_instanced("routes/cloud", Vector3(x, -0.45, z))
		add_bueno(Vector3(x, ground + rise + 0.8, z))
		add_bueno(Vector3(0, ground + 0.8, z + 2.3))


func _build_shell(wall: Material, trim: Material) -> void:
	var outdoor := route_id in ["basketball", "medeu", "heaven"]
	for side in [-1, 1]:
		if not outdoor:
			add_box(Vector3(side * 9.3, 3.4, 48), Vector3(0.6, 6.8, 96), wall)
			for z in range(5, 96, 10):
				add_box(Vector3(side * 8.95, 2.5, z), Vector3(0.45, 5.0, 0.45), trim)
				var glass := Util.box(Vector3(0.10, 2.2, 3.6), Color(0.53, 0.71, 0.80))
				add_deco(glass, Vector3(side * 8.94, 3.25, z + 4))
				for edge in [-1.0, 1.0]:
					add_deco(Util.box(Vector3(0.16, 0.12, 3.75), Color(0.91, 0.94, 0.93)), Vector3(side * 8.88, 3.25 + edge * 1.1, z + 4))
					add_deco(Util.box(Vector3(0.16, 2.2, 0.1), Color(0.91, 0.94, 0.93)), Vector3(side * 8.88, 3.25, z + 4 + edge * 1.8))
		elif route_id != "heaven":
			for z in range(7, 95, 8):
				add_box(Vector3(side * 6.8, _ground_y(z) + 0.42, z), Vector3(0.25, 0.84, 4.7), trim)
		add_box(Vector3(side * 8.85, _ground_y(70) + 2.6, 78), Vector3(0.65, 5.2, 36), wall)
	add_box(Vector3(0, 2.3, -0.3), Vector3(19, 4.6, 0.5), wall)
	if not DEPARTURES.has(route_id):
		add_box(Vector3(0, _ground_y(96) + 2.3, 96.3), Vector3(19, 4.6, 0.5), wall)
	if not outdoor:
		_build_room_dividers(wall, trim)


func _build_room_dividers(wall: Material, trim: Material) -> void:
	var doorways := {"loans": [-2.3, 3.2, -2.5], "pc_club": [2.1, -2.1, 2.1]}
	if not doorways.has(route_id):
		return
	for i in 3:
		var z: float = [15.1, 34.0, 54.0][i]
		var opening: float = doorways[route_id][i]
		var left := opening - 2.1
		var right := opening + 2.1
		add_box(Vector3((left - 9.0) * 0.5, 2.45, z), Vector3(9.0 + left, 4.9, 0.4), wall)
		add_box(Vector3((right + 9.0) * 0.5, 2.45, z), Vector3(9.0 - right, 4.9, 0.4), wall)
		add_box(Vector3(opening, 4.25, z), Vector3(4.3, 1.3, 0.47), trim)
		for edge in [-1, 1]:
			add_instanced("life/pot_aloe", Vector3(opening + edge * 2.75, 0.0, z - 0.7))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _boss_started and not _boss_down and is_instance_valid(_boss) and is_instance_valid(player):
		_call_cooldown -= delta
		if _call_cooldown <= 0.0 and player.global_position.z >= 60.0:
			_cast_boss_attack()
		if ARENA_VOICES.has(route_id) and player.global_position.distance_to(_boss.global_position) < 14.0:
			_taunt_in -= delta
			if _taunt_in <= 0.0:
				var clip := "%s_taunt_%d" % [ARENA_VOICES[route_id], _taunt_index]
				if barks.say(clip):
					_taunt_index = 3 - _taunt_index
					_taunt_in = 3.6
	_update_ball_return()
	_update_smoke(delta)


func _visit_lecture(_player: Node, room: int) -> void:
	if _visited_lectures[room]:
		return
	_visited_lectures[room] = true
	_lecture_index += 1
	if _lecture_index == LECTURE_Z.size():
		_lecture_indicator.hide()
		_arena_objective.show()
		hud.show_message("Пары 3/3 · Иди к Сымбат", 4.0)
		return
	var next := _visited_lectures.find(false)
	_lecture_indicator.position.z = LECTURE_Z[next]
	hud.show_message("Пары %d/3 · Следующая аудитория %d" % [_lecture_index, next + 1], 3.4)


func _prop(id: String, pos: Vector3, yaw := 0.0) -> void:
	var path := "routes/" + id
	if not _rendered_prop.has(id):
		_rendered_prop[id] = ResourceLoader.exists("res://assets/models/%s.glb" % path)
	if _rendered_prop[id]:
		add_prop(path, pos, PROP_SIZES[id], yaw)


func _build_theme(accent: Color) -> void:
	var dark := accent.darkened(0.58)
	var pale := accent.lightened(0.34)
	match route_id:
		"loans", "turan":
			var model := "office" if route_id == "loans" else "lecture"
			for z in [8.0, 13.0, 26.0, 33.0, 44.0, 52.0]:
				for side in [-1, 1]:
					_prop(model, Vector3(side * 5.9, 0, z), side * 25.0)
		"mall":
			for z in [9.0, 27.0, 47.0, 67.0, 86.0]:
				for side in [-1, 1]:
					_prop("mall", Vector3(side * 6.9, 0, z), side * 90.0)
		"pc_club":
			for z in [8.0, 12.0, 25.0, 31.0, 43.0, 49.0, 66.0, 86.0]:
				for side in [-1, 1]:
					_prop("pc", Vector3(side * 5.2, 0, z), side * 90.0)
		"basketball":
			for z in [12.0, 33.0, 51.0, 65.0, 74.0]:
				_prop("court", Vector3(5.8 if int(z) % 2 == 0 else -5.8, 0, z), 90.0)
				for side in [-1, 1]:
					add_deco(Util.box(Vector3(0.07, 0.012, 7.0), Color.WHITE), Vector3(side * 4.0, 0.015, z))
				add_deco(Util.box(Vector3(8, 0.012, 0.07), Color.WHITE), Vector3(0, 0.015, z + 3.5))
		"casino":
			for z in [8.0, 13.0, 26.0, 32.0, 44.0, 50.0, 84.0]:
				for side in [-1, 1]:
					_prop("slot", Vector3(side * 5.6, 0, z), side * 90.0)
			for side in [-1, 1]:
				var x: float = side * 4.0
				add_deco(Util.box(Vector3(2.6, 0.08, 2.4), pale if side < 0 else accent), Vector3(x, 0.04, 88))
				add_sign(Vector3(x, 1.55, 88), "4 Bueno" if side < 0 else "0 / 10 Bueno", 47)
				var gamble: bool = side > 0
				add_trigger(Vector3(x, 1.0, 88), Vector3(2.3, 2.0, 2.1), func(_p: Node) -> void: _casino_prize(gamble), false)
		"karaoke":
			for z in [11.0, 29.0, 48.0]:
				_prop("bar", Vector3(5.9, 0, z), -90.0)
				_prop("speaker", Vector3(-5.9, 0, z), 90.0)
		"concert":
			for z in [11.0, 29.0, 48.0, 65.0, 72.0]:
				for side in [-1, 1]:
					_prop("speaker", Vector3(side * 6.2, 0, z), side * -25.0)
			for side in [-1, 1]:
				add_box(Vector3(side * 5.4, 0.65, 68), Vector3(3, 1.3, 10), dark)
		"medeu":
			for z in [10.0, 23.0, 34.0, 42.0, 53.0, 66.0, 79.0, 91.0]:
				for side in [-1, 1]:
					add_box(Vector3(side * 11.6, _ground_y(z) - 1.7, z), Vector3(3, 3, 4.8), dark, Vector3(15, 25 * side, 24))
			var entrance := Vector3(0, _ground_y(91), 93)
			_build_rehab_front(entrance, pale, dark)
			_build_discard_bin(entrance + Vector3(3.2, 0, -2.6))
		"heaven":
			for z in range(2, 91, 5):
				for side in [-1, 1]:
					add_instanced("routes/cloud", Vector3(side * 7.1, -0.62, z), z * 17.0)
			_exit_arch(Vector3(0, 0, 93), pale, accent)
			_build_throne(pale, accent)
			_build_god()


func _build_departure(wall: Material) -> void:
	var destination: Array = DEPARTURES[route_id]
	var color: Color = destination[1]
	var ground := _ground_y(91.0)
	var pavement := tex_mat("res://assets/textures/v2/concrete_albedo.png", 1.0, color.darkened(0.48))
	add_box(Vector3(0, ground - 0.07, 91), Vector3(4.8, 0.16, 10.0), pavement)
	add_box(Vector3(0, ground - 0.23, 98.5), Vector3(5.3, 0.45, 5.3), pavement)
	_exit_arch(Vector3(0, ground, 91.7), color.darkened(0.64), color)
	for side in [-1, 1]:
		add_box(Vector3(side * 5.95, ground + 2.25, 92.0), Vector3(6.6, 4.5, 0.55), wall)
		add_box(Vector3(side * 2.75, ground + 1.75, 96.5), Vector3(0.28, 3.5, 8.6), wall)
		for z in [89.0, 93.3, 97.2]:
			add_deco(Util.box(Vector3(0.10, 0.10, 1.10), color), Vector3(side * 2.1, ground + 0.06, z))
			add_light(Vector3(side * 2.05, ground + 1.0, z), color, 0.95, 3.8)
	var panel := Util.make_mat(Color(0.075, 0.09, 0.14))
	add_box(Vector3(0, ground + 4.14, 91.55), Vector3(4.9, 0.62, 0.20), panel)
	var sign := add_sign(Vector3(0, ground + 4.14, 91.43), destination[0], 38)
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.rotation.y = PI
	sign.pixel_size = 0.008
	sign.modulate = color.lightened(0.59)
	add_box(Vector3(0, ground - 0.24, 104), Vector3(12.0, 0.45, 6.0), pavement)
	match route_id:
		"loans":
			for side in [-1, 1]:
				add_instanced("life/pot_aloe", Vector3(side * 2.0, ground, 98.8))
			add_box(Vector3(0, ground + 2.8, 104), Vector3(9.0, 5.6, 0.6), wall)
			add_sign(Vector3(0, ground + 2.6, 103.65), "TURAN", 65)
		"turan", "casino", "concert":
			for side in [-1, 1]:
				add_deco(Util.box(Vector3(.11, .022, 5.0), Color(0.88, 0.93, 0.92)), Vector3(side * 1.6, ground + .012, 101.6))
			for z in [99.0, 102.4, 105.8]:
				add_deco(Util.box(Vector3(.09, .022, 1.45), Color(0.96, 0.84, 0.50)), Vector3(0, ground + .012, z))
			for x in [-3.35, 3.35]:
				add_box(Vector3(x, ground + 0.52, 103), Vector3(.18, 1.04, 5.0), panel)
		"mall":
			for side in [-1, 1]:
				_prop("pc", Vector3(side * 2.8, ground, 101), side * 36.0)
		"pc_club":
			_prop("court", Vector3(0, ground, 104))
			add_deco(Util.box(Vector3(5.0, 0.02, 0.08), Color(0.92, 0.89, 0.82)), Vector3(0, ground + 0.01, 102))
		"basketball":
			for side in [-1, 1]:
				_prop("slot", Vector3(side * 2.05, ground, 100), 180.0 + side * 25.0)
			add_box(Vector3(0, ground + 2.2, 106), Vector3(9.0, 4.4, .45), panel)
		"karaoke":
			for side in [-1, 1]:
				_prop("speaker", Vector3(side * 2.0, ground, 100))
			add_box(Vector3(0, ground + .22, 105.1), Vector3(7.5, .44, 3.0), panel)
			add_light(Vector3(0, ground + 2.0, 103), color, 2.0, 7.0)


func _exit_arch(pos: Vector3, stone: Color, lintel: Color) -> void:
	for x in [-2.6, 2.6]:
		add_box(pos + Vector3(x, 2.5, 0), Vector3(0.55, 5.0, 0.55), stone)
		add_box(pos + Vector3(x, 0.24, 0), Vector3(0.85, 0.48, 0.85), lintel)
	add_box(pos + Vector3(0, 4.9, 0), Vector3(5.75, 0.52, 0.72), lintel)


func _build_boss(accent: Color) -> void:
	_boss = NormisScript.new()
	_boss.position = Vector3(0, _ground_y(68) + 1.5, 68)
	_boss.label_text = _cfg.boss
	_boss.base_color = accent
	_boss.size = 1.55 if route_id in ["medeu", "heaven"] else 1.15
	var rig_ids := {"loans": "collector", "turan": "symbat", "basketball": "aruzhan", "concert": "amina"}
	if rig_ids.has(route_id):
		_boss.rig_id = rig_ids[route_id]
	_boss.visual_scene = ARENA_MODELS.get(route_id)
	if route_id == "heaven":
		_boss.damage_filter = _heaven_damage
	var health := {"loans": 29.0, "turan": 34.0, "basketball": 38.0, "concert": 42.0, "medeu": 45.0, "heaven": 54.0}
	_boss.hp = health.get(route_id, 36.0)
	_boss.max_hp = _boss.hp
	_boss.damage = 18.0 if route_id in ["concert", "medeu", "heaven"] else 16.0
	_boss.speed_chase = 3.0 if route_id in ["casino", "medeu"] else 4.0
	_boss.chase_radius = 0.0
	_boss.drop_bueno = 6
	_boss.return_on_fall = true
	add_child(_boss)
	match route_id:
		"turan":
			_boss.add_rig_prop(preload("res://assets/models/enemies/symbat_badge.glb"), "mixamorig_Spine2", Vector3(0, 0.04, -0.10))
		"basketball":
			_boss.add_rig_prop(preload("res://assets/models/enemies/aruzhan_band.glb"), "mixamorig_Head", Vector3(0, 0.13, 0))
		"concert":
			_boss.add_rig_prop(preload("res://assets/models/enemies/amina_stage_trim.glb"), "mixamorig_Spine2", Vector3(0, 0.04, -0.10))
	_boss.defeated.connect(_boss_defeated)
	_boss.hp_changed.connect(hud.set_boss_hp)


func _start_boss(_p: Node) -> void:
	if _boss_started or _boss_cleared or not is_instance_valid(_boss):
		return
	if route_id == "turan" and _lecture_index < LECTURE_Z.size():
		hud.show_message("До встречи с Сымбат зайди в аудиторию %d · Пары %d/3" %
			[_visited_lectures.find(false) + 1, _lecture_index], 4.5)
		return
	_boss_started = true
	_arena_objective.hide()
	if story:
		barks.stop()
		await story.play(route_id + ".boss")
	_boss.chase_radius = 20.0
	hud.show_boss(_cfg.boss.to_upper(), _boss.max_hp, "ОПАСНЫЙ", 4)
	if route_id == "heaven":
		_spawn_guards()


func _cast_boss_attack() -> void:
	var target := Vector3(clampf(player.global_position.x, -7.8, 7.8), _ground_y(68), clampf(player.global_position.z, 60.0, 74.5))
	_attack_index += 1
	_call_cooldown = 3.8
	match route_id:
		"loans":
			_call_cooldown = 4.8
			_ring(target, 2.3, 1.25)
		"turan":
			for x in [-3.2, 0.0, 3.2]:
				_ring(target + Vector3(x, 0, 0), 1.35, 0.8 + absf(x) * 0.12)
		"mall":
			for i in 4:
				_ring(Vector3(-6.0 + i * 4, target.y, target.z), 2.1, 0.65 + i * 0.32)
		"pc_club":
			var side := -1.0 if _attack_index % 2 == 0 else 1.0
			for i in 5:
				_ring(Vector3(side * (7.3 - i * 1.4), target.y, 63.0 + i * 2), 1.85, 0.7 + i * 0.17)
		"basketball":
			var landing := _ring(target, 2.3, 1.05)
			landing.hit.connect(_land_ball)
		"casino":
			var lane := randi_range(0, 2)
			for i in 4:
				_ring(Vector3(-5.0 + lane * 5.0, target.y, 62 + i * 3.6), 2.2, 1.05)
		"karaoke":
			for x in [-3.0, 0.0, 3.0]:
				_ring(target + Vector3(x, 0, 1.3), 1.5, 0.75 + absf(x) * 0.18)
		"concert":
			_call_cooldown = 2.4
			for i in 3:
				var center := Vector3(-5.5 + i * 5.5, target.y, 65.0 + (i + _attack_index) % 3 * 3.4)
				_ring(center, 2.65, 0.60 + i * 0.30)
		"medeu":
			var marker := _ring(target, 3.15, 1.15)
			marker.hit.connect(_spawn_smoke)
		"heaven":
			if _heaven_phase < 1:
				_ring(target, 2.45, 1.0)
			else:
				for i in 5:
					_ring(Vector3(target.x, target.y, 61 + i * 3), 1.8, 0.72 + i * 0.13)


func _ring(pos: Vector3, radius: float, delay: float) -> Node3D:
	var ring := AoeMarker.new()
	ring.position = pos
	ring.radius = radius
	ring.delay = delay
	ring.damage = 15.0
	ring.color = _cfg.color.lightened(0.15)
	add_child(ring)
	return ring


func _land_ball(pos: Vector3) -> void:
	if _boss_cleared:
		return
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = Util.sphere(0.36, Color(0.91, 0.38, 0.11))
	_ball.position = pos + Vector3.UP * 0.43
	add_child(_ball)
	var band := Util.cylinder(0.365, 0.035, Color(0.22, 0.10, 0.06))
	_ball.add_child(band)


func _update_ball_return() -> void:
	if not is_instance_valid(_ball) or _boss_cleared or not is_instance_valid(player):
		return
	if Input.is_action_just_pressed("attack") and player.global_position.distance_to(_ball.global_position) < 2.0:
		var ball := _ball
		_ball = null
		var flight := create_tween()
		flight.tween_property(ball, "global_position", _boss.global_position + Vector3.UP * 0.2, 0.24)
		flight.tween_callback(ball.queue_free)
		flight.tween_callback(func() -> void:
			if is_instance_valid(_boss) and not _boss_cleared:
				_boss.take_hit(Vector3.ZERO, 5.0))


func _spawn_smoke(pos: Vector3, warmup_only := false) -> void:
	if _boss_cleared:
		return
	if not warmup_only:
		_smoke_hazards.append(Vector4(pos.x, pos.y, pos.z, 2.2))
	var smoke := GPUParticles3D.new()
	smoke.position = pos + Vector3.UP * 0.4
	smoke.amount = 34
	smoke.lifetime = 1.8
	smoke.one_shot = true
	smoke.emitting = false
	if not _smoke_motion:
		_smoke_motion = ParticleProcessMaterial.new()
		_smoke_motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_smoke_motion.emission_sphere_radius = 2.0
		_smoke_motion.direction = Vector3.UP
		_smoke_motion.spread = 45
		_smoke_motion.initial_velocity_min = 0.2
		_smoke_motion.initial_velocity_max = 1.5
		_smoke_motion.gravity = Vector3.ZERO
	smoke.process_material = _smoke_motion
	var vapor := SphereMesh.new()
	vapor.radius = 0.45
	vapor.height = 0.9
	var vapor_mat := Util.make_mat(Color(0.57, 0.63, 0.66, 0.0 if warmup_only else 0.21), false)
	vapor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vapor.material = vapor_mat
	smoke.draw_pass_1 = vapor
	add_child(smoke)
	smoke.finished.connect(smoke.queue_free)
	smoke.emitting = true


func _update_smoke(delta: float) -> void:
	if _boss_cleared or _smoke_hazards.is_empty() or not is_instance_valid(player):
		return
	for i in range(_smoke_hazards.size() - 1, -1, -1):
		var cloud := _smoke_hazards[i]
		var previous := cloud.w
		cloud.w -= delta
		if cloud.w <= 0.0:
			_smoke_hazards.remove_at(i)
			continue
		_smoke_hazards[i] = cloud
		var offset := player.global_position - Vector3(cloud.x, cloud.y, cloud.z)
		if floorf(previous / 0.65) != floorf(cloud.w / 0.65) and Vector2(offset.x, offset.z).length() < 2.55 and absf(offset.y) < 2.2:
			player.take_damage(8.0, Vector3.ZERO)


func _spawn_guards() -> void:
	for x in [-4.0, 4.0]:
		var guard = NormisScript.new()
		guard.position = Vector3(x, 1.0, 71.5)
		guard.label_text = "Архангел" if story else "Ангел"
		guard.base_color = _cfg.color
		guard.chase_radius = 16.0
		guard.return_on_fall = true
		guard.hp = 9.0
		guard.damage = 15.0
		guard.visual_scene = preload("res://assets/models/enemies/sky_sentinel.glb")
		guard.bark_line = "mob_sky"
		guard.bark_mixer = barks
		add_child(guard)
		if story:
			_guards_alive += 1
			guard.defeated.connect(_guard_defeated)


func _heaven_damage(damage: float) -> float:
	if not _boss_started:
		return 0.0
	var next_threshold: float = _boss.max_hp * (0.67 if _heaven_phase == 0 else 0.33)
	if _heaven_phase < 2 and _boss.hp - damage <= next_threshold:
		_heaven_phase += 1
		if _heaven_phase == 2:
			player.add_ult(100.0)
			hud.show_message("Q — гном · F — удар", 3.0)
			_reinforce_heaven.call_deferred()
		return _boss.hp - next_threshold
	if _heaven_phase == 2 and not player.is_gnome:
		player.add_ult(12.0)
		return 0.0
	return damage


func _gnome_strike() -> bool:
	if _heaven_phase != 2 or _boss_cleared or not is_instance_valid(_boss):
		return false
	var offset := _boss.global_position - player.global_position
	if Vector2(offset.x, offset.z).length() > 2.25 or absf(offset.y) > 2.0:
		return false
	_boss.take_hit(Vector3.ZERO, 3.0)
	return true


func _reinforce_heaven() -> void:
	if story:
		await story.play("heaven.guards")
	_spawn_guards()


func _guard_defeated() -> void:
	_guards_alive -= 1
	if _boss_down and _guards_alive == 0:
		_open_arena_exit()


func _boss_defeated() -> void:
	_boss_down = true
	barks.stop()
	if route_id == "heaven" and _guards_alive > 0:
		hud.set_boss_hp(0)
		hud.show_message("Победи остальных архангелов", 3.0)
		return
	_open_arena_exit()


func _open_arena_exit() -> void:
	hud.hide_boss()
	_boss_cleared = true
	(_gate.get_child(1) as CollisionShape3D).set_deferred("disabled", true)
	var opening := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	opening.tween_property(_gate, "position:y", _gate.position.y + 4.65, 0.36)
	opening.tween_callback(_gate.queue_free)
	_arena_objective.hide()
	_exit_objective.show()
	var reward_y := _ground_y(69)
	add_item(_cfg.reward, Vector3(0, reward_y + 0.6, 69))
	add_bueno(Vector3(0, reward_y + 1.2, 69), true)


func _finish_route(_p: Node) -> void:
	if completed or not _boss_cleared or (route_id == "turan" and _lecture_index < LECTURE_Z.size()):
		return
	for prize: String in STAGE_PRIZES.get(route_id, []):
		Game.give_item(prize)
	complete_level("ИГРА ПРОЙДЕНА!" if route_id == "heaven" else "УРОВЕНЬ ПРОЙДЕН!")


func _passed_arena_gate(_p: Node) -> void:
	if _boss_cleared:
		_exit_objective.position.z = 91.0


func _casino_prize(gamble: bool) -> void:
	if _casino_claimed or not _boss_cleared or Game.completed.has(route_id):
		return
	_casino_claimed = true
	var payout := randi_range(0, 1) * 10 if gamble else 4
	Game.add_bueno(payout)
	Game.save_game()
	hud.show_message("+%d Bueno" % payout, 2.0)
	if story:
		story.play("casino.gamble" if gamble else "casino.safe")


func _build_discard_bin(at: Vector3) -> void:
	var green := Color(0.14, 0.26, 0.21)
	var rim := Color(0.22, 0.35, 0.27)
	add_box(at + Vector3(0, .09, 0), Vector3(.77, .18, .76), green)
	for side in [-1.0, 1.0]:
		add_box(at + Vector3(side * .36, .52, 0), Vector3(.07, .96, .76), green)
		add_box(at + Vector3(0, .52, side * .36), Vector3(.77, .96, .07), green)
		add_deco(Util.box(Vector3(.09, .06, .8), rim), at + Vector3(side * .36, .99, 0))
		add_deco(Util.box(Vector3(.81, .06, .09), rim), at + Vector3(0, .99, side * .36))
	_discarded_waka = WAKA.instantiate()
	add_child(_discarded_waka)
	_discarded_waka.position = at + Vector3(0, 1.35, .015)
	_discarded_waka.scale = Vector3.ONE * .081
	_discarded_waka.rotation = Vector3(.18, -.47, .23)
	_discarded_waka.hide()


func _build_rehab_front(at: Vector3, stone: Color, trim: Color) -> void:
	_exit_arch(at, stone, trim)
	var wall := Color(0.34, 0.46, 0.45)
	add_box(at + Vector3(0, 2.39, 2.12), Vector3(9.5, 4.76, .38), wall)
	add_box(at + Vector3(0, 4.8, 1.14), Vector3(10.0, .46, 2.27), trim)
	add_box(at + Vector3(0, .09, .35), Vector3(5.70, .18, 3.1), stone)
	add_box(at + Vector3(0, 1.42, 1.86), Vector3(2.1, 2.85, .15), trim)
	for side in [-1.0, 1.0]:
		var pane := Util.box(Vector3(1.07, 1.38, .05), Color.WHITE)
		pane.material_override = Util.glow_mat(Color(.93, .75, .49), .82)
		add_deco(pane, at + Vector3(side * 2.62, 2.23, 1.89))
		_light_trim(at + Vector3(side * 1.33, 2.29, 1.72))
	add_sign(at + Vector3(0, 3.86, -.48), "РЕХАБ", 52)


func _light_trim(at: Vector3) -> void:
	add_deco(Util.box(Vector3(.46, .31, .15), Color(.06, .12, .14)), at)
	var lamp := Util.box(Vector3(.30, .18, .17), Color.WHITE)
	lamp.material_override = Util.glow_mat(Color(1.0, .78, .53), 1.35)
	add_deco(lamp, at + Vector3(0, 0, -.07))
	add_light(at + Vector3(0, -.18, -.22), Color(1.0, .79, .59), .78, 3.2)


func _build_throne(stone: Color, gold: Color) -> void:
	var gold_trim := Color(.68, .45, .20)
	var backdrop := Color(.16, .22, .36)
	for step in 3:
		var size := Vector3(4.0 - step * .44, .27, 1.88 - step * .25)
		var at := Vector3(0, (step + .5) * .27, 94.23 + step * .27)
		add_box(at, size, stone)
		add_deco(Util.box(Vector3(size.x, .034, .045), gold_trim), at + Vector3(0, .10, -size.z * .5))
	add_box(Vector3(0, 2.42, 95.77), Vector3(7.46, 4.84, .36), backdrop)
	for side in [-1.0, 1.0]:
		for i in 3:
			var x: float = side * (1.9 + i * .54)
			add_deco(Util.box(Vector3(.15, 4.71, .22), gold_trim), Vector3(x, 2.46, 95.48))
		add_box(Vector3(side * 1.94, 1.74, 94.98), Vector3(.32, 3.45, .62), stone)
		add_deco(Util.box(Vector3(.38, .21, .69), gold), Vector3(side * 1.94, 3.46, 94.98))


func _build_god() -> void:
	_god = ALMAZ_GOD.instantiate()
	_god.name = "AlmazGod"
	_god.position = Vector3(0, .94, 94.39)
	add_child(_god)
	var key := OmniLight3D.new()
	key.position = Vector3(-1.6, 2.64, -2.45)
	key.light_color = Color(1.0, .88, .72)
	key.light_energy = 3.0
	key.omni_range = 6.5
	_god.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(1.28, 2.65, .54)
	rim.light_color = Color(.48, .68, 1.0)
	rim.light_energy = 1.1
	rim.omni_range = 3.3
	_god.add_child(rim)
	_god.hide()


func _story_camera(at: Vector3, target: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	camera.position = at
	camera.fov = 53.0
	add_child(camera)
	camera.look_at(target)
	camera.make_current()
	return camera


func play_opening() -> void:
	if route_id != "heaven":
		await super.play_opening()
		return
	player.controls_enabled = false
	hud.hide()
	var camera := _story_camera(Vector3(0, .45, -.29), Vector3(0, 1.1, 14))
	await story.fade(1.0, 0.0)
	var flight := create_tween().set_trans(Tween.TRANS_SINE)
	flight.tween_property(camera, "position", Vector3(0, 2.5, 1.1), 1.25)
	await story.fade(0.0, 1.20)
	await story.play("heaven.open")
	player.camera.make_current()
	camera.queue_free()
	hud.show()
	player.controls_enabled = true


func play_ending() -> void:
	match route_id:
		"casino":
			if not _casino_claimed:
				await super.play_ending()
		"medeu":
			await _arrive_at_rehab()
		"heaven":
			await _meet_god()
		_:
			await super.play_ending()


func _arrive_at_rehab() -> void:
	hud.hide()
	var ground := _ground_y(91)
	var entrance_cam := _story_camera(Vector3(-5.0, ground + 2.35, 84.4),
		Vector3(0, ground + 1.55, 91.6))
	var approach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	approach.tween_property(entrance_cam, "position", Vector3(-4.58, ground + 2.62, 85.30), 1.65)
	await approach.finished
	var bin := _discarded_waka.global_position
	_story_camera(bin + Vector3(-.70, .31, .87), bin + Vector3(0, -.16, 0))
	_discarded_waka.show()
	var drop := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	drop.tween_interval(.65)
	drop.tween_property(_discarded_waka, "position:y", bin.y - 1.04, .44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.parallel().tween_property(_discarded_waka, "rotation:z", -.75, .44)
	Game.items.erase("vaka")
	Game.items_changed.emit()
	await story.play("medeu.trash")
	await story.fade(1.0, .45)
	var room := _enter_rehab_room()
	await story.fade(0.0, .64)
	await story.play("medeu.end", .15)
	await room.sleep()
	await story.fade(1.0, .92)


func _meet_god() -> void:
	hud.hide()
	_god.show()
	var target := _god.global_position + Vector3(0, 1.84, 0)
	var camera := _story_camera(Vector3(-.24, 2.48, 89.52), target)
	camera.fov = 48
	var reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	reveal.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	reveal.tween_property(camera, "position", Vector3(.02, 2.62, 89.86), 3.4)
	reveal.parallel().tween_property(_god, "position:y", 1.06, 2.65)
	await get_tree().create_timer(.9, false).timeout
	await story.play("heaven.end", .06)
	await story.fade(1.0, .15)
	await story.end_title()
	var room := _enter_rehab_room()
	room.wake()
	await story.fade(0.0, .78)
	await story.play("heaven.morning", .14)
	await room.stand()
	await story.play("heaven.last", .1)
	await room.leave()
	await story.fade(1.0, .88)


func _enter_rehab_room() -> Node3D:
	var room := RehabRoom.new()
	room.position = Vector3(35, 2, 95)
	add_child(room)
	room.camera.make_current()
	return room
