extends StaticBody3D
## Босс «Кровать». Цикл: ЗАТЯГИВАЕТ (тянет Тому к себе) → ПОДУШКИ (кидается) → УСТАЛА (можно бить).
## Бить можно только когда устала. На половине HP злится: тянет сильнее и кидает больше подушек.

signal hp_changed(hp: float)
signal defeated
signal said(text: String)

const Util = preload("res://scripts/core/util.gd")
const Projectile = preload("res://scripts/objects/projectile.gd")

const MAX_HP := 12.0
enum State { SLEEP, INTRO, SUCK, PILLOWS, TIRED, DEAD }

var hp := MAX_HP
var state := State.SLEEP
var _t := 0.0
var _pillows_left := 0
var _pillow_cd := 0.0
var _soft_msg_cd := 0.0
var _player: Node3D

var _visual: Node3D
var _soft_meshes: Array = []
var _tired_overlay: StandardMaterial3D
var _overlay_on := false
var _eyes: Node3D
var _mouth: MeshInstance3D


const GROW := 1.45            # проснувшись, кровать «раздувается» до босса
var _scale := 1.0
var _shape: BoxShape3D
var _cs: CollisionShape3D


func _ready() -> void:
	add_to_group("bosses")
	_cs = CollisionShape3D.new()
	_shape = BoxShape3D.new()
	_cs.shape = _shape
	add_child(_cs)
	_apply_size(1.0)

	_visual = Node3D.new()
	add_child(_visual)
	_add_part("bed_frame", Vector3.ZERO)
	var mattress := _add_part("bed_mattress", Vector3(0, 0.35, 0))
	var blanket := _add_part("bed_blanket", Vector3(0, 0.56, 0.28))
	_add_part("bed_pillow", Vector3(-0.42, 0.58, -0.78), 4.0)
	_add_part("bed_pillow", Vector3(0.42, 0.58, -0.78), -4.0)
	_add_part("bed_headboard", Vector3(0, 0, -1.1))
	_tired_overlay = StandardMaterial3D.new()
	_tired_overlay.albedo_color = Color(1.0, 0.9, 0.2, 0.45)
	_tired_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tired_overlay.emission_enabled = true
	_tired_overlay.emission = Color(1.0, 0.8, 0.2)
	_tired_overlay.emission_energy_multiplier = 0.6
	for part in [mattress, blanket]:
		_collect_meshes(part, _soft_meshes)

	# лицо на изголовье
	_eyes = Node3D.new()
	_eyes.position = Vector3(0, 0.95, -1.0)
	_visual.add_child(_eyes)
	for x in [-0.32, 0.32]:
		_eyes.add_child(Util.sphere(0.15, Color(1, 1, 1), Vector3(x, 0, 0)))
		_eyes.add_child(Util.sphere(0.07, Color(0.05, 0.05, 0.05), Vector3(x, -0.02, 0.11)))
		var brow := Util.box(Vector3(0.26, 0.04, 0.03), Color(0.25, 0.12, 0.08), Vector3(x, 0.17, 0.08))
		brow.rotation_degrees.z = -18.0 if x < 0 else 18.0
		_eyes.add_child(brow)
	_eyes.visible = false
	_mouth = Util.box(Vector3(0.55, 0.07, 0.03), Color(0.3, 0.05, 0.05), Vector3(0, 0.68, -0.98))
	_mouth.visible = false
	_visual.add_child(_mouth)


func _apply_size(k: float) -> void:
	_scale = k
	_shape.size = Vector3(1.95, 0.65, 2.25) * k
	_cs.position = Vector3(0, 0.325 * k, 0)


func _add_part(name: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	var scene: PackedScene = load("res://assets/models/apartment2/%s.glb" % name)
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = rot_y
	_visual.add_child(inst)
	return inst


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)


func wake_up() -> void:
	if state != State.SLEEP:
		return
	_player = get_tree().get_first_node_in_group("player")
	_eyes.visible = true
	_mouth.visible = true
	var tw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual, "scale", Vector3.ONE * GROW, 1.2)
	_apply_size(GROW)
	_set_state(State.INTRO)
	said.emit("КРОВАТЬ: Ещё пять минуточек... Никуда ты не пойдёшь!")


func _angry() -> bool:
	return hp <= MAX_HP / 2.0


func _set_state(s: State) -> void:
	state = s
	match s:
		State.INTRO:
			_t = 2.0
		State.SUCK:
			_t = 3.5
			said.emit("Кровать затягивает! Беги со спринтом (Shift)!")
		State.PILLOWS:
			_pillows_left = 5 if _angry() else 3
			_pillow_cd = 0.3
		State.TIRED:
			_t = 3.0
			said.emit("Кровать устала — бей её!")


func _physics_process(delta: float) -> void:
	_soft_msg_cd -= delta
	if state == State.SLEEP or state == State.DEAD:
		return
	if _player == null or not is_instance_valid(_player):
		return
	_t -= delta

	# покачивание
	_visual.position.y = absf(sin(Time.get_ticks_msec() * 0.006)) * (0.15 if state == State.SUCK else 0.05)
	var want := state == State.TIRED
	if want != _overlay_on:
		_overlay_on = want
		for mi in _soft_meshes:
			mi.material_overlay = _tired_overlay if want else null

	match state:
		State.INTRO:
			if _t <= 0.0:
				_set_state(State.SUCK)
		State.SUCK:
			var to_bed := global_position - _player.global_position
			to_bed.y = 0.0
			var dist := to_bed.length()
			if not _player.is_gnome:
				_player.external_velocity += to_bed.normalized() * (4.6 if _angry() else 3.6)
			if dist < 2.3:
				_player.take_damage(15.0, -to_bed)
				said.emit("«Ляг, полежи»... Тома еле вырвалась!")
			if _t <= 0.0:
				_set_state(State.PILLOWS)
		State.PILLOWS:
			_pillow_cd -= delta
			if _pillow_cd <= 0.0:
				_throw_pillow()
				_pillows_left -= 1
				_pillow_cd = 0.5 if _angry() else 0.7
				if _pillows_left <= 0:
					_set_state(State.TIRED)
		State.TIRED:
			if _t <= 0.0:
				_set_state(State.SUCK)


func _throw_pillow() -> void:
	var p := Projectile.new()
	var mesh := Util.box(Vector3(0.6, 0.18, 0.4), Color(1, 0.97, 0.94))
	p.mesh = mesh
	p.damage = 10.0
	var from := global_position + Vector3(0, 1.6, -0.6)
	var target: Vector3 = _player.global_position + Vector3(_player.velocity.x, 0, _player.velocity.z) * 0.6
	var t := 1.1
	p.fall_gravity = 12.0
	p.velocity = Projectile.aim(from, target, t, p.fall_gravity)
	get_parent().add_child(p)
	p.global_position = from


func take_hit(_dir: Vector3, dmg := 1) -> void:
	if state != State.TIRED:
		if state != State.SLEEP and state != State.DEAD and _soft_msg_cd <= 0.0:
			_soft_msg_cd = 1.5
			said.emit("Слишком мягко! Жди, пока кровать устанет")
		return
	hp = maxf(hp - dmg, 0.0)
	hp_changed.emit(hp)
	_visual.scale = Vector3(1.08, 0.9, 1.08) * _scale
	create_tween().tween_property(_visual, "scale", Vector3.ONE * _scale, 0.15)
	if hp <= 0.0:
		_die()
	elif _angry() and hp + dmg > MAX_HP / 2.0:
		said.emit("Кровать ЗЛИТСЯ!")


func _die() -> void:
	state = State.DEAD
	_eyes.visible = false
	_mouth.visible = false
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.0, 0.45, 1.0), 0.6)
	_apply_size(1.0)
	said.emit("Кровать повержена. Тома встала с кровати!")
	defeated.emit()
