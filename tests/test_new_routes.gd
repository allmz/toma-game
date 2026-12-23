extends Node
## Проверка загрузки новых маршрутов и открытия выхода после победы.
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")

var fails := 0


func _ready() -> void:
	Game.persist_progress = false
	Game.reset_progress()
	var toma := RiggedCharacter.new("toma")
	add_child(toma)
	await _frames(3)
	for clip in ["roll", "crouch_idle", "crouch_walk", "samba"]:
		_check("toma " + clip, toma.has_anim(clip))
	toma.queue_free()
	await _frames(2)
	for id in ["loans", "turan", "mall", "pc_club", "basketball", "casino", "karaoke", "concert", "medeu", "heaven"]:
		var scene: PackedScene = load(Game.level_info(id).scene)
		_check(id + " scene", scene != null)
		if scene == null: continue
		var lvl = scene.instantiate()
		add_child(lvl)
		await _frames(12)
		_check(id + " player", is_instance_valid(lvl.player))
		_check(id + " boss", is_instance_valid(lvl._boss) and lvl._boss.hp >= 29.0)
		var mobs := get_tree().get_nodes_in_group("enemies").filter(func(enemy): return enemy != lvl._boss)
		_check(id + " styled, stronger mobs", mobs.size() == 3 and mobs.all(func(enemy):
			return enemy.visual_scene != null and enemy.max_hp >= 9.0 and enemy.damage >= 14.0 and enemy._limbs.size() >= 2))
		if id == "loans":
			_check("collector rig", is_instance_valid(lvl._boss._rig) and lvl._boss._rig.has_anim("walk") and lvl._boss._rig.has_anim("box_01"))
			lvl.player.global_position = Vector3(0, 0.9, 64)
			lvl._start_boss(lvl.player)
			lvl._call_cooldown = 0.01
			await _frames(3)
			_check("collector call attack", lvl._call_cooldown > 4.0)
		_check(id + " gate", is_instance_valid(lvl._gate))
		if id == "turan":
			for z in [10.0, 29.0, 10.0, 48.0]:
				lvl.player.position = Vector3(3.5, 0.9, z)
				await _frames(4)
			_check("visiting each Turan hall counts once", lvl._lecture_index == 3)
			_check("Turan boss route is marked", lvl._arena_objective.visible and not lvl._lecture_indicator.visible)
		if lvl.ARENA_VOICES.has(id):
			lvl.player.position = Vector3(0, lvl._ground_y(68) + 1.0, 64)
			lvl._start_boss(lvl.player)
			for take in [1, 2, 1]:
				lvl.barks.stop()
				lvl._taunt_in = 0.0
				await _frames(2)
				var sound: AudioStream = lvl.barks._voice.stream
				var path := "/%s_taunt_%d.mp3" % [lvl.ARENA_VOICES[id], take]
				_check(id + " plays taunt " + str(take), sound != null and sound.resource_path.ends_with(path))
		if id == "heaven":
			lvl._start_boss(lvl.player)
			lvl._boss.take_hit(Vector3.ZERO, 100.0)
			lvl._boss.take_hit(Vector3.ZERO, 100.0)
			var last_phase_hp: float = lvl._boss.hp
			lvl._boss.take_hit(Vector3.ZERO, 100.0)
			_check("heaven final phase requires gnome", lvl._heaven_phase == 2 and lvl._boss.hp == last_phase_hp)
			lvl.player._toggle_gnome()
			_check("heaven gnome available", lvl.player.is_gnome)
			lvl.player.global_position = lvl._boss.global_position + Vector3(0, -0.5, -1.2)
			lvl.player.attack()
			_check("heaven gnome attack works", lvl._boss.hp < last_phase_hp)
		lvl._boss.take_hit(Vector3.ZERO, 100.0)
		await _frames(30)
		_check(id + " gate opens", not is_instance_valid(lvl._gate))
		lvl.player.global_position = Vector3(0, lvl._ground_y(91) + 1.0, 91)
		await _frames(4)
		_check(id + " exit completes stage", Game.completed.has(id))
		if id == "basketball":
			_check("basketball becomes available in inventory", Game.item_count("basketball") == 1)
		lvl.queue_free()
		await _frames(3)
	for path in [Game.level_info("race_koktobe").scene, Game.MEDEU_RACE_SCENE]:
		var race: PackedScene = load(path)
		_check(path + " scene", race != null)
		if not race:
			continue
		var lvl = race.instantiate()
		add_child(lvl)
		await _frames(5)
		_check(lvl.race_id + " track", lvl.track_len > 100.0)
		_check(lvl.race_id + " cars", lvl.cars.size() == 6)
		var ridges := get_tree().get_nodes_in_group("race_ridges")
		_check(lvl.race_id + " ridges clear the road", not ridges.is_empty() and ridges.all(func(ridge):
			return lvl._road_distance(ridge.position) >= lvl.ROAD_W * 0.5 + ridge.get_meta("footprint")))
		lvl.queue_free()
		await _frames(3)
	var court = load(Game.level_info("basketball").scene).instantiate()
	add_child(court)
	await _frames(15)
	var health: float = court._boss.hp
	court.player.global_position = Vector3(0, 0.85, 66.6)
	court.player.cam_yaw = PI
	Game.give_item("basketball")
	court.player.attack()
	await _frames(30)
	_check("basketball reward leaves sword equipped", Game.weapon == Game.SWORD and Game.item_count("basketball") == 1)
	_check("the sword damages the boss", court._boss.hp < health)
	court.queue_free()
	print("FAILS=", fails)
	get_tree().quit(fails)


func _frames(count: int) -> void:
	for i in count: await get_tree().physics_frame


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: fails += 1
