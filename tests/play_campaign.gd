extends Node
## Exercises real movement, attacks, collectible and exit areas, and race inputs.
## Stage IDs after -- isolate a stage. A full run begins with an empty in-memory save.

const RaceDriver = preload("res://tests/race_driver.gd")
const DOORS := {"loans": [-2.3, 3.2, -2.5], "turan": [0.0, 0.0, 0.0], "pc_club": [2.1, -2.1, 2.1]}
var fails := 0
var elapsed_frames := 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	reparent(get_tree().root)
	Game.persist_progress = false
	Game.reset_progress()
	Game.practice_mode = false
	seed(701)
	var selected := OS.get_cmdline_user_args()
	for info in Game.LEVELS:
		var id: String = info.id
		if not selected.is_empty() and id not in selected:
			Game.complete_level(id)
			continue
		var previous := get_tree().current_scene
		Game.start_level(id)
		var level := await _scene_after(previous)
		if not is_instance_valid(level):
			_fail(id, "scene did not open")
			break
		var ok := false
		if "race_id" in level:
			ok = await _race(level)
			if ok and id == "medeu":
				level = await _scene_after(level)
				ok = "route_id" in level and await _route(level)
		elif id == "apartment":
			ok = await _apartment(level)
		elif id == "yard":
			ok = await _yard(level)
		else:
			ok = await _route(level)
		_release()
		if not ok or not Game.completed.has(id):
			_fail(id, "stage did not complete")
			break
		print("CLEAR ", id, " bueno=", Game.bueno, " ticks=", elapsed_frames)
		if not await _scene_after(level):
			_fail(id, "did not return to menu")
			break
	print("CAMPAIGN_FAILS=", fails)
	get_tree().quit(fails)

func _scene_after(previous: Node) -> Node:
	for i in 440:
		await _frame()
		var scene := get_tree().current_scene
		if scene != null and (not is_instance_valid(previous) or scene != previous):
			await _wait(12)
			return scene
	return null

func _fail(id: String, detail: String) -> void:
	print("PLAY_FAIL ", id, " ", detail)
	fails += 1

func _frame() -> void:
	await get_tree().physics_frame
	elapsed_frames += 1

func _wait(frames: int) -> void:
	for i in frames:
		await _frame()

func _action(id: String, amount: float) -> void:
	if amount > 0.0001:
		Input.action_press(id, amount)
	elif Input.is_action_pressed(id):
		Input.action_release(id)

func _release() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "attack", "heal", "jump", "dodge", "sprint", "ult", "reset"]:
		_action(action, 0.0)

func _face(player, delta: Vector3) -> void:
	player.cam_yaw = atan2(-delta.x, -delta.z)

func _walk(level, xz: Vector2, budget := 240, tolerance := 0.33) -> bool:
	var p = level.player
	for i in budget:
		if not is_instance_valid(level) or level.completed:
			_release()
			return true
		var delta: Vector3 = Vector3(xz.x, p.global_position.y, xz.y) - p.global_position
		if delta.length() <= tolerance:
			_release()
			return true
		if delta.length() > 0.002:
			_face(p, delta)
		_action("move_forward", clampf(delta.length() * 1.25, 0.24, 1.0))
		_action("attack", float(i % 28 == 0 and _near_enemy(p, 1.7)))
		_action("heal", float(p.hp < 65.0))
		await _frame()
	_release()
	print("STUCK ", level.level_id, " target=", xz, " actual=", p.global_position)
	return false

func _near_enemy(p, radius: float) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(p.global_position) <= radius:
			return true
	return false

func _jump_to(level, xz: Vector2, jump_twice := true) -> bool:
	var p = level.player
	var min_y: float = p.global_position.y - 0.9
	for i in 110:
		var delta: Vector3 = Vector3(xz.x, p.global_position.y, xz.y) - p.global_position
		if delta.length() < 0.40 and p.is_on_floor() and i > 12:
			_release()
			return true
		if p.global_position.y < min_y:
			break
		if delta.length() > 0.10:
			_face(p, delta)
		_action("move_forward", clampf(delta.length(), 0.0, 1.0))
		_action("sprint", float(delta.length() > 1.1))
		_action("jump", float(i < 15 or (jump_twice and i >= 20 and i < 36)))
		await _frame()
	_release()
	print("JUMP_FAIL ", level.level_id, " target=", xz, " actual=", p.global_position)
	return false

func _route(level) -> bool:
	var p = level.player
	var id: String = level.level_id
	for section in 3:
		if id == "turan":
			var lecture_z: float = [10.0,29.0,48.0][section]
			if not await _walk(level, Vector2(1.1, lecture_z)):
				return false
			var ix: int = level._lecture_index
			for i in 420:
				if level._lecture_index > ix:
					break
				if p.global_position.distance_to(Vector3(1.1, 0.8, lecture_z)) > 0.45:
					var d: Vector3 = Vector3(1.1,p.position.y,lecture_z) - p.position
					_face(p,d)
					_action("move_forward", 0.45)
				else:
					_action("move_forward", 0.0)
				_action("attack", float(i % 24 == 0))
				_action("heal", float(p.hp < 78.0))
				await _frame()
			_release()
			if level._lecture_index <= ix:
				print("LECTURE_FAIL ", section, " hp=", p.hp, " pos=", p.global_position)
				return false
		var edge: float = [17.0,36.0,55.0][section]
		var x: float = DOORS[id][section] if DOORS.has(id) else 0.0
		if id == "medeu":
			x = [5.4, -5.4, 4.8][section]
		if id == "mall":
			x = [0.6, 5.8, -5.8][section]
		if DOORS.has(id):
			if not await _walk(level, Vector2(x, edge - 3.4)):
				return false
		if not await _walk(level, Vector2(x, edge - 0.5)):
			return false
		if not await _jump_to(level, Vector2(x, edge + 4.3)):
			return false
	if not await _walk(level, Vector2(0, 63)):
		return false
	if not await _fight(level, level._boss, "normis"):
		return false
	print("FIGHT_CLEAR ", id, " hp=", p.hp)
	if not await _walk(level, Vector2(0, 73.5)) or not await _walk(level, Vector2(0, 80.0)):
		return false
	if id == "casino":
		await _walk(level, Vector2(-4.0, 88.0))
	await _walk(level, Vector2(0, 91))
	return Game.completed.has(id)

func _fight(level, enemy, kind: String) -> bool:
	var p = level.player
	for i in 3200:
		if not is_instance_valid(enemy) or enemy.hp <= 0:
			_release()
			return true
		var delta: Vector3 = enemy.global_position - p.global_position
		var flat := Vector3(delta.x, 0, delta.z)
		var distance := flat.length()
		if distance > 0.04:
			_face(p, flat)
		var stop_distance := 1.45 if kind == "bed" else 1.25
		var can_hit: bool = kind != "bed" or enemy.state == enemy.State.TIRED
		if kind == "bed" and not can_hit and distance < 2.6:
			_action("move_back", 1.0)
			_action("move_forward", 0.0)
		else:
			_action("move_back", 0.0)
			_action("move_forward", float(distance > stop_distance and can_hit))
		_action("attack", float(can_hit and distance < 2.15 and i % 15 == 0))
		_action("heal", float(p.hp < 75.0))
		_action("ult", float(level.level_id == "heaven" and level._heaven_phase == 2 and not p.is_gnome and p.ult >= 100 and i % 8 == 0))
		_action("dodge", float(kind == "bed" and enemy.state == enemy.State.SLAM and (i % 27 == 0)))
		await _frame()
	_release()
	print("FIGHT_FAIL ", level.level_id, " target=", enemy.global_position, " position=", p.global_position, " boss hp=", enemy.hp, " hp=", p.hp, " weapon=", Game.weapon)
	return false

func _race(level) -> bool:
	var car = level.player_car
	for i in 11800:
		if not is_instance_valid(level):
			return false
		if level._state == "done":
			_release()
			print("RACE_CLEAR ", level.race_id, " place=", level._finish_order.find(car) + 1, " seconds=", level._race_time)
			return Game.completed.has(level.race_id)
		if level._state == "race":
			RaceDriver.drive(level, i)
		await _frame()
	_action("reset", 0.0)
	print("RACE_FAIL ", level.race_id, " progress=", car.progress, " len=", level.track_len, " speed=", car.speed)
	return false

func _apartment(level) -> bool:
	for v in [Vector2(2.45,2.43),Vector2(2.45,4.2),Vector2(2.52,10.32),Vector2(2.45,2.48),Vector2(0.95,2.40),Vector2(0.95,0.18),Vector2(2.15,-0.09),Vector2(4.35,-0.09)]:
		if not await _walk(level, v):
			return false
	for i in 1200:
		if not is_instance_valid(level._wave_barrier):
			break
		var e = _room_enemy(level.player)
		if e and i % 18 == 0:
			var d: Vector3 = e.position - level.player.position
			_face(level.player, d)
			_action("move_forward", float(d.length() > 1.25))
			_action("attack", 1.0)
		else:
			_action("attack", 0.0)
		_action("heal", float(level.player.hp < 78.0))
		await _frame()
	_release()
	for v in [Vector2(5.65,-1.4), Vector2(6.96,-2.52)]:
		if not await _walk(level,v):
			return false
	if not await _jump_to(level, Vector2(7.0, -3.88)):
		return false
	if not level._has_keys:
		print("KEYS_FAIL ",level.player.position)
		return false
	for v in [Vector2(5.6,-1.5),Vector2(4.35,-0.08),Vector2(2.1,-0.08),Vector2(0.0,0.5)]:
		if not await _walk(level,v):
			return false
	if not await _fight(level, level.boss, "bed"):
		return false
	for v in [Vector2(2.45,2.45),Vector2(2.45,10.5),Vector2(2.45,14.25),Vector2(7.7,14.25),Vector2(7.7,11.7),Vector2(2.6,11.7),Vector2(2.6,14.25),Vector2(7.7,14.25),Vector2(7.7,11.7),Vector2(2.6,11.7),Vector2(1.5,14.4)]:
		if Game.completed.has("apartment"):
			break
		if not await _walk(level,v,300,0.25):
			return false
	return Game.completed.has("apartment")

func _room_enemy(p):
	var closest: float = INF
	var best
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.position.x >= 3.8 and e.position.z >= -4.3 and e.position.z < 3 and e.position.y > -0.4:
			var dist: float = e.position.distance_to(p.position)
			if dist < closest:
				best = e
				closest = dist
	return best

func _yard(level) -> bool:
	for v in [Vector2(0,-12),Vector2(0,12),Vector2(0,19)]:
		if not await _walk(level,v,780):
			return false
	if not await _fight(level,level.boss,"apashka"):
		return false
	for child in level.get_children():
		if child.get_script() == load("res://scripts/objects/weapon_pickup.gd"):
			await _walk(level,Vector2(child.position.x, child.position.z),200,0.30)
			break
	for v in [Vector2(0,27.5),Vector2(0,44),Vector2(0,63.0)]:
		if not await _walk(level,v,450):
			return false
	for i in 5:
		if level._ambush_left <= 0:
			break
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.position.z > 62.0 and e.position.z < 79.0:
				if not await _fight(level,e,"normis"):
					return false
				break
	for v in [Vector2(0,94), Vector2(0,105),Vector2(0,121),Vector2(1.0,132),Vector2(0,143),Vector2(0,146)]:
		if Game.completed.has("yard"):
			break
		if not await _walk(level,v,470):
			return false
	return Game.completed.has("yard")
