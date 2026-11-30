extends Node3D
## Реальная 3D-модель девочки (Tripo → GLB со скелетом Mixamo и анимациями).
## API совместим с girl_model.gd: set_motion / punch / flash_hurt / set_gnome / set_weapon,
## поэтому player.gd и боссы могут использовать её без изменений.
##
## Узел ставится так, что ноги находятся на feet_y (у игрока origin в центре капсулы → -0.8).

const MODELS := {
	"toma": "res://assets/characters/toma.glb",
	"amina": "res://assets/characters/amina.glb",
	"aruzhan": "res://assets/characters/aruzhan.glb",
	"symbat": "res://assets/characters/symbat.glb",
}

## Рост в метрах. Тома — самая высокая.
const HEIGHTS := {"toma": 1.80, "amina": 1.75, "aruzhan": 1.75, "symbat": 1.75}

## Анимации, которые крутятся по кругу.
const LOOPING := ["idle", "walk", "run", "standing_relax", "swagger", "fold_arms", "dribble",
	"dance_01", "dance_02", "dance_03", "dance_04", "sing_01", "sing_02", "flee_01", "cheer"]

## Сколько секунд длится удар в бою (кусок клипа ускоряется под это время).
const PUNCH_TIME := 0.45

## Какой кусок клипа играть (доли длины): сам удар без долгого замаха/отхода.
## Подобрано по раскадровке клипов Tripo.
const CLIP_WINDOWS := {
	"box_01": [0.08, 0.5],
	"box_02": [0.55, 1.0],
	"box_03": [0.08, 0.5],
	"front_kick_01": [0.22, 0.62],
	"front_kick_02": [0.1, 0.8],
	"slash": [0.18, 0.5],
	"flip": [0.28, 0.72],
	"hit_to_body_01": [0.0, 0.8],
	"hit_to_head": [0.0, 0.8],
}

var character := "toma"
var target_height := 1.75
var feet_y := -0.8

var anim: AnimationPlayer
var skeleton: Skeleton3D
var _inst: Node3D
var _names := {}          # короткое имя ("run") → полное имя в библиотеке ("run.001")
var _speed := 0.0
var _on_floor := true
var _vy := 0.0
var _action := ""         # текущий одноразовый клип (удар, урон и т.д.)
var _action_t := 0.0
var _locked := ""         # клип, который держится до явной смены (поражение, танец)
var _air_t := 0.0
var _flash := 0.0
var _meshes: Array[MeshInstance3D] = []
var _hurt_mat: StandardMaterial3D
var _weapon_holder: Node3D
var _gnome_hat: Node3D
var _base_scale := 1.0


func _init(who := "toma") -> void:
	character = who
	target_height = HEIGHTS.get(who, 1.75)


func _ready() -> void:
	var path: String = MODELS.get(character, MODELS.toma)
	var scene: PackedScene = load(path)
	_inst = scene.instantiate()
	add_child(_inst)
	# Модели Tripo смотрят в +Z, а игрок/враги — в -Z.
	_inst.rotation.y = PI
	anim = _find(_inst, "AnimationPlayer") as AnimationPlayer
	skeleton = _find(_inst, "Skeleton3D") as Skeleton3D
	_collect_meshes(_inst)
	_fit_height()
	_setup_anims()
	_setup_extras()
	play_loop("idle")


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r:
			return r
	return null


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


func _fit_height() -> void:
	# Габариты в позе привязки (вершины меша в пространстве узла _inst).
	var lo := INF
	var hi := -INF
	var inv := _inst.global_transform.affine_inverse()
	for mi in _meshes:
		var aabb := mi.get_aabb()
		var xf := inv * mi.global_transform
		for i in 8:
			var p := xf * aabb.get_endpoint(i)
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
	var h := hi - lo
	if h <= 0.01:
		h = 1.0
		lo = 0.0
	_base_scale = target_height / h
	_inst.scale = Vector3.ONE * _base_scale
	_inst.position.y = feet_y - lo * _base_scale


func _setup_anims() -> void:
	if anim == null:
		return
	for full in anim.get_animation_list():
		# "box_01.001" (Godot превращает в "box_01_001") → "box_01"
		var short := String(full).get_slice("/", String(full).get_slice_count("/") - 1)
		short = short.get_slice(".", 0)
		var re := RegEx.create_from_string("_\\d{3}$")
		short = re.sub(short, "")
		_names[short] = full
		var a := anim.get_animation(full)
		a.loop_mode = Animation.LOOP_LINEAR if short in LOOPING else Animation.LOOP_NONE
	anim.playback_default_blend_time = 0.15


func _setup_extras() -> void:
	# Палка в правой руке.
	_weapon_holder = Node3D.new()
	if skeleton:
		var ba := BoneAttachment3D.new()
		ba.bone_name = "mixamorig_RightHand"
		skeleton.add_child(ba)
		ba.add_child(_weapon_holder)
		# Компенсируем масштаб модели, чтобы палка была в метрах.
		_weapon_holder.scale = Vector3.ONE / maxf(_base_scale, 0.001)
	else:
		add_child(_weapon_holder)
	# Колпак гнома (видно только в ульте).
	_gnome_hat = Node3D.new()
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.16
	cm.height = 0.42
	cone.mesh = cm
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.85, 0.12, 0.15)
	cone.material_override = hm
	_gnome_hat.add_child(cone)
	_gnome_hat.position = Vector3(0, feet_y + target_height + 0.12, 0)
	_gnome_hat.visible = false
	add_child(_gnome_hat)
	_hurt_mat = StandardMaterial3D.new()
	_hurt_mat.albedo_color = Color(1, 0.25, 0.25, 0.45)
	_hurt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hurt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


# ---------------------------------------------------------------- API

func has_anim(short: String) -> bool:
	return _names.has(short)


func anim_length(short: String) -> float:
	if not _names.has(short):
		return 0.0
	return anim.get_animation(_names[short]).length


func play_loop(short: String, speed := 1.0) -> void:
	if anim == null or not _names.has(short):
		return
	if anim.current_animation != _names[short]:
		anim.play(_names[short], 0.18)
	anim.speed_scale = speed


## Одноразовый клип (удар, получение урона, приём). duration > 0 — ускорить клип под это время.
func play_action(short: String, duration := 0.0) -> void:
	if anim == null or not _names.has(short):
		return
	var length := anim_length(short)
	var w: Array = CLIP_WINDOWS.get(short, [0.0, 1.0])
	var from: float = length * w[0]
	var span: float = length * (w[1] - w[0])
	var sp := 1.0
	if duration > 0.0 and span > 0.0:
		sp = span / duration
	_action = short
	_action_t = span / sp
	anim.play(_names[short], 0.06, 1.0)
	anim.seek(from, true)
	anim.speed_scale = sp


## Держать клип, пока не вызовут release() (поражение босса, танец на концерте).
func hold(short: String) -> void:
	_locked = short
	if anim and _names.has(short):
		anim.play(_names[short], 0.2)
		anim.speed_scale = 1.0


func release() -> void:
	_locked = ""


func set_motion(speed: float, on_floor: bool, vy: float) -> void:
	_speed = speed
	_on_floor = on_floor
	_vy = vy


func punch(combo_index: int) -> void:
	if _weapon_holder.get_child_count() > 0 and has_anim("slash"):
		play_action("slash", PUNCH_TIME + 0.1)
		return
	var clips := ["box_01", "box_02", "box_03"]
	var c: String = clips[combo_index % 3]
	if not has_anim(c):
		for alt in ["box_01", "box_02", "box_03", "front_kick_01", "front_kick_02", "slash"]:
			if has_anim(alt):
				c = alt
				break
	play_action(c, PUNCH_TIME)


func kick() -> void:
	for c in ["front_kick_01", "front_kick_02"]:
		if has_anim(c):
			play_action(c, 0.45)
			return


func flash_hurt() -> void:
	_flash = 0.25
	for c in ["hit_to_body_01", "hit_to_head"]:
		if has_anim(c):
			play_action(c, 0.5)
			return


func double_jump() -> void:
	if has_anim("flip"):
		play_action("flip", 0.5)


func set_gnome(on: bool) -> void:
	_gnome_hat.visible = on


func set_weapon(w: String) -> void:
	for c in _weapon_holder.get_children():
		c.queue_free()
	if w == "stick":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.035
		cm.height = 0.9
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.5, 0.32, 0.15)
		mi.material_override = m
		mi.position = Vector3(0, 0.1, 0.3)
		mi.rotation_degrees = Vector3(90, 0, 0)
		_weapon_holder.add_child(mi)


# ---------------------------------------------------------------- логика анимаций

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		for mi in _meshes:
			mi.material_overlay = _hurt_mat if _flash > 0.0 else null
	if anim == null:
		return
	if _locked != "":
		return
	if _action != "":
		_action_t -= delta
		if _action_t > 0.0:
			return
		_action = ""
	if not _on_floor:
		_air_t += delta
		if _air_t > 0.08 and has_anim("jump"):
			var jl := anim_length("jump")
			if anim.current_animation != _names["jump"]:
				anim.play(_names["jump"], 0.1)
				# прыжок начинается с подседа — пропускаем его, держим «полётную» часть
				anim.seek(jl * 0.12, true)
			anim.speed_scale = 0.9 if _vy > 0.0 else 0.5
			if anim.current_animation_position > jl * 0.45:
				anim.seek(jl * 0.25, true)
		return
	_air_t = 0.0
	if _speed > 3.5:
		play_loop("run", clampf(_speed / 8.0, 0.8, 1.5))
	elif _speed > 0.3:
		play_loop("walk", clampf(_speed / 2.0, 0.8, 1.6))
	else:
		play_loop("idle")
