extends Node

var fails := 0
var lvl

func check(name: String, ok: bool, info = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + "  " + str(info))
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func tap(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)

func load_level(path: String) -> void:
	if lvl:
		lvl.queue_free()
		await frames(3)
	lvl = load(path).instantiate()
	add_child(lvl)
	await frames(30)

func _ready() -> void:
	Game.reset_progress()
	var which := OS.get_cmdline_user_args()
	if which.is_empty() or "apartment" in which: await test_apartment()
	if which.is_empty() or "yard" in which: await test_yard()
	if which.is_empty() or "race" in which: await test_race()
	if which.is_empty() or "menu" in which: await test_menu()
	print("FAILS=", fails)
	get_tree().quit(fails)

func test_apartment() -> void:
	print("--- apartment")
	await load_level("res://scenes/level_01_apartment.tscn")
	var p = lvl.player
	check("player on floor", p.is_on_floor(), p.global_position)
	Input.action_press("move_forward"); await frames(40); Input.action_release("move_forward")
	check("player walks", p.global_position.z < 1.4, p.global_position)
	# cockroach fight in kitchen
	var roach = null
	for c in lvl.get_children():
		if c.is_in_group("enemies"): roach = c; break
	check("roach exists", roach != null)
	# door -> keys
	p.global_position = Vector3(2.5, 1.0, 10.3); await frames(10)
	check("keys revealed", lvl._keys_revealed)
	p.global_position = Vector3(1.32, 1.0, -2.0); await frames(10)
	check("boss awake", lvl.boss.state != 0, lvl.boss.state)
	# move far and idle: suction should pull
	p.global_position = Vector3(0, 1.0, 2.6); p.velocity = Vector3.ZERO
	lvl.boss._set_state(lvl.boss.State.SUCK)
	var z0 = p.global_position.z
	await frames(40)
	check("suction pulls toward bed", p.global_position.z < z0 - 0.5, p.global_position)
	# pillows
	lvl.boss._set_state(lvl.boss.State.PILLOWS)
	p.global_position = Vector3(0, 1.0, 2.2); await frames(120)
	var hp_after = p.hp
	check("pillows/suction hurt", hp_after < 100.0, hp_after)
	# fight: tired, punch
	var hits := 0
	while lvl.boss.hp > 0 and hits < 40:
		lvl.boss._set_state(lvl.boss.State.TIRED)
		p.global_position = Vector3(0, 1.0, 0.55); p.velocity = Vector3.ZERO
		p._body.rotation.y = 0.0
		await frames(2)
		p._attack_cd = 0
		p.attack()
		hits += 1
		await frames(14)
	check("bed defeated by punches", lvl.boss.state == lvl.boss.State.DEAD, "hits=%d hp=%s" % [hits, lvl.boss.hp])
	await frames(10)
	check("door removed", not is_instance_valid(lvl._door) or lvl._door.is_queued_for_deletion())
	p.global_position = Vector3(2.5, 1.0, 12.0); await frames(5)
	Input.action_press("move_right") ; await frames(5); Input.action_release("move_right")
	p.global_position = Vector3(3.5, 1.0, 13.8); await frames(10)
	check("apartment completed", Game.completed.has("apartment"))

func test_yard() -> void:
	print("--- yard")
	await load_level("res://scenes/level_02_yard.tscn")
	var p = lvl.player
	check("yard player on floor", p.is_on_floor(), p.global_position)
	# gnome under car golden
	var g0 = Game.golden.size()
	p.ult = 100; await tap("ult"); await frames(3)
	check("gnome", p.is_gnome)
	p.global_position = Vector3(10, 0.4, -3.5); p.velocity = Vector3.ZERO; p.cam_yaw = 0
	Input.action_press("move_forward"); await frames(40); Input.action_release("move_forward")
	check("golden under car collected", Game.golden.size() > g0, p.global_position)
	p._force_exit_gnome()
	# pipe grind
	var rail = get_tree().get_nodes_in_group("rails")[0]
	var rp = rail.to_global(rail.curve.sample_baked(rail.curve.get_baked_length() * 0.6))
	p.global_position = rp + Vector3(0, 0.8 + 0.3, 0); p.velocity = Vector3(0, -2, 3)
	await frames(5)
	check("grind on pipe", p.grinding, p.global_position)
	await frames(60)
	await tap("jump"); await frames(60)
	# boss
	if p.grinding: p._end_grind(Vector3.ZERO)
	p._grind_cooldown = 2.0
	p.global_position = Vector3(0, 1.2, 20); await frames(10)
	check("apashka active", lvl.boss.active)
	var hits := 0
	while is_instance_valid(lvl.boss) and not lvl.boss.dead and hits < 40:
		var b = lvl.boss
		p.global_position = b.global_position + Vector3(0, 0.0, 1.3)
		p.velocity = Vector3.ZERO
		p._body.rotation.y = 0.0
		await frames(2)
		p._attack_cd = 0
		p.attack()
		hits += 1
		await frames(14)
	check("apashka defeated", is_instance_valid(lvl.boss) and lvl.boss.dead, "hits=%d" % hits)
	await frames(5)
	var stick = null
	for c in lvl.get_children():
		if c.get_script() == load("res://scripts/objects/weapon_pickup.gd"): stick = c
	check("stick dropped", stick != null)
	if stick:
		p.global_position = stick.global_position + Vector3(0, 0.5, 0); await frames(8)
	check("weapon is stick", Game.weapon == "stick", Game.weapon)
	p.global_position = Vector3(0, 1.2, 33.5); await frames(10)
	check("yard completed", Game.completed.has("yard"))

func test_race() -> void:
	print("--- race")
	await load_level("res://scenes/race_01_alfarabi.tscn")
	var pc = lvl.player_car
	await frames(240)
	check("countdown over", lvl._state == "race", lvl._state)
	Input.action_press("move_forward"); await frames(120)
	check("player car accelerates", pc.speed > 25.0, pc.speed)
	Input.action_release("move_forward")
	# let AI drive the player car too, fast forward
	pc.is_ai = true; pc.ai_speed = 36.0
	var t := 0
	while lvl._state == "race" and t < 60*120:
		await frames(60); t += 60
	check("race finished", lvl._state == "done", "t=%d order=%s" % [t, lvl._finish_order.map(func(c): return c.driver_name)])
	var bots_progress = lvl.cars.filter(func(c): return c.is_ai).map(func(c): return int(c.progress))
	print("track_len=", int(lvl.track_len), " bots=", bots_progress, " time=", lvl._race_time)
	check("bots drove >1 lap", bots_progress.min() > lvl.track_len, bots_progress)

func test_menu() -> void:
	print("--- menu")
	if lvl: lvl.queue_free()
	await frames(3)
	lvl = load("res://scenes/menu.tscn").instantiate()
	add_child(lvl)
	await frames(5)
	lvl._open_phone()
	await frames(5)
	var enabled := 0
	for b in lvl._list.get_children():
		if b is Button and not b.disabled: enabled += 1
	check("phone shows playable levels", enabled == 3, enabled)
