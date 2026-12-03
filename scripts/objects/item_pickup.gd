extends Area3D
## Предмет на земле (материалы для крафта, семки, ключи…). Подбирается при касании → в инвентарь.

var item_id := "tape"
var count := 1
var _t := 0.0
var _vis: Node3D
var _taken := false


func _ready() -> void:
	add_to_group("pickups")
	monitoring = true
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.75
	cs.shape = sh
	add_child(cs)
	_vis = Node3D.new()
	_vis.position.y = 0.35
	add_child(_vis)
	var path := "res://assets/models/items/%s.glb" % item_id
	if ResourceLoader.exists(path):
		var inst: Node3D = load(path).instantiate()
		inst.scale = Vector3.ONE * (1.6 if item_id in ["tape", "nails", "bolts", "seeds", "keys", "vaka"] else 0.9)
		inst.rotation_degrees.x = -20.0
		_vis.add_child(inst)
	# мягкое свечение под предметом, чтобы было видно издалека
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	halo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _halo_tex()
	m.albedo_color = Color(0.5, 0.95, 1.0, 0.8)
	halo.material_override = m
	halo.rotation_degrees.x = -90
	halo.position.y = 0.03
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	body_entered.connect(_on_body_entered)


static var _halo: ImageTexture


static func _halo_tex() -> ImageTexture:
	if _halo:
		return _halo
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n / 2.0, y - n / 2.0).length() / (n / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_halo = ImageTexture.create_from_image(img)
	return _halo


func _process(delta: float) -> void:
	_t += delta
	_vis.rotation.y += delta * 1.6
	_vis.position.y = 0.35 + sin(_t * 2.4) * 0.08


func _on_body_entered(body: Node) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	Game.add_item(item_id, count)
	var title: String = Game.ITEMS.get(item_id, {}).get("name", item_id)
	if body.has_signal("message"):
		body.message.emit("+ %s%s  [Tab — инвентарь]" % [title, (" ×%d" % count) if count > 1 else ""])
	var tw := create_tween().set_parallel()
	tw.tween_property(_vis, "scale", Vector3.ONE * 0.01, 0.25)
	tw.tween_property(_vis, "position:y", 1.4, 0.25)
	tw.chain().tween_callback(queue_free)
