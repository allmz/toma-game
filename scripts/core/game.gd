extends Node
## Автолоад «Game»: управление, список уровней, прогресс (Bueno, лут, пройденные уровни),
## сохранение в user://save.json и переходы между сценами.

const SAVE_PATH := "user://save.json"
const MENU_SCENE := "res://scenes/menu.tscn"
const MEDEU_RACE_SCENE := "res://scenes/race_03_medeu.tscn"

## Все 14 локаций из GDD. Обычные уровни освещены днём, гонки идут ночью.
const LEVELS := [
	{"id": "apartment", "num": 1, "title": "Квартира", "act": "День", "scene": "res://scenes/level_01_apartment.tscn"},
	{"id": "yard", "num": 2, "title": "Двор и подъезд", "act": "День", "scene": "res://scenes/level_02_yard.tscn"},
	{"id": "loans", "num": 3, "title": "Микрозаймы «Быстро Деньги»", "act": "День", "scene": "res://scenes/level_03_loans.tscn"},
	{"id": "turan", "num": 4, "title": "Turan University", "act": "День", "scene": "res://scenes/level_04_turan.tscn"},
	{"id": "race_alfarabi", "num": 5, "title": "Гонка: Аль-Фараби", "act": "Ночь", "scene": "res://scenes/race_01_alfarabi.tscn"},
	{"id": "mall", "num": 6, "title": "ТРЦ", "act": "День", "scene": "res://scenes/level_06_mall.tscn"},
	{"id": "pc_club", "num": 7, "title": "Компьютерный клуб", "act": "День", "scene": "res://scenes/level_07_pc_club.tscn"},
	{"id": "basketball", "num": 8, "title": "Баскетбольная площадка", "act": "День", "scene": "res://scenes/level_08_basketball.tscn"},
	{"id": "casino", "num": 9, "title": "Подпольное казино", "act": "День", "scene": "res://scenes/level_09_casino.tscn"},
	{"id": "race_koktobe", "num": 10, "title": "Гонка: серпантин Кок-Тобе", "act": "Ночь", "scene": "res://scenes/race_02_koktobe.tscn"},
	{"id": "karaoke", "num": 11, "title": "Караоке-бар", "act": "День", "scene": "res://scenes/level_11_karaoke.tscn"},
	{"id": "concert", "num": 12, "title": "Концерт Мэдкида", "act": "День", "scene": "res://scenes/level_12_concert.tscn"},
	{"id": "medeu", "num": 13, "title": "Дорога в горы и рехаб", "act": "День", "scene": "res://scenes/level_13_medeu.tscn"},
	{"id": "heaven", "num": 14, "title": "Небеса (сон)", "act": "День", "scene": "res://scenes/level_14_heaven.tscn"},
]

## Режим тренировки позволяет запускать любую сцену без прохождения кампании.
var practice_mode := "--practice" in OS.get_cmdline_user_args()
var persist_progress := true

var bueno := 0
var golden := {}           # "level_id:index" -> true
var completed := {}        # level_id -> true
const SWORD := "sword"
const STARTING_ITEMS := {"vaka": 1, SWORD: 1}
const weapon := SWORD
var items := STARTING_ITEMS.duplicate()   # инвентарь: id предмета -> количество

## Предметы. type: weapon | souvenir | material | quest | food | gear
const ITEMS := {
	SWORD: {"name": "Меч", "type": "weapon", "desc": "Меч Томы. Три последовательных удара, сильнее всего последний."},
	"vaka": {"name": "Белая WAKA 10000", "type": "quest", "desc": "Разряженная. Тома без неё как без рук."},
	"keys": {"name": "Ключи от квартиры", "type": "quest", "desc": "Без них из квартиры не выйти."},
	"stick": {"name": "Палка", "type": "souvenir", "desc": "Сувенир после встречи с апашкой."},
	"nail_stick": {"name": "Палка с гвоздями", "type": "souvenir", "desc": "Самодельный сувенир. Собирается из палки, гвоздей и изоленты."},
	"pipe": {"name": "Труба в изоленте", "type": "souvenir", "desc": "Труба, собранная из деталей, найденных в городе."},
	"tape": {"name": "Синяя изолента", "type": "material", "desc": "Держит всё. Нужна для крафта."},
	"nails": {"name": "Гвозди", "type": "material", "desc": "Ржавые, но острые."},
	"bolts": {"name": "Болты", "type": "material", "desc": "Из гаражей. Пригодятся."},
	"pipe_part": {"name": "Кусок трубы", "type": "material", "desc": "От батареи. Тяжёлый."},
	"seeds": {"name": "Семки", "type": "food", "desc": "Отжаты у пацанов. Съесть: +25 HP."},
	"sweatshirt": {"name": "Свитшот", "type": "gear", "desc": "Снижает входящий урон на 5%."},
	"gold_chain": {"name": "Золотая цепь", "type": "gear", "desc": "Снижает входящий урон ещё на 5%."},
	"student_id": {"name": "Студенческий билет", "type": "quest", "desc": "Награда за три пары в Turan University."},
	"earbuds": {"name": "Наушники", "type": "gear", "desc": "Ускоряют ходьбу и бег на 5%."},
	"pointer": {"name": "Указка", "type": "souvenir", "desc": "Награда за победу в университете."},
	"nunchaku": {"name": "Нунчаки", "type": "souvenir", "desc": "На память о компьютерном клубе."},
	"basketball": {"name": "Баскетбольный мяч", "type": "souvenir", "desc": "Мяч, подаренный Аружан."},
	"microphone": {"name": "Микрофон", "type": "souvenir", "desc": "Память о концерте."},
}

## Рецепты крафта: результат -> что нужно
const RECIPES := {
	"nail_stick": {"stick": 1, "nails": 5, "tape": 1},
	"pipe": {"pipe_part": 1, "tape": 2, "bolts": 3},
}

## Параметры меча: прибавка к урону, дальность, темп комбо.
const SWORD_STATS := {"dmg": 1, "reach": 1.25, "speed": 1.08}

signal items_changed
var current_level := ""
## Качество графики: 0 — низкое, 1 — среднее (по умолчанию, стабильные 60 FPS на MacBook Air),
## 2 — высокое (SDFGI + объёмный туман). F9 — переключить, F3 — счётчик FPS.
const QUALITY_NAMES := ["Низкое", "Среднее", "Высокое"]
var quality := 1
var camera_sensitivity := 0.65
var high_quality: bool:
	get:
		return quality >= 2
var _fps_label: Label
var _fps_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_input()
	load_game()
	_load_settings()
	_build_fps_label()
	apply_quality()
	_ensure_macos_desktop_launcher()


func _ensure_macos_desktop_launcher() -> void:
	# Поддержка опубликованного установщика: он запускает свежую версию игры.
	if OS.get_name() != "macOS" or DisplayServer.get_name() == "headless":
		return
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	if not FileAccess.file_exists(project.path_join(".toma-installed")):
		return
	var launcher := project.get_base_dir().get_base_dir().path_join("toma")
	var writer := project.path_join("tools/install_macos_launcher.sh")
	if not FileAccess.file_exists(launcher) or not FileAccess.file_exists(writer):
		return
	var desktop := OS.get_environment("TOMA_DESKTOP_DIR")
	if desktop.is_empty():
		desktop = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	var status := OS.execute("/bin/bash", [writer, launcher, desktop])
	if status != 0:
		push_warning("Не удалось создать ярлык Томы на рабочем столе.")


# ---------------------------------------------------------------- графика

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		quality = clampi(int(cf.get_value("video", "quality", 1)), 0, 2)
		camera_sensitivity = clampf(float(cf.get_value("controls", "camera_sensitivity", 0.65)), 0.30, 1.30)


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("video", "quality", quality)
	cf.set_value("controls", "camera_sensitivity", camera_sensitivity)
	cf.save("user://settings.cfg")


## Общие для всего окна настройки рендера (сцены сами донастраивают своё окружение).
func apply_quality() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X if quality >= 2 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.use_taa = false
	if quality == 0:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = 0.75
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true)
	var sq: int = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH][quality]
	RenderingServer.directional_soft_shadow_filter_set_quality(sq)
	RenderingServer.positional_soft_shadow_filter_set_quality(sq)
	var scene := get_tree().current_scene if get_tree() else null
	if scene and scene.has_method("apply_quality"):
		scene.apply_quality()


func _build_fps_label() -> void:
	_fps_layer = CanvasLayer.new()
	_fps_layer.layer = 100
	_fps_layer.visible = false
	add_child(_fps_layer)
	_fps_label = Label.new()
	_fps_label.position = Vector2(12, 8)
	_fps_label.add_theme_font_size_override("font_size", 18)
	_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps_label.add_theme_constant_override("outline_size", 6)
	_fps_layer.add_child(_fps_label)


func _process(_delta: float) -> void:
	if _fps_layer and _fps_layer.visible:
		_fps_label.text = "%d FPS · %s графика (F9)" % [Engine.get_frames_per_second(), QUALITY_NAMES[quality]]


# ---------------------------------------------------------------- ввод

func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_pad(action: String, buttons: Array) -> void:
	for b in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		InputMap.action_add_event(action, ev)


func _add_axis(action: String, axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


## Клавиатура + геймпад (раскладка PlayStation: ✕ прыжок, ◯ перекат, □ удар, △ лечение,
## L1 гном, R1 танец, L3/L2 спринт, R3 присед, тачпад/Share — инвентарь, Options — пауза).
func setup_input() -> void:
	if InputMap.has_action("move_forward"):
		return
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("attack", [KEY_F])
	_add_keys("dodge", [KEY_CTRL, KEY_ALT])
	_add_keys("crouch", [KEY_C])
	_add_keys("heal", [KEY_E])
	_add_keys("ult", [KEY_Q])
	_add_keys("super", [KEY_X])
	_add_keys("inventory", [KEY_TAB, KEY_I])
	_add_keys("map", [KEY_M])
	_add_keys("reset", [KEY_R])
	_add_keys("pause", [KEY_ESCAPE, KEY_P])
	_add_keys("tutorial", [KEY_H])
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mb)
	var mb2 := InputEventMouseButton.new()
	mb2.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("dodge", mb2)

	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_pad("jump", [JOY_BUTTON_A])
	_add_pad("dodge", [JOY_BUTTON_B])
	_add_pad("attack", [JOY_BUTTON_X])
	_add_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_pad("heal", [JOY_BUTTON_Y])
	_add_pad("ult", [JOY_BUTTON_LEFT_SHOULDER])
	_add_pad("super", [JOY_BUTTON_RIGHT_SHOULDER])
	_add_pad("sprint", [JOY_BUTTON_LEFT_STICK])
	_add_axis("sprint", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_pad("inventory", [JOY_BUTTON_TOUCHPAD, JOY_BUTTON_BACK])
	_add_pad("map", [JOY_BUTTON_DPAD_DOWN])
	_add_pad("crouch", [JOY_BUTTON_RIGHT_STICK])
	_add_pad("reset", [JOY_BUTTON_DPAD_UP])
	_add_pad("tutorial", [JOY_BUTTON_DPAD_RIGHT])
	_add_pad("pause", [JOY_BUTTON_START])
	for a in ["move_left", "move_right", "move_forward", "move_back", "attack", "sprint"]:
		InputMap.action_set_deadzone(a, 0.25)


## Правый стик геймпада — камера.
func pad_look() -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() < 0.15:
		return Vector2.ZERO
	return v


# ---------------------------------------------------------------- уровни

func level_info(id: String) -> Dictionary:
	for l in LEVELS:
		if l.id == id:
			return l
	return {}


func is_unlocked(id: String) -> bool:
	var info := level_info(id)
	if info.is_empty() or info.scene == "":
		return false
	if practice_mode or completed.has(id):
		return true
	if info.num == 1:
		return true
	for l in LEVELS:
		if l.num == info.num - 1:
			return completed.has(l.id)
	return false


func start_level(id: String) -> void:
	var info := level_info(id)
	if not is_unlocked(id):
		return
	current_level = id
	if id == "medeu" and not completed.has("race_medeu") and not completed.has(id):
		go_to(MEDEU_RACE_SCENE)
		return
	go_to(info.scene)


func continue_campaign(id: String, advance: bool) -> void:
	var info := level_info(id)
	if advance and not info.is_empty() and info.num < LEVELS.size():
		start_level(LEVELS[info.num].id)
		return
	set_meta("open_map", true)
	go_to_menu()


func go_to(scene_path: String) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_deferred("change_scene_to_file", scene_path)


func go_to_menu() -> void:
	go_to(MENU_SCENE)


func complete_level(id: String) -> void:
	completed[id] = true
	if id == "apartment":
		give_item("sweatshirt")
	save_game()


# ---------------------------------------------------------------- прогресс

func add_bueno(n: int) -> void:
	bueno += n


func add_golden(key: String) -> bool:
	if golden.has(key):
		return false
	golden[key] = true
	save_game()
	return true


func has_golden(key: String) -> bool:
	return golden.has(key)


func give_item(id: String) -> void:
	if item_count(id) <= 0:
		add_item(id, 1)


func item_count(id: String) -> int:
	return int(items.get(id, 0))


func add_item(id: String, n := 1) -> void:
	items[id] = item_count(id) + n
	if items[id] <= 0:
		items.erase(id)
	save_game()
	items_changed.emit()


func can_craft(id: String) -> bool:
	if not RECIPES.has(id):
		return false
	for k in RECIPES[id]:
		if item_count(k) < int(RECIPES[id][k]):
			return false
	return true


func craft(id: String) -> bool:
	if not can_craft(id):
		return false
	for k in RECIPES[id]:
		add_item(k, -int(RECIPES[id][k]))
	add_item(id, 1)
	return true


func save_game() -> void:
	if not persist_progress:
		return
	var data := {
		"bueno": bueno, "golden": golden, "completed": completed,
		"weapon": weapon, "items": items,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	bueno = int(data.get("bueno", 0))
	golden = data.get("golden", {})
	completed = data.get("completed", {})
	var previous_weapon := str(data.get("weapon", ""))
	var it = data.get("items", null)
	if typeof(it) == TYPE_DICTIONARY:
		items = {}
		for k in it:
			items[k] = int(it[k])
	if ITEMS.has(previous_weapon) and item_count(previous_weapon) <= 0:
		items[previous_weapon] = 1
	items[SWORD] = 1


func reset_progress() -> void:
	bueno = 0
	golden = {}
	completed = {}
	items = STARTING_ITEMS.duplicate()
	save_game()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			quality = (quality + 1) % 3
			_save_settings()
			apply_quality()
			_fps_layer.visible = true
			var scene := get_tree().current_scene
			if scene and scene.get("hud") and scene.hud and scene.hud.has_method("show_big"):
				scene.hud.show_big("Графика: " + QUALITY_NAMES[quality], 1.2)
		elif event.keycode == KEY_F3:
			_fps_layer.visible = not _fps_layer.visible
