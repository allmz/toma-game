extends Node
## Автолоад «Game»: управление, список уровней, прогресс (Bueno, лут, пройденные уровни),
## сохранение в user://save.json и переходы между сценами.

const SAVE_PATH := "user://save.json"
const MENU_SCENE := "res://scenes/menu.tscn"

## Все 14 локаций из GDD. scene = "" — уровень ещё не сделан.
const LEVELS := [
	{"id": "apartment", "num": 1, "title": "Квартира", "act": "Вечер", "scene": "res://scenes/level_01_apartment.tscn"},
	{"id": "yard", "num": 2, "title": "Двор и подъезд", "act": "Вечер", "scene": "res://scenes/level_02_yard.tscn"},
	{"id": "loans", "num": 3, "title": "Микрозаймы «Быстро Деньги»", "act": "Вечер", "scene": ""},
	{"id": "turan", "num": 4, "title": "Turan University", "act": "Вечер", "scene": ""},
	{"id": "race_alfarabi", "num": 5, "title": "Гонка: Аль-Фараби", "act": "Вечер", "scene": "res://scenes/race_01_alfarabi.tscn"},
	{"id": "mall", "num": 6, "title": "ТРЦ", "act": "Ночь", "scene": ""},
	{"id": "pc_club", "num": 7, "title": "Компьютерный клуб", "act": "Ночь", "scene": ""},
	{"id": "basketball", "num": 8, "title": "Баскетбольная площадка", "act": "Ночь", "scene": ""},
	{"id": "casino", "num": 9, "title": "Подпольное казино", "act": "Ночь", "scene": ""},
	{"id": "race_koktobe", "num": 10, "title": "Гонка: серпантин Кок-Тобе", "act": "Рассвет", "scene": ""},
	{"id": "karaoke", "num": 11, "title": "Караоке-бар", "act": "Рассвет", "scene": ""},
	{"id": "concert", "num": 12, "title": "Концерт Мэдкида", "act": "Рассвет", "scene": ""},
	{"id": "medeu", "num": 13, "title": "Дорога в горы и рехаб", "act": "Рассвет", "scene": ""},
	{"id": "heaven", "num": 14, "title": "Небеса (сон)", "act": "Эпилог", "scene": ""},
]

## Пока идёт разработка — все готовые уровни открыты.
const DEV_UNLOCK_ALL := true

var bueno := 0
var golden := {}           # "level_id:index" -> true
var completed := {}        # level_id -> true
var weapon := ""           # "" (руки) | "stick" | ...
var inventory: Array = ["Разряженная Вака на 10000"]
var current_level := ""
## Качество графики: 0 — низкое, 1 — среднее (по умолчанию, стабильные 60 FPS на MacBook Air),
## 2 — высокое (SDFGI + объёмный туман). F9 — переключить, F3 — счётчик FPS.
const QUALITY_NAMES := ["Низкое", "Среднее", "Высокое"]
var quality := 1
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


# ---------------------------------------------------------------- графика

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		quality = clampi(int(cf.get_value("video", "quality", 1)), 0, 2)


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "quality", quality)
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
	_add_keys("ult", [KEY_Q])
	_add_keys("reset", [KEY_R])
	_add_keys("pause", [KEY_ESCAPE, KEY_P])
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mb)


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
	if DEV_UNLOCK_ALL:
		return true
	if info.num == 1:
		return true
	for l in LEVELS:
		if l.num == info.num - 1:
			return completed.has(l.id)
	return false


func start_level(id: String) -> void:
	var info := level_info(id)
	if info.is_empty() or info.scene == "":
		return
	current_level = id
	go_to(info.scene)


func go_to(scene_path: String) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_deferred("change_scene_to_file", scene_path)


func go_to_menu() -> void:
	go_to(MENU_SCENE)


func complete_level(id: String) -> void:
	completed[id] = true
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


func give_item(item: String) -> void:
	if not inventory.has(item):
		inventory.append(item)
	save_game()


func set_weapon(w: String) -> void:
	weapon = w
	save_game()


func save_game() -> void:
	var data := {
		"bueno": bueno, "golden": golden, "completed": completed,
		"weapon": weapon, "inventory": inventory,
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
	weapon = str(data.get("weapon", ""))
	inventory = data.get("inventory", inventory)


func reset_progress() -> void:
	bueno = 0
	golden = {}
	completed = {}
	weapon = ""
	inventory = ["Разряженная Вака на 10000"]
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
