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
	Game.persist_progress = false
	Game.reset_progress()
	var which := OS.get_cmdline_user_args()
	if which.is_empty() or "apartment" in which: await test_apartment()
	if which.is_empty() or "yard" in which: await test_yard()
	if which.is_empty() or "race" in which: await test_race()
	if which.is_empty() or "koktobe" in which: await test_race("race_koktobe")
	if which.is_empty() or "medeu" in which: await test_race("race_medeu")
	if which.is_empty() or "combat" in which: await test_combat()
	if which.is_empty() or "menu" in which: await test_menu()
	if is_instance_valid(lvl):
		lvl.queue_free()
		await frames(12)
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
	if roach:
		var before: float = p.hp
		roach.global_position = p.global_position + Vector3(0.64, -0.55, 0)
		roach._calm = 0.0
		await frames(90)
		check("tutorial cockroach cannot harm Toma", is_equal_approx(p.hp, before), p.hp)
	# door -> keys
	p.global_position = Vector3(2.5, 1.0, 10.3); await frames(10)
	check("keys revealed", lvl._keys_revealed)
	p.global_position = Vector3(6.6, 1.0, -1.0); await frames(10)
	check("roach ambush started", lvl._wave_started)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.x > 3.5 and e.global_position.z < 3.0:
			e.take_hit(Vector3.ZERO, 99.0)
	check("apartment stays sealed between ambush waves", is_instance_valid(lvl._wave_barrier) and not lvl._wave_barrier.is_queued_for_deletion())
	await frames(400)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.x > 3.5 and e.global_position.z < 3.0:
			e.take_hit(Vector3.ZERO, 99.0)
	await frames(30)
	check("ambush cleared", not is_instance_valid(lvl._wave_barrier), lvl._wave_left)
	p.global_position = Vector3(7.0, 2.4, -3.8); await frames(10)
	check("keys taken", lvl._has_keys)
	p.global_position = Vector3(0, 1.0, 1.0); await frames(10)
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
	# по лестнице вниз: южный марш с 3-го этажа
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	p.global_position = Vector3(2.8, 1.0, 14.25); p.velocity = Vector3.ZERO; p.cam_yaw = -PI / 2
	await frames(10)
	Input.action_press("move_forward"); await frames(110); Input.action_release("move_forward")
	check("walks down the stairs", p.global_position.y < -0.4 and p.global_position.x > 5.5, p.global_position)
	p.global_position = Vector3(1.5, -5.5, 14.3); await frames(10)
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
	check("pickup keeps the sword", Game.weapon == Game.SWORD and Game.item_count("stick") == 1, Game.weapon)
	# засада в гаражах
	p.global_position = Vector3(0, 1.2, 64); await frames(10)
	check("garage ambush", lvl._ambush_started and lvl._ambush_walls.size() == 2)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.z > 60 and e.global_position.z < 80:
			e.take_hit(Vector3.ZERO, 99.0)
	await frames(20)
	check("ambush cleared", lvl._ambush_left == 0 and not is_instance_valid(lvl._ambush_walls[0]))
	# стройка: первое перекрытие стоит
	p.global_position = Vector3(-8.0, 5.0, 118.0); p.velocity = Vector3.ZERO; await frames(40)
	check("construction slab", p.is_on_floor() and p.global_position.y > 3.5, p.global_position)
	p.global_position = Vector3(0, 1.2, 146.0); await frames(10)
	check("yard completed", Game.completed.has("yard"))

func test_race(id := "race_alfarabi") -> void:
	print("--- ", id)
	await load_level(Game.MEDEU_RACE_SCENE if id == "race_medeu" else Game.level_info(id).scene)
	var pc = lvl.player_car
	await frames(240)
	check("countdown over", lvl._state == "race", lvl._state)
	Input.action_press("move_forward"); await frames(120)
	check("player car accelerates", pc.speed > 25.0, pc.speed)
	Input.action_release("move_forward")
	# let AI drive the player car too, fast forward
	pc.is_ai = true; pc.ai_speed = 38.0
	var t := 0
	while lvl._state == "race" and t < 60*120:
		await frames(60); t += 60
	check("race finished", lvl._state == "done", "t=%d order=%s" % [t, lvl._finish_order.map(func(c): return c.driver_name)])
	check("finish unlocks the next stage", Game.completed.has(id))
	var bots_progress = lvl.cars.filter(func(c): return c.is_ai).map(func(c): return int(c.progress))
	print("track_len=", int(lvl.track_len), " bots=", bots_progress, " time=", lvl._race_time)
	check("bots drove >1 lap", bots_progress.min() > lvl.track_len, bots_progress)

func test_combat() -> void:
	print("--- combat")
	await load_level("res://scenes/level_02_yard.tscn")
	var p = lvl.player
	p.global_position = Vector3(0, 1.0, -18); p.velocity = Vector3.ZERO
	await frames(10)
	# перекат: неуязвимость
	p.start_roll()
	await frames(3)
	var hp0 = p.hp
	p.take_damage(30.0, Vector3.FORWARD)
	check("roll i-frames", p.hp == hp0 and p.rolling, p.hp)
	await frames(90)
	check("roll ends", not p.rolling)
	p.take_damage(10.0, Vector3.FORWARD)
	check("damage after roll", p.hp < hp0, p.hp)
	# лечение за Bueno
	Game.bueno = 5
	p.hp = 50.0
	p._heal_cd = 0.0
	p.try_heal()
	check("heal spends bueno", Game.bueno == 4 and p.hp > 50.0, "%d %s" % [Game.bueno, p.hp])
	# гном неуязвим
	check("gnome is charged from spawn", p.ult == 100.0)
	p._toggle_gnome()
	var hp1 = p.hp
	p._hurt_cd = 0.0
	p.take_damage(20.0, Vector3.FORWARD)
	check("gnome invulnerable", p.hp == hp1)
	p._force_exit_gnome()
	await frames(40)
	# супер-ульта: 20% от макс. HP врага
	var e = lvl.add_normis(p.global_position + Vector3(2.0, 0, 0), "", Color(0.2, 0.25, 0.5))
	e.hp = 10.0; e.max_hp = 10.0
	e._calm = 99.0
	await frames(5)
	p.try_super()
	check("dance started", p.dancing)
	check("super uses samba", p.model._locked == "samba")
	await frames(400)
	check("dance finished", not p.dancing and p.controls_enabled)
	check("dance dealt 20% max hp", is_equal_approx(e.hp, 8.0), e.hp)
	p.try_super()
	check("can dance again immediately", p.dancing)
	check("dance plays Toma's new voice", lvl.barks._voice.stream.resource_path.ends_with("/dance_toma.mp3"))
	p.try_super()
	check("pressing dance again cancels it", not p.dancing and p.controls_enabled)
	p.try_super()
	p._hurt_cd = 0.0
	p.take_damage(10.0, Vector3.FORWARD)
	check("taking damage cancels dance", not p.dancing and p.controls_enabled)
	# крафт
	Game.add_item("stick", 1); Game.add_item("nails", 5); Game.add_item("tape", 1)
	check("can craft nail stick", Game.can_craft("nail_stick"))
	check("craft nail stick", Game.craft("nail_stick") and Game.item_count("nail_stick") == 1 and Game.item_count("nails") == 0)
	# босс: уровень опасности
	check("boss tiers", lvl.boss.TIER == "ОПАСНЫЙ" and lvl.boss.max_hp > 10.0)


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
	var unlocked := Game.LEVELS.filter(func(level: Dictionary) -> bool: return Game.is_unlocked(level.id))
	check("phone shows unlocked levels", enabled == unlocked.size(), enabled)
	Game.reset_progress()
	check("campaign opens at apartment", Game.is_unlocked("apartment") and not Game.is_unlocked("yard"))
	Game.complete_level("apartment")
	check("campaign unlocks next stage", Game.is_unlocked("yard") and not Game.is_unlocked("loans"))
