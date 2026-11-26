extends CharacterBody3D
## Тома (плейсхолдер-капсула цвета Тиффани).
## Бег, спринт, прыжок + двойной прыжок, койот-тайм, буфер прыжка,
## скольжение по рельсам, удар, ульта «гном», камера от третьего лица.

signal message(text: String)

const Util = preload("res://util.gd")

const WALK_SPEED := 7.0
const SPRINT_SPEED := 11.0
const GNOME_SPEED := 9.0
const GROUND_ACCEL := 45.0
const AIR_ACCEL := 18.0
const GRAVITY := 28.0
const JUMP_VELOCITY := 11.0
const DOUBLE_JUMP_VELOCITY := 9.5
const GNOME_JUMP_VELOCITY := 7.5
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const GRIND_SPEED_MIN := 9.0
const GRIND_SPEED_MAX := 16.0
const FEET_NORMAL := 0.8   # от центра капсулы до ног
const FEET_GNOME := 0.3
const GNOME_DURATION := 8.0
const MOUSE_SENS := 0.0025

const TIFFANY := Color(0.506, 0.847, 0.816)

var spawn_point := Vector3.ZERO
var max_hp := 100.0
var hp := 100.0
var bueno := 0
var golden_bueno := 0
var ult := 0.0
var is_gnome := false
var gnome_timer := 0.0
var grinding := false

var _want_exit_gnome := false
var _coyote := 0.0
var _jump_buffer := 0.0
var _can_double_jump := true
var _attack_cd := 0.0
var _hurt_cd := 0.0

var _rail: Path3D = null
var _grind_offset := 0.0
var _grind_dir := 1.0
var _grind_speed := 0.0
var _grind_cooldown := 0.0

var cam_yaw := 0.0
var cam_pitch := -0.35

var _body: Node3D
var _capsule: CapsuleShape3D
var _cam_pivot: Node3D
var _spring: SpringArm3D
var _camera: Camera3D
var _punch_area: Area3D
var _punch_fx: MeshInstance3D
var _punch_fx_t := 0.0
var _body_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("player")
	spawn_point = global_position
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.3

	# --- коллизия
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = _capsule
	add_child(cs)

	# --- визуал (вперёд = -Z)
	_body = Node3D.new()
	add_child(_body)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.6
	_body_mat = Util.make_mat(TIFFANY)
	cm.material = _body_mat
	mi.mesh = cm
	_body.add_child(mi)
	for x in [-0.14, 0.14]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.07
		em.height = 0.14
		em.material = Util.make_mat(Color(0.05, 0.05, 0.05))
		eye.mesh = em
		eye.position = Vector3(x, 0.45, -0.36)
		_body.add_child(eye)
	var hair := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.42
	hm.height = 0.5
	hm.material = Util.make_mat(Color(0.2, 0.12, 0.08))
	hair.mesh = hm
	hair.position = Vector3(0, 0.62, 0.05)
	_body.add_child(hair)

	# --- зона удара
	_punch_area = Area3D.new()
	_punch_area.position = Vector3(0, 0, -0.9)
	var pcs := CollisionShape3D.new()
	var ps := SphereShape3D.new()
	ps.radius = 0.85
	pcs.shape = ps
	_punch_area.add_child(pcs)
	_body.add_child(_punch_area)

	_punch_fx = MeshInstance3D.new()
	var fxm := SphereMesh.new()
	fxm.radius = 0.35
	fxm.height = 0.7
	var fxmat := Util.make_mat(Color(1, 1, 0.6), false)
	fxmat.emission_enabled = true
	fxmat.emission = Color(1, 0.9, 0.4)
	fxm.material = fxmat
	_punch_fx.mesh = fxm
	_punch_fx.position = Vector3(0, 0.1, -0.9)
	_punch_fx.visible = false
	_body.add_child(_punch_fx)

	# --- камера
	_cam_pivot = Node3D.new()
	_cam_pivot.top_level = true
	add_child(_cam_pivot)
	_cam_pivot.global_position = global_position + Vector3(0, 0.9, 0)
	_spring = SpringArm3D.new()
	_spring.spring_length = 6.0
	_spring.margin = 0.2
	_spring.add_excluded_object(get_rid())
	_cam_pivot.add_child(_spring)
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_spring.add_child(_camera)
	_camera.current = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * MOUSE_SENS
		cam_pitch = clampf(cam_pitch - event.relative.y * MOUSE_SENS, -1.3, 0.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_hurt_cd = maxf(_hurt_cd - delta, 0.0)
	_grind_cooldown = maxf(_grind_cooldown - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if Input.is_action_just_pressed("reset"):
		respawn()
		return

	_update_ult(delta)

	if grinding:
		_process_grind(delta)
	else:
		_process_move(delta)
		_try_start_grind()

	if Input.is_action_just_pressed("attack"):
		_attack()
	if Input.is_action_just_pressed("ult"):
		_toggle_gnome()

	if global_position.y < -20.0:
		respawn()


func _process(delta: float) -> void:
	var target := global_position + Vector3(0, 0.4 if is_gnome else 0.9, 0)
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(target, 1.0 - exp(-15.0 * delta))
	_cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	_spring.spring_length = lerpf(_spring.spring_length, 3.0 if is_gnome else 6.0, 1.0 - exp(-5.0 * delta))

	if _punch_fx_t > 0.0:
		_punch_fx_t -= delta
		_punch_fx.visible = true
		_punch_fx.scale = Vector3.ONE * (1.0 + (0.15 - _punch_fx_t) * 4.0)
	else:
		_punch_fx.visible = false

	var c := TIFFANY
	if grinding:
		c = Color(1.0, 0.95, 0.5)
	if _hurt_cd > 0.5:
		c = Color(1, 0.3, 0.3)
	_body_mat.albedo_color = c


# ---------------------------------------------------------------- движение

func _process_move(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()

	var target_speed := WALK_SPEED
	if is_gnome:
		target_speed = GNOME_SPEED
	elif Input.is_action_pressed("sprint"):
		target_speed = SPRINT_SPEED

	var on_floor := is_on_floor()
	if on_floor:
		_coyote = COYOTE_TIME
		_can_double_jump = true
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		velocity.y -= GRAVITY * delta
		# короткое нажатие = низкий прыжок
		if velocity.y > 0.0 and not Input.is_action_pressed("jump"):
			velocity.y -= GRAVITY * 0.8 * delta

	var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(dir * target_speed, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = GNOME_JUMP_VELOCITY if is_gnome else JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
	elif Input.is_action_just_pressed("jump") and _coyote <= 0.0 and _can_double_jump and not is_gnome:
		velocity.y = DOUBLE_JUMP_VELOCITY
		_can_double_jump = false
		_jump_buffer = 0.0

	move_and_slide()

	if dir.length() > 0.1:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))


# ---------------------------------------------------------------- рельсы

func _feet() -> float:
	return FEET_GNOME if is_gnome else FEET_NORMAL


func _try_start_grind() -> void:
	if _grind_cooldown > 0.0 or velocity.y > 2.0:
		return
	var feet := global_position - Vector3(0, _feet(), 0)
	for node in get_tree().get_nodes_in_group("rails"):
		var path := node as Path3D
		if path == null:
			continue
		var local := path.to_local(feet)
		var closest := path.curve.get_closest_point(local)
		if closest.distance_to(local) < 0.55:
			grinding = true
			_rail = path
			_grind_offset = path.curve.get_closest_offset(local)
			var hv := Vector3(velocity.x, 0, velocity.z)
			_grind_dir = 1.0 if hv.dot(_rail_tangent()) >= 0.0 else -1.0
			_grind_speed = clampf(hv.length(), GRIND_SPEED_MIN, GRIND_SPEED_MAX)
			_can_double_jump = true
			return


func _rail_tangent() -> Vector3:
	var c := _rail.curve
	var total := c.get_baked_length()
	var a := c.sample_baked(clampf(_grind_offset - 0.2, 0.0, total))
	var b := c.sample_baked(clampf(_grind_offset + 0.2, 0.0, total))
	return (_rail.global_transform.basis * (b - a)).normalized()


func _process_grind(delta: float) -> void:
	var c := _rail.curve
	var total := c.get_baked_length()
	var tangent := _rail_tangent() * _grind_dir
	# вниз по рельсе разгоняемся, вверх — тормозим
	_grind_speed = clampf(_grind_speed - tangent.y * GRAVITY * 0.5 * delta + 2.0 * delta, GRIND_SPEED_MIN, GRIND_SPEED_MAX)
	_grind_offset += _grind_dir * _grind_speed * delta

	if _grind_offset <= 0.0 or _grind_offset >= total:
		_end_grind(tangent * _grind_speed + Vector3.UP * 4.0)
		return

	global_position = _rail.to_global(c.sample_baked(_grind_offset)) + Vector3(0, _feet(), 0)
	velocity = tangent * _grind_speed
	_body.rotation.y = atan2(-tangent.x, -tangent.z)

	if Input.is_action_just_pressed("jump"):
		_end_grind(tangent * _grind_speed + Vector3.UP * JUMP_VELOCITY)
		_jump_buffer = 0.0


func _end_grind(v: Vector3) -> void:
	grinding = false
	_rail = null
	velocity = v
	_grind_cooldown = 0.35


# ---------------------------------------------------------------- бой

func _attack() -> void:
	if is_gnome or _attack_cd > 0.0:
		return
	_attack_cd = 0.35
	_punch_fx_t = 0.15
	var fwd := -_body.global_transform.basis.z
	for b in _punch_area.get_overlapping_bodies():
		if b == self:
			continue
		if b is RigidBody3D:
			(b as RigidBody3D).apply_central_impulse(fwd * 6.0 + Vector3.UP * 2.5)
			add_ult(5.0)
		elif b.has_method("take_hit"):
			b.take_hit(fwd)
			add_ult(20.0)


func take_damage(amount: float, from_dir: Vector3) -> void:
	if _hurt_cd > 0.0:
		return
	_hurt_cd = 0.8
	hp -= amount
	if grinding:
		_end_grind(Vector3.ZERO)
	velocity = Vector3(from_dir.x, 0, from_dir.z).normalized() * 8.0 + Vector3.UP * 5.0
	if hp <= 0.0:
		message.emit("Тома упала... респаун")
		respawn()


func collect(value: int, golden: bool) -> void:
	if golden:
		golden_bueno += 1
		message.emit("ЗОЛОТОЙ BUENO!")
	else:
		bueno += value


# ---------------------------------------------------------------- ульта «гном»

func add_ult(v: float) -> void:
	ult = minf(ult + v, 100.0)


func _update_ult(delta: float) -> void:
	if is_gnome:
		gnome_timer -= delta
		hp = minf(hp + 15.0 * delta, max_hp)
		if gnome_timer <= 0.0:
			_want_exit_gnome = true
		if _want_exit_gnome:
			_try_exit_gnome()
	else:
		ult = minf(ult + 4.0 * delta, 100.0)   # пассивный набор — для теста


func _toggle_gnome() -> void:
	if is_gnome:
		_want_exit_gnome = true
		return
	if grinding:
		return
	if ult < 100.0:
		message.emit("Ульта ещё не накопилась (%d%%)" % int(ult))
		return
	ult = 0.0
	is_gnome = true
	gnome_timer = GNOME_DURATION
	_want_exit_gnome = false
	_capsule.radius = 0.18
	_capsule.height = 0.6
	global_position.y -= FEET_NORMAL - FEET_GNOME
	_body.scale = Vector3.ONE * 0.375
	message.emit("Тома стала гномом! Враги её не видят, HP лечится")


func _try_exit_gnome() -> void:
	var up := FEET_NORMAL - FEET_GNOME
	var params := PhysicsShapeQueryParameters3D.new()
	var test_shape := CapsuleShape3D.new()
	test_shape.radius = 0.17   # проверяем только потолок; от стен физика оттолкнёт сама
	test_shape.height = 1.6
	params.shape = test_shape
	params.transform = Transform3D(Basis(), global_position + Vector3(0, up + 0.05, 0))
	params.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_shape(params, 1).size() > 0:
		return   # над головой что-то есть — остаёмся гномом, пока не выберемся
	_force_exit_gnome()


func _force_exit_gnome() -> void:
	if not is_gnome:
		return
	is_gnome = false
	_want_exit_gnome = false
	_capsule.radius = 0.4
	_capsule.height = 1.6
	global_position.y += FEET_NORMAL - FEET_GNOME
	_body.scale = Vector3.ONE


func respawn() -> void:
	_force_exit_gnome()
	grinding = false
	_rail = null
	hp = max_hp
	velocity = Vector3.ZERO
	global_position = spawn_point
