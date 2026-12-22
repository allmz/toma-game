extends Node
## Проверка загрузки новых маршрутов и открытия выхода после победы.
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")

var fails := 0


func _ready() -> void:
	var toma := RiggedCharacter.new("toma")
	add_child(toma)
	await _frames(3)
	for clip in ["roll", "crouch_idle", "crouch_walk"]:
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
		_check(id + " boss", is_instance_valid(lvl._boss) and lvl._boss.hp > 0)
		if id == "loans":
			_check("collector rig", is_instance_valid(lvl._boss._rig) and lvl._boss._rig.has_anim("walk") and lvl._boss._rig.has_anim("box_01"))
			lvl.player.global_position = Vector3(0, 0.9, 64)
			lvl._start_boss(lvl.player)
			lvl._call_cooldown = 0.01
			await _frames(3)
			_check("collector call attack", lvl._call_cooldown > 4.0)
		_check(id + " gate", is_instance_valid(lvl._gate))
		if id == "turan":
			_check("turan lecture gate", is_instance_valid(lvl._lecture_gate))
			for z in [10.0, 29.0, 48.0]:
				lvl.player.position = Vector3(0, 0.9, z)
				lvl._lecture_time = 3.49
				await _frames(3)
			_check("turan lectures complete", lvl._lecture_index == 3 and not is_instance_valid(lvl._lecture_gate))
		lvl._boss.take_hit(Vector3.ZERO, 100.0)
		await _frames(3)
		_check(id + " gate opens", not is_instance_valid(lvl._gate))
		lvl.queue_free()
		await _frames(3)
	var race: PackedScene = load(Game.level_info("race_koktobe").scene)
	_check("koktobe scene", race != null)
	if race:
		var lvl = race.instantiate()
		add_child(lvl)
		await _frames(5)
		_check("koktobe track", lvl.track_len > 100.0)
		_check("koktobe cars", lvl.cars.size() == 6)
		lvl.queue_free()
	print("FAILS=", fails)
	get_tree().quit(fails)


func _frames(count: int) -> void:
	for i in count: await get_tree().physics_frame


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: fails += 1
