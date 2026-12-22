extends Control
## Мини-карта: круглая, вращается вместе с камерой. Подложка — снимок уровня сверху
## (делается один раз при загрузке, поэтому почти ничего не стоит по FPS).
## Значки: Тома (стрелка), враги (красные точки), боссы (череп), золотые Bueno (звёзды),
## предметы (бирюзовые ромбы), цели уровня (зелёные флажки, группа "map_objective").
## M / крестовина ↓ — большая карта.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

var level: Node3D
var player: Node3D
var radius := 112.0
var view_m := 30.0             # сколько метров от центра до края круга
var big := false

var _tex: Texture2D
var _rect := Rect2()           # область мира (x, z), которую покрывает снимок
var _t := 0.0
var _font: Font


func setup(lv: Node3D, pl: Node3D) -> void:
	level = lv
	player = pl
	_font = UIStyle.font(800)
	var r: Rect2 = lv.get("map_rect") if lv.get("map_rect") else Rect2()
	if r.size == Vector2.ZERO:
		return
	# снимок — квадрат вокруг центра области
	var side := maxf(r.size.x, r.size.y)
	var c := r.get_center()
	_rect = Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side))
	view_m = clampf(side * 0.22, 14.0, 34.0)
	if DisplayServer.get_name() != "headless":
		_snapshot(float(lv.get("map_height")) if lv.get("map_height") else 60.0)


func _snapshot(height: float) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.world_3d = level.get_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = _rect.size.x
	cam.set_cull_mask_value(20, false)
	cam.near = 0.05
	cam.far = height + 80.0
	cam.position = Vector3(_rect.get_center().x, height, _rect.get_center().y)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.current = true
	# своё окружение без тумана — иначе с высоты всё в дымке
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.1, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	cam.environment = env
	vp.add_child(cam)
	add_child(vp)
	# на снимке не должно быть Томы, врагов и предметов
	var hidden: Array = []
	for g in ["player", "enemies", "bosses", "pickups", "collectibles"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and n.visible:
				n.visible = false
				hidden.append(n)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	for n in hidden:
		if is_instance_valid(n):
			n.visible = true
	vp.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBA8)
	# немного «картографии»: приглушаем и делаем тёмную рамку (за ней — пустота)
	img.adjust_bcs(1.0, 1.15, 1.25)
	var w := img.get_width()
	var dark := Color(0.13, 0.1, 0.22)
	for i in w:
		for k in 3:
			img.set_pixel(i, k, dark)
			img.set_pixel(i, w - 1 - k, dark)
			img.set_pixel(k, i, dark)
			img.set_pixel(w - 1 - k, i, dark)
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _basis() -> Array:
	## [right, forward] камеры в плоскости XZ
	var yaw: float = player.cam_yaw if player else 0.0
	if big:
		return [Vector2(1, 0), Vector2(0, -1)]
	return [Vector2(cos(yaw), -sin(yaw)), Vector2(-sin(yaw), -cos(yaw))]


func _to_screen(world: Vector3, center: Vector2, ppm: float, b: Array) -> Vector2:
	var origin := Vector2(player.global_position.x, player.global_position.z) if not big else _rect.get_center()
	var d := Vector2(world.x, world.z) - origin
	return center + Vector2(d.dot(b[0]), -d.dot(b[1])) * ppm


func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	var b := _basis()
	var center := size / 2.0
	var r := radius
	var ppm := r / view_m
	if big:
		r = minf(size.x, size.y) * 0.46
		ppm = (r * 2.0) / maxf(_rect.size.x, 1.0)
	var ink := UIStyle.INK
	if big:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.03, 0.14, 0.7))
	# рамка
	draw_circle(center + Vector2(0, 6), r + 9, Color(ink, 0.5))
	draw_circle(center, r + 9, ink)
	draw_circle(center, r + 4, UIStyle.TIFFANY)
	draw_circle(center, r, Color(0.13, 0.1, 0.22))
	# подложка: многоугольник-круг с UV в текстуре снимка
	if _tex:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var origin := Vector2(player.global_position.x, player.global_position.z) if not big else _rect.get_center()
		for i in 64:
			var a := TAU * i / 64.0
			var s := Vector2(cos(a), sin(a)) * r
			pts.append(center + s)
			var m := s / ppm
			var world: Vector2 = origin + b[0] * m.x - b[1] * m.y
			uvs.append((world - _rect.position) / _rect.size)
		draw_colored_polygon(pts, Color(1, 1, 1, 0.95), uvs, _tex)
	# значки
	for n in get_tree().get_nodes_in_group("pickups"):
		_icon(n, "pickup", center, ppm, b, r)
	for n in get_tree().get_nodes_in_group("collectibles"):
		if n.get("golden"):
			_icon(n, "golden", center, ppm, b, r)
	for n in get_tree().get_nodes_in_group("map_objective"):
		_icon(n, "objective", center, ppm, b, r)
	for n in get_tree().get_nodes_in_group("enemies"):
		_icon(n, "enemy", center, ppm, b, r)
	for n in get_tree().get_nodes_in_group("bosses"):
		if not n.get("dead") and n.get("state") != 6:
			_icon(n, "boss", center, ppm, b, r)
	# Тома
	var bf: Vector3 = -player._body.global_transform.basis.z
	var bf2 := Vector2(bf.x, bf.z)
	var dir := Vector2(bf2.dot(b[0]), -bf2.dot(b[1])).normalized()
	var p := _to_screen(player.global_position, center, ppm, b)
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([p + dir * 13, p - dir * 8 + side * 9, p - dir * 4, p - dir * 8 - side * 9])
	var tri_o := PackedVector2Array([p + dir * 17, p - dir * 11 + side * 12, p - dir * 6, p - dir * 11 - side * 12])
	draw_colored_polygon(tri_o, ink)
	draw_colored_polygon(tri, UIStyle.PINK)
	# север
	var n2 := Vector2(0, -1)
	var north := Vector2(n2.dot(b[0]), -n2.dot(b[1])).normalized()
	var np := center + north * (r + 2)
	draw_circle(np, 14, ink)
	draw_circle(np, 11, UIStyle.YELLOW)
	draw_string(_font, np + Vector2(-7, 6), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)


func _icon(n: Node, kind: String, center: Vector2, ppm: float, b: Array, r: float) -> void:
	var n3 := n as Node3D
	if n3 == null or not n3.is_inside_tree() or not n3.visible and kind != "boss":
		return
	var p := _to_screen(n3.global_position, center, ppm, b)
	var off := p - center
	var ink := UIStyle.INK
	if off.length() > r - 10:
		if kind != "boss" and kind != "objective":
			return
		p = center + off.normalized() * (r - 10)       # важное — прижимаем к краю
	match kind:
		"enemy":
			draw_circle(p, 6.5, ink)
			draw_circle(p, 4.5, UIStyle.RED)
		"pickup":
			var d := PackedVector2Array([p + Vector2(0, -7), p + Vector2(6, 0), p + Vector2(0, 7), p + Vector2(-6, 0)])
			draw_colored_polygon(d, UIStyle.TIFFANY)
			draw_polyline(d + PackedVector2Array([d[0]]), ink, 2.0)
		"golden":
			_star(p, 8.0, UIStyle.YELLOW)
		"objective":
			var pulse := 1.0 + 0.15 * sin(_t * 5.0)
			draw_circle(p, 10 * pulse, ink)
			draw_circle(p, 7 * pulse, UIStyle.GREEN)
			draw_circle(p, 2.5, ink)
		"boss":
			var s := 1.0 + 0.12 * sin(_t * 6.0)
			draw_circle(p, 15 * s, ink)
			draw_circle(p, 12 * s, UIStyle.RED)
			# череп
			draw_circle(p + Vector2(0, -2), 7, UIStyle.CREAM)
			draw_rect(Rect2(p + Vector2(-4, 2), Vector2(8, 5)), UIStyle.CREAM)
			draw_circle(p + Vector2(-2.6, -2.5), 1.9, ink)
			draw_circle(p + Vector2(2.6, -2.5), 1.9, ink)
			draw_line(p + Vector2(-1.5, 4), p + Vector2(-1.5, 7), ink, 1.2)
			draw_line(p + Vector2(1.5, 4), p + Vector2(1.5, 7), ink, 1.2)


func _star(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, UIStyle.INK, 2.0)
