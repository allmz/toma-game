extends Node3D
## Мультяшная девушка в пропорциях «как в Cosmic Shake»: большая голова, короткое тело,
## огромные глаза. Собирается из примитивов по пресету (см. character_presets.gd).
## Высота ~1.6 м, центр в середине капсулы (ноги на y = -0.8). Вперёд = -Z.
## API как у старой модели Томы: set_motion, punch, flash_hurt, set_gnome, set_weapon.

const Util = preload("res://scripts/core/util.gd")

var preset: Dictionary = {}

var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _torso: Node3D
var _head: Node3D
var _weapon_holder: Node3D
var _gnome_hat: MeshInstance3D
var _top_mats: Array = []
var _top_color := Color.WHITE

var _phase := 0.0
var _speed := 0.0
var _on_floor := true
var _vy := 0.0
var _punch_t := 0.0
var _punch_arm := 0
var _flash := 0.0
var _idle_t := 0.0
var _flash_on := false
var _top_orig: Array = []


# ---------------------------------------------------------------- материалы

static func _mat(c: Color, rim := 0.35, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.rim_enabled = rim > 0.0
	m.rim = rim
	m.rim_tint = 0.4
	return m


func _part(mesh: Mesh, c: Color, pos: Vector3, parent: Node3D, scl := Vector3.ONE, rot := Vector3.ZERO, rim := 0.35) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = _mat(c, rim)
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _sph(r: float, c: Color, pos: Vector3, parent: Node3D, scl := Vector3.ONE, rim := 0.35) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 32
	m.rings = 16
	return _part(m, c, pos, parent, scl, Vector3.ZERO, rim)


func _cap(r: float, h: float, c: Color, pos: Vector3, parent: Node3D, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = 32
	return _part(m, c, pos, parent, scl, rot)


func _cyl(rt: float, rb: float, h: float, c: Color, pos: Vector3, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = 24
	return _part(m, c, pos, parent, Vector3.ONE, rot)


func _torus(ri: float, ro: float, c: Color, pos: Vector3, parent: Node3D, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = ri
	m.outer_radius = ro
	m.rings = 32
	return _part(m, c, pos, parent, scl, rot)


func _box(size: Vector3, c: Color, pos: Vector3, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _part(m, c, pos, parent, Vector3.ONE, rot, 0.0)


# ---------------------------------------------------------------- сборка

func _ready() -> void:
	var p := preset
	var skin: Color = p.get("skin", Color(0.97, 0.82, 0.7))
	var hair: Color = p.get("hair", Color(0.15, 0.1, 0.07))
	var hair_tip: Color = p.get("hair_tip", hair)
	var top: Color = p.get("top_color", Color.WHITE)
	var pants: Color = p.get("pants_color", Color(0.2, 0.2, 0.25))
	var shoes: Color = p.get("shoes_color", Color(0.97, 0.97, 0.97))
	_top_color = top

	_torso = Node3D.new()
	add_child(_torso)

	# --- одежда (торс)
	var top_kind: String = p.get("top", "tee")
	var torso_r := 0.24
	match top_kind:
		"puffer":
			torso_r = 0.31
			_top_mats.append(_cap(0.31, 0.62, top, Vector3(0, -0.08, 0), _torso).mesh.material)
			for i in 3:   # стёганые полосы пуховика
				_top_mats.append(_torus(0.29, 0.325, top.darkened(0.1), Vector3(0, -0.24 + i * 0.15, 0), _torso, Vector3.ZERO, Vector3(1, 0.6, 1)).mesh.material)
			_top_mats.append(_sph(0.2, top, Vector3(0, 0.2, 0.17), _torso, Vector3(1.3, 0.8, 0.9)).mesh.material)   # капюшон
		"corset":
			_top_mats.append(_cap(0.24, 0.55, top, Vector3(0, -0.1, 0), _torso).mesh.material)
			for i in 5:
				_sph(0.018, Color(0.75, 0.75, 0.8), Vector3(0, -0.28 + i * 0.09, -0.235), _torso, Vector3.ONE, 0.0)
			_box(Vector3(0.03, 0.14, 0.03), top.darkened(0.2), Vector3(-0.12, 0.2, -0.05), _torso)
			_box(Vector3(0.03, 0.14, 0.03), top.darkened(0.2), Vector3(0.12, 0.2, -0.05), _torso)
		"puff_top":
			_top_mats.append(_cap(0.23, 0.5, top, Vector3(0, -0.08, 0), _torso).mesh.material)
			_top_mats.append(_cyl(0.24, 0.33, 0.16, top, Vector3(0, -0.32, 0), _torso).mesh.material)   # баска
		"hoodie":
			torso_r = 0.27
			_top_mats.append(_cap(0.27, 0.6, top, Vector3(0, -0.1, 0), _torso).mesh.material)
			_top_mats.append(_sph(0.19, top, Vector3(0, 0.18, 0.17), _torso, Vector3(1.3, 0.8, 0.9)).mesh.material)
			_box(Vector3(0.012, 0.16, 0.012), Color(0.95, 0.95, 0.95), Vector3(-0.06, 0.05, -0.27), _torso)
			_box(Vector3(0.012, 0.16, 0.012), Color(0.95, 0.95, 0.95), Vector3(0.06, 0.05, -0.27), _torso)
		_:   # tee / longsleeve / sweatshirt
			torso_r = 0.25
			_top_mats.append(_cap(0.25, 0.58, top, Vector3(0, -0.1, 0), _torso).mesh.material)
	if p.get("logo", "") != "":
		_box(Vector3(0.14, 0.06, 0.01), Color(0.1, 0.1, 0.1), Vector3(0, 0.0, -torso_r - 0.005), _torso)

	# --- шея и голова (большая!)
	_cyl(0.07, 0.08, 0.14, skin, Vector3(0, 0.2, 0), _torso)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.47, 0)
	_torso.add_child(_head)
	_sph(0.3, skin, Vector3.ZERO, _head, Vector3(1.0, 0.98, 0.95))
	for x in [-0.29, 0.29]:
		_sph(0.05, skin, Vector3(x, -0.02, 0), _head)
	_build_face(p, skin)
	_build_hair(p, hair, hair_tip)
	if p.get("glasses", false):
		_build_glasses(p.get("glasses_color", Color(0.12, 0.1, 0.1)))
	if p.get("hoops", false):
		for x in [-0.31, 0.31]:
			_torus(0.045, 0.055, Color(0.85, 0.85, 0.9), Vector3(x, -0.11, 0.0), _head, Vector3(0, 90, 0))
	if p.get("necklace", false):
		_torus(0.11, 0.122, Color(1.0, 0.8, 0.25), Vector3(0, 0.16, -0.04), _torso, Vector3(-65, 0, 0))

	_gnome_hat = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.26
	cone.height = 0.55
	cone.material = _mat(Color(0.9, 0.15, 0.15))
	_gnome_hat.mesh = cone
	_gnome_hat.position = Vector3(0, 0.42, 0.02)
	_gnome_hat.visible = false
	_head.add_child(_gnome_hat)

	if p.get("wings", false):
		for s in [-1, 1]:
			_sph(0.22, Color(1, 1, 1), Vector3(0.22 * s, 0.05, 0.3), _torso, Vector3(0.5, 1.2, 0.25), 0.6)

	# --- руки
	var sleeve: String = p.get("sleeves", "long")
	_arm_l = _make_arm(-1, torso_r, top, skin, sleeve, top_kind)
	_arm_r = _make_arm(1, torso_r, top, skin, sleeve, top_kind)
	_weapon_holder = Node3D.new()
	_weapon_holder.position = Vector3(0, -0.4, 0)
	_arm_r.add_child(_weapon_holder)

	for m in _top_mats:
		_top_orig.append(m.albedo_color)

	# --- ноги
	_leg_l = _make_leg(-1, pants, shoes, p.get("pants", "wide"))
	_leg_r = _make_leg(1, pants, shoes, p.get("pants", "wide"))


func _build_face(p: Dictionary, skin: Color) -> void:
	var eye_col: Color = p.get("eyes", Color(0.22, 0.13, 0.08))
	for s in [-1, 1]:
		var e := Node3D.new()
		e.position = Vector3(0.11 * s, 0.0, -0.265)
		_head.add_child(e)
		_sph(0.075, Color(1, 1, 1), Vector3.ZERO, e, Vector3(0.95, 1.15, 0.45), 0.0)
		_sph(0.052, eye_col, Vector3(0, -0.01, -0.022), e, Vector3(1, 1.15, 0.5), 0.0)
		_sph(0.026, Color(0.03, 0.02, 0.02), Vector3(0, -0.01, -0.035), e, Vector3(1, 1.1, 0.5), 0.0)
		_sph(0.016, Color(1, 1, 1), Vector3(0.018 * s, 0.025, -0.045), e, Vector3.ONE, 0.0)
		_box(Vector3(0.12, 0.018, 0.02), Color(0.08, 0.05, 0.04), Vector3(0.005 * s, 0.085, -0.02), e, Vector3(0, 0, -12 * s))   # ресницы
		_box(Vector3(0.1, 0.022, 0.02), p.get("hair", Color(0.15, 0.1, 0.07)).darkened(0.2), Vector3(0.0, 0.14, -0.01), e, Vector3(0, 0, -8 * s))   # брови
		_sph(0.04, Color(1.0, 0.6, 0.6, 1), Vector3(0.03 * s, -0.12, 0.01), e, Vector3(1.2, 0.6, 0.2), 0.0)   # румянец
	_sph(0.022, skin.darkened(0.08), Vector3(0, -0.07, -0.29), _head)
	var mouth: String = p.get("mouth", "smile")
	match mouth:
		"tongue":
			_sph(0.05, Color(0.45, 0.08, 0.12), Vector3(0, -0.13, -0.27), _head, Vector3(1.9, 0.75, 0.4), 0.0)
			_sph(0.032, Color(1.0, 0.45, 0.55), Vector3(0.015, -0.16, -0.285), _head, Vector3(1.0, 1.2, 0.5), 0.0)
		"open":
			_sph(0.05, Color(0.45, 0.08, 0.12), Vector3(0, -0.14, -0.27), _head, Vector3(1.1, 1.1, 0.4), 0.0)
		"pout":
			_sph(0.035, Color(0.9, 0.45, 0.5), Vector3(0, -0.14, -0.28), _head, Vector3(1.0, 0.8, 0.6), 0.0)
		_:
			_torus(0.035, 0.05, Color(0.55, 0.15, 0.2), Vector3(0, -0.12, -0.275), _head, Vector3(0, 0, 0), Vector3(1.2, 0.4, 0.6))


func _build_hair(p: Dictionary, hair: Color, tip: Color) -> void:
	var style: String = p.get("hair_style", "long")
	_sph(0.31, hair, Vector3(0, 0.07, 0.06), _head, Vector3(1.05, 0.95, 1.0))        # «шапка» волос
	var fringe := _sph(0.22, hair, Vector3(0.04, 0.19, -0.14), _head, Vector3(1.25, 0.42, 0.75))   # косая чёлка
	fringe.rotation_degrees = Vector3(-20, 0, -10)
	for s in [-1, 1]:   # пряди у висков
		_cap(0.05, 0.26, hair, Vector3(0.27 * s, 0.0, -0.1), _head, Vector3(1, 1, 0.8), Vector3(0, 0, 8 * s))
	match style:
		"bun":
			_sph(0.14, hair, Vector3(0, 0.32, 0.1), _head)
			_torus(0.1, 0.13, hair.darkened(0.15), Vector3(0, 0.25, 0.08), _head)
		"long", "long_wavy":
			_cap(0.25, 0.9, hair, Vector3(0, -0.32, 0.12), _head, Vector3(1.15, 1.0, 0.55))
			_cap(0.2, 0.7, tip, Vector3(0, -0.62, 0.15), _head, Vector3(1.2, 1.0, 0.5))
			for s in [-1, 1]:   # пряди по бокам лица до плеч
				_cap(0.08, 0.6, hair, Vector3(0.27 * s, -0.22, -0.03), _head, Vector3(1, 1, 0.9))
				_cap(0.075, 0.4, tip, Vector3(0.27 * s, -0.5, -0.04), _head, Vector3(1, 1, 0.9))
			if style == "long_wavy":
				for i in 5:
					var y := -0.35 - i * 0.12
					for s in [-1, 1]:
						_sph(0.08, tip if i > 1 else hair, Vector3((0.2 + 0.04 * (i % 2)) * s, y, 0.12), _head)
		"ponytail":
			_cap(0.08, 0.5, hair, Vector3(0, -0.05, 0.33), _head, Vector3.ONE, Vector3(25, 0, 0))


func _build_glasses(c: Color) -> void:
	for s in [-1, 1]:
		_torus(0.07, 0.085, c, Vector3(0.11 * s, 0.0, -0.3), _head, Vector3(90, 0, 0), Vector3(1.15, 1, 1.0))
		_box(Vector3(0.012, 0.012, 0.25), c, Vector3(0.21 * s, 0.01, -0.17), _head)
	_box(Vector3(0.06, 0.012, 0.012), c, Vector3(0, 0.02, -0.305), _head)


func _make_arm(side: int, torso_r: float, top: Color, skin: Color, sleeve: String, top_kind: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3((torso_r + 0.05) * side, 0.08, 0)
	_torso.add_child(pivot)
	var thick := 0.1 if top_kind == "puffer" else 0.065
	match sleeve:
		"none":
			_cap(0.055, 0.38, skin, Vector3(0, -0.18, 0), pivot)
		"short":
			_top_mats.append(_cap(0.075, 0.16, top, Vector3(0, -0.05, 0), pivot).mesh.material)
			_cap(0.055, 0.3, skin, Vector3(0, -0.22, 0), pivot)
		"puff":
			_top_mats.append(_sph(0.11, top, Vector3(0, -0.03, 0), pivot).mesh.material)
			_cap(0.05, 0.3, skin, Vector3(0, -0.22, 0), pivot)
		_:
			_top_mats.append(_cap(thick, 0.38, top, Vector3(0, -0.18, 0), pivot).mesh.material)
	_sph(0.06, skin, Vector3(0, -0.39, 0), pivot)
	return pivot


func _make_leg(side: int, pants: Color, shoes: Color, style: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.11 * side, -0.36, 0)
	add_child(pivot)
	if style == "wide":
		_cyl(0.09, 0.14, 0.38, pants, Vector3(0, -0.19, 0), pivot)
	else:
		_cap(0.085, 0.38, pants, Vector3(0, -0.18, 0), pivot)
	_cap(0.075, 0.2, shoes, Vector3(0, -0.4, -0.04), pivot, Vector3(1.1, 1, 1), Vector3(90, 0, 0))
	return pivot


# ---------------------------------------------------------------- API

func set_motion(speed: float, on_floor: bool, vy: float) -> void:
	_speed = speed
	_on_floor = on_floor
	_vy = vy


func punch(combo_index: int) -> void:
	_punch_t = 0.18
	_punch_arm = combo_index % 2


func flash_hurt() -> void:
	_flash = 0.25


func set_gnome(on: bool) -> void:
	_gnome_hat.visible = on


func set_weapon(w: String) -> void:
	for c in _weapon_holder.get_children():
		c.queue_free()
	if w == "stick":
		_cyl(0.035, 0.04, 0.9, Color(0.5, 0.32, 0.15), Vector3(0, -0.05, -0.35), _weapon_holder, Vector3(90, 0, 0))


# ---------------------------------------------------------------- анимация

func _process(delta: float) -> void:
	_idle_t += delta
	var run := clampf(_speed / 7.0, 0.0, 1.6)
	if _on_floor:
		_phase += delta * (6.0 + run * 6.0) * (1.0 if run > 0.05 else 0.0)
		var swing := sin(_phase) * 0.8 * run
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
		_arm_l.rotation.x = -swing * 0.9
		_arm_r.rotation.x = swing * 0.9
		var breathe := sin(_idle_t * 2.2) * 0.012 * (1.0 - clampf(run, 0.0, 1.0))
		_torso.position.y = absf(sin(_phase)) * 0.06 * run + breathe
		_torso.rotation.x = -0.15 * run
		_head.rotation.z = sin(_idle_t * 1.3) * 0.04 * (1.0 - clampf(run, 0.0, 1.0))
		# squash при приземлении/беге
		scale = scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.7, 0.2)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.35, 0.2)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.6, 0.15)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.6, 0.15)
		var stretch := clampf(_vy / 22.0, -0.18, 0.18)
		scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)

	if _punch_t > 0.0:
		_punch_t -= delta
		var arm := _arm_r if _punch_arm == 0 else _arm_l
		arm.rotation.x = -1.6
		_torso.rotation.y = 0.4 if _punch_arm == 0 else -0.4
	else:
		_torso.rotation.y = lerpf(_torso.rotation.y, 0.0, 0.3)

	if _flash > 0.0:
		_flash -= delta
		for m in _top_mats:
			m.albedo_color = Color(1, 0.4, 0.4)
		_flash_on = true
	elif _flash_on:
		_flash_on = false
		for i in _top_mats.size():
			_top_mats[i].albedo_color = _top_orig[i]
