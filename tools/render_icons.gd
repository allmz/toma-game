extends SceneTree
## Рендер иконок предметов и портрета Томы в assets/ui/icons/*.png (прозрачный фон).
## godot --rendering-driver vulkan -s res://tools/render_icons.gd

const ITEMS := ["sword", "tape", "nails", "bolts", "pipe_part", "seeds", "keys", "vaka", "stick", "nail_stick", "pipe", "bueno"]
const OUT := "res://assets/ui/icons/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.55, 0.7, 1.0)
	sm.sky_horizon_color = Color(1.0, 0.9, 0.95)
	sm.ground_bottom_color = Color(0.35, 0.3, 0.45)
	sm.ground_horizon_color = Color(0.9, 0.85, 0.95)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = 4
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, -35, 0)
	key.light_energy = 1.6
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_energy = 1.2
	rim.light_color = Color(0.6, 0.9, 1.0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.current = true

	var requested := OS.get_cmdline_user_args()
	for id in ITEMS:
		if not requested.is_empty() and id not in requested:
			continue
		var inst: Node3D = load("res://assets/models/items/%s.glb" % id).instantiate()
		vp.add_child(inst)
		if id in ["sword", "stick", "nail_stick", "pipe"]:
			inst.rotation_degrees = Vector3(0, 0, -45)
		elif id == "bueno":
			inst.rotation_degrees = Vector3(0, 25, 8)
		else:
			inst.rotation_degrees = Vector3(0, 30, 0)
		await process_frame
		var box := _aabb(inst)
		var c := box.get_center()
		var r := box.size.length() * 0.5
		var dir := Vector3(0.35, 0.55, 1.0).normalized()
		cam.global_position = c + dir * (r / tan(deg_to_rad(cam.fov * 0.5)) * 1.05)
		cam.look_at(c)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(OUT + id + ".png")
		print("icon ", id)
		inst.queue_free()
		await process_frame

	if not requested.is_empty() and "toma_portrait" not in requested:
		quit()
		return

	# портрет Томы
	var R = load("res://scripts/characters/rigged_character.gd")
	var t = R.new("toma")
	vp.add_child(t)
	for i in 10:
		await process_frame
	var sk: Skeleton3D = t.skeleton
	var head := sk.find_bone("mixamorig_Head")
	var hp: Vector3 = (sk.global_transform * sk.get_bone_global_pose(head)).origin
	var face := hp + Vector3(0, 0.06, 0)
	cam.fov = 30.0
	cam.global_position = face + Vector3(0.14, 0.03, -0.78)
	cam.look_at(face)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OUT + "toma_portrait.png")
	print("icon toma_portrait")
	quit()


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out
