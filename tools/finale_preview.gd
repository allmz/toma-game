extends "res://tests/play_campaign.gd"
## Plays the actual ending from the mountain clinic approach with an isolated save.
## Add -- --record-finale with Godot movie mode to drive the playable segments.

var _clips: Array[String] = []


func _run() -> void:
	reparent(get_tree().root)
	Game.persist_progress = false
	Game.reset_progress()
	Game.practice_mode = false
	for info in Game.LEVELS:
		if info.id == "medeu":
			break
		Game.completed[info.id] = true
	Game.completed["race_medeu"] = true
	Game.give_item("sweatshirt")
	Game.bueno = 80
	seed(701)
	_story_mode = true

	var loading := CanvasLayer.new()
	loading.layer = 45
	add_child(loading)
	var black := ColorRect.new()
	black.color = Color.BLACK
	loading.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var previous := get_tree().current_scene
	Game.start_level("medeu")
	var medeu = await _scene_after(previous)
	if not is_instance_valid(medeu) or not medeu.get("story"):
		_fail_preview("The clinic did not load.")
		return
	medeu._boss_down = true
	medeu._boss.queue_free()
	medeu._open_arena_exit()
	var checkpoint := Vector3(0, medeu._ground_y(84.0) + .85, 84.0)
	medeu.player.position = checkpoint
	medeu.player.velocity = Vector3.ZERO
	medeu.player.set_checkpoint(checkpoint)
	await _wait(10)
	loading.queue_free()

	if "--record-finale" not in OS.get_cmdline_user_args():
		print("FINALE_READY ", medeu.route_id, " ", medeu.player.global_position)
		queue_free()
		return

	if not await _walk(medeu, Vector2(0, 91)):
		_fail_preview("The clinic entrance was blocked.")
		return
	var heaven = await _scene_after(medeu)
	if not is_instance_valid(heaven) or heaven.route_id != "heaven":
		_fail_preview("The sleep scene did not lead to Heaven.")
		return
	for frame in 480:
		if heaven.player.controls_enabled:
			break
		await _frame()
	if not heaven.player.controls_enabled:
		_fail_preview("Heaven did not return control to Toma.")
		return

	if not await _route(heaven):
		_fail_preview("The Heaven encounter did not complete.")
		return
	var menu := await _scene_after(heaven)
	if not is_instance_valid(menu) or not Game.completed.has("heaven"):
		_fail_preview("The post-credits scene did not complete.")
		return
	var expected := ["trash", "bed", "goodnight", "next_sleep", "heaven", "arch", "guards", "gnome", "god", "morning", "awake", "last_toma"]
	if _clips != expected:
		_fail_preview("Voice playback order: " + str(_clips))
		return
	print("FINALE_OK ", _clips)
	get_tree().quit()


func _frame() -> void:
	while true:
		await get_tree().physics_frame
		var scene := get_tree().current_scene
		var story = scene.get("story") if is_instance_valid(scene) else null
		if story and story._on_screen and story._audio.stream:
			var id: String = story._audio.stream.resource_path.get_file().get_basename()
			if _clips.is_empty() or _clips.back() != id:
				_clips.append(id)
				print("FINALE_VOICE ", id)
		if not get_tree().paused:
			break
	elapsed_frames += 1


func _fail_preview(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)
