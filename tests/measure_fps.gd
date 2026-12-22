extends Node
## Run with the native renderer for wall-clock frame times. No save writes.

const RaceDriver = preload("res://tests/race_driver.gd")
const DEFAULT_WINDOW_SECONDS := 3.5
var _window_seconds := DEFAULT_WINDOW_SECONDS
var _samples: Array[float] = []
var _draw_calls: Array[int] = []
var _collect := false
var _last := 0
var _race: Node
var _tick := 0

func _ready() -> void:
	Game.persist_progress = false
	Game.reset_progress()
	if OS.has_environment("TOMA_QA_SECONDS"):
		_window_seconds = clampf(float(OS.get_environment("TOMA_QA_SECONDS")), 1.0, 120.0)
	Game.quality = int(OS.get_environment("TOMA_QA_QUALITY")) if OS.has_environment("TOMA_QA_QUALITY") else 1
	Game.apply_quality()
	print("DISPLAY viewport=", get_viewport().get_visible_rect().size, " refresh_hz=", DisplayServer.screen_get_refresh_rate())
	var filter := OS.get_cmdline_user_args()
	var cases := []
	for level in Game.LEVELS:
		cases.append([level.id, level.scene])
		if level.id == "concert":
			cases.append(["race_medeu", Game.MEDEU_RACE_SCENE])
	for entry in cases:
		if not filter.is_empty() and entry[0] not in filter:
			continue
		await _run_case(entry[0], entry[1])
	get_tree().quit()

func _run_case(id: String, path: String) -> void:
	var level = load(path).instantiate()
	add_child(level)
	await get_tree().create_timer(1.9).timeout
	if "player_car" in level:
		_race = level
		await get_tree().create_timer(2.6).timeout
	elif "player" in level:
		if id not in ["apartment", "yard"]:
			level.player.position = Vector3(0.0, level._ground_y(62) + 0.85, 62)
			level.player.cam_yaw = PI
			await get_tree().physics_frame
			await get_tree().physics_frame
		level.player._attack_cd = 0.0
		level.player.attack()
	_sample_begin()
	await get_tree().create_timer(_window_seconds).timeout
	_collect = false
	_samples.sort()
	_draw_calls.sort()
	if not _samples.is_empty():
		var fps: float = 1000.0 / (_samples.reduce(func(acc, ms): return acc + ms, 0.0) / _samples.size())
		print("PERF %s q%d fps=%.1f p95ms=%.2f low1pctFps=%.1f maxDraws=%d frames=%d maxMs=%.1f" % [id, Game.quality, fps, _samples[int(floor((_samples.size()-1)*0.95))], 1000.0/_samples[int(floor((_samples.size()-1)*0.99))], _draw_calls[-1], _samples.size(), _samples[-1]])
	_race = null
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint", "reset"]:
		Input.action_release(action)
	if OS.has_environment("TOMA_QA_CAPTURE"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("TOMA_QA_CAPTURE").path_join(id + ".png"))
	level.queue_free()
	await get_tree().create_timer(0.25).timeout

func _sample_begin() -> void:
	_samples.clear()
	_draw_calls.clear()
	_last = Time.get_ticks_usec()
	_collect = true

func _process(_delta: float) -> void:
	if _collect:
		var now := Time.get_ticks_usec()
		_samples.append((now - _last) / 1000.0)
		_draw_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_last = now


func _physics_process(_delta: float) -> void:
	_tick += 1
	if is_instance_valid(_race) and _race._state == "race":
		RaceDriver.drive(_race, _tick)
