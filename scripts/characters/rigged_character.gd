extends Node3D
## Реальная 3D-модель девочки (Tripo → GLB со скелетом Mixamo и анимациями).
## API совместим с girl_model.gd: set_motion / punch / flash_hurt / set_gnome / set_weapon.
##
## Анимация в два слоя:
##   1) базовый — AnimationPlayer (стойка / ходьба / бег / прыжок / цельные приёмы);
##   2) накладной — «экшен» (удар, удар палкой, урон), который мы сами сэмплируем из клипа
##      и накладываем поверх базового. Если Тома двигается — только на верх тела (ноги
##      продолжают бежать → нет «скольжения по воздуху»), если стоит — на всё тело.
## AnimationPlayer работает в ручном режиме: сначала advance(), потом наш оверлей.

const MODELS := {
	"toma": "res://assets/characters/toma.glb",
	"amina": "res://assets/characters/amina.glb",
	"aruzhan": "res://assets/characters/aruzhan.glb",
	"symbat": "res://assets/characters/symbat.glb",
	"patsan": "res://assets/characters/patsan.glb",
	"apashka": "res://assets/characters/apashka.glb",
	"collector": "res://assets/characters/collector.glb",
}

## Рост в метрах. Тома — самая высокая.
const HEIGHTS := {"toma": 1.80, "amina": 1.75, "aruzhan": 1.75, "symbat": 1.75, "patsan": 1.78, "apashka": 1.58, "collector": 1.85}

## Анимации, которые крутятся по кругу.
const LOOPING := ["idle", "walk", "run", "standing_relax", "swagger", "fold_arms", "dribble",
	"dance_01", "dance_02", "dance_03", "dance_04", "sing_01", "sing_02", "flee_01", "cheer", "squat",
	"crouch_idle", "crouch_walk", "samba"]

## Какой кусок клипа играть (доли длины) — сам удар без долгого замаха/отхода.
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
	"throw": [0.05, 0.42],
	"squat": [0.25, 1.0],
}

const PUNCH_TIME := 0.42
const STICK_TIME := 0.48

## Позы, из которых собираются удары палкой (клип, доля длины).
const POSE_ARM_FORWARD := ["box_01", 0.29]   # рука выброшена вперёд на уровне плеч
const POSE_ARM_UP := ["slash", 0.29]         # рука над головой

var character := "toma"
var idle_name := "idle"
var force_full_body := false  # экшен на всё тело даже в движении (перекат)
var _crouch := false
var _crouch_w := 0.0
var _crouch_bones := {}
var _leg_len := Vector2.ZERO        # длина бедра и голени в метрах (меряем один раз)
const CROUCH_DROP := 0.36            # насколько опускается таз (м)
const CROUCH_THIGH := -70.0          # градусы вокруг поперечной оси модели: бедро вперёд
const CROUCH_KNEE := 100.0           # голень назад
const CROUCH_SPINE := 20.0           # наклон корпуса вперёд       # что играть стоя (у пацанов — «на кортах»)
var target_height := 1.75
var feet_y := -0.8

var anim: AnimationPlayer
var skeleton: Skeleton3D
var _inst: Node3D
var _names := {}              # короткое имя → полное имя в библиотеке
var _speed := 0.0
var _on_floor := true
var _vy := 0.0
var _locked := ""
var _air_t := 0.0
var _flash := 0.0
var _meshes: Array[MeshInstance3D] = []
var _hurt_mat: StandardMaterial3D
var _weapon_holder: Node3D
var _hand_bone := -1
var _swing_t := -1.0
var _swing_len := 0.48
var _swing_kind := 0
var _swing_w := 0.0
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_pts: Array = []     # [[base, tip, age], ...]
var _gnome_hat: Node3D
var _base_scale := 1.0

# накладной экшен
var _ov_anim: Animation = null
var _ov_from := 0.0
var _ov_to := 0.0
var _ov_t := 0.0
var _ov_speed := 1.0
var _ov_name := ""
var _ov_weight := 0.0
var _ov_full_body := true
var _ov_tracks: Array = []    # [[track_idx, bone_idx, is_upper], ...] для текущего _ov_anim
var _upper := {}              # bone_idx → true для верхней части тела
var _hips := -1
var _stick_anims: Array[Animation] = []


func _init(who := "toma") -> void:
	character = who
	target_height = HEIGHTS.get(who, 1.75)


func _ready() -> void:
	var path: String = MODELS.get(character, MODELS.toma)
	var scene: PackedScene = load(path)
	_inst = scene.instantiate()
	add_child(_inst)
	_inst.rotation.y = PI      # модели Tripo смотрят в +Z, игрок/враги — в -Z
	anim = _find(_inst, "AnimationPlayer") as AnimationPlayer
	skeleton = _find(_inst, "Skeleton3D") as Skeleton3D
	_collect_meshes(_inst)
	_fit_height()
	_setup_anims()
	_setup_bones()
	_setup_extras()
	_build_stick_anims()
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
	var re := RegEx.create_from_string("_\\d{3}$")
	for full in anim.get_animation_list():
		var short := String(full).get_slice("/", String(full).get_slice_count("/") - 1)
		short = re.sub(short.get_slice(".", 0), "")
		# AI-анимации Tripo называются текстом промпта — даём им короткие имена
		var low := short.to_lower()
		if low.contains("dodge roll"):
			short = "roll"
		elif low.contains("crouch idle") or low.contains("crouching idle"):
			short = "crouch_idle"
		elif low.contains("crouch walk") or low.contains("crouching walk") or low.contains("crouching forward walk"):
			short = "crouch_walk"
		elif low.contains("brazilian samba") or low.begins_with("samba "):
			short = "samba"
		elif low.contains("squat"):
			short = "squat"
		elif low.contains("slipper") or low.contains("throw"):
			short = "throw"
		_names[short] = full
		var a := anim.get_animation(full)
		a.loop_mode = Animation.LOOP_LINEAR if short in LOOPING else Animation.LOOP_NONE
	anim.playback_default_blend_time = 0.18
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _setup_bones() -> void:
	if skeleton == null:
		return
	_hips = skeleton.find_bone("mixamorig_Hips")
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		for key in ["Spine", "Neck", "Head", "Shoulder", "Arm", "Hand"]:
			if n.contains(key):
				_upper[i] = true
				break


func _setup_extras() -> void:
	# Палка — отдельный узел в мировых координатах: позиция = кисть, направление задаём сами
	# (кривая замаха), чтобы удар всегда шёл горизонтально через цель, а не в землю.
	_weapon_holder = Node3D.new()
	_weapon_holder.top_level = true
	add_child(_weapon_holder)
	if skeleton:
		_hand_bone = skeleton.find_bone("mixamorig_RightHand")
	_trail = MeshInstance3D.new()
	_trail.top_level = true
	_trail_mesh = ImmediateMesh.new()
	_trail.mesh = _trail_mesh
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.vertex_color_use_as_albedo = true
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail.material_override = tm
	add_child(_trail)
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


# ---------------------------------------------------------------- удары палкой (собираем сами)

## Снимок позы: bone_idx → Quaternion (локальное вращение кости) из клипа в момент frac.
func _sample_pose(clip: String, frac: float) -> Dictionary:
	var out := {}
	if not _names.has(clip):
		return out
	var a: Animation = anim.get_animation(_names[clip])
	var t := a.length * frac
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := skeleton.find_bone(String(a.track_get_path(ti).get_subname(0)))
		if bone >= 0:
			out[bone] = a.rotation_track_interpolate(ti, t)
	return out


func _twisted(pose: Dictionary, yaw_deg: float, bend_deg := 0.0) -> Dictionary:
	## Поворот корпуса: делим угол между тремя позвонками (вокруг их оси Y = вдоль кости).
	var p := pose.duplicate()
	for bn in ["mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2"]:
		var b := skeleton.find_bone(bn)
		if b >= 0 and p.has(b):
			var extra := Quaternion(Vector3.UP, deg_to_rad(yaw_deg / 3.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(bend_deg / 3.0))
			p[b] = (p[b] as Quaternion) * extra
	return p


func _make_anim(keys: Array, name: String) -> Animation:
	## keys = [[time, pose_dict], ...]
	var a := Animation.new()
	a.resource_name = name
	a.length = keys[keys.size() - 1][0]
	var bones := {}
	for k in keys:
		for b in k[1].keys():
			bones[b] = true
	for b in bones.keys():
		var ti := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(ti, NodePath("Armature/Skeleton3D:" + skeleton.get_bone_name(b)))
		for k in keys:
			if k[1].has(b):
				a.rotation_track_insert_key(ti, k[0], k[1][b])
	return a


func _build_stick_anims() -> void:
	if skeleton == null or not _names.has(POSE_ARM_FORWARD[0]):
		return
	var fwd := _sample_pose(POSE_ARM_FORWARD[0], POSE_ARM_FORWARD[1])
	var up := _sample_pose(POSE_ARM_UP[0], POSE_ARM_UP[1]) if _names.has(POSE_ARM_UP[0]) else fwd
	# 1 — горизонтальный удар справа налево
	_stick_anims.append(_make_anim([[0.0, _twisted(fwd, 70.0)], [0.16, _twisted(fwd, 10.0)],
		[0.3, _twisted(fwd, -55.0)], [0.48, _twisted(fwd, -40.0)]], "stick_1"))
	# 2 — обратный удар слева направо
	_stick_anims.append(_make_anim([[0.0, _twisted(fwd, -60.0)], [0.16, _twisted(fwd, -5.0)],
		[0.3, _twisted(fwd, 60.0)], [0.48, _twisted(fwd, 45.0)]], "stick_2"))
	# 3 — добивающий сверху вниз с наклоном корпуса
	_stick_anims.append(_make_anim([[0.0, _twisted(up, 20.0, -15.0)], [0.14, _twisted(up, 10.0, -10.0)],
		[0.3, _twisted(fwd, -10.0, 35.0)], [0.55, _twisted(fwd, -10.0, 30.0)]], "stick_3"))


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
		anim.play(_names[short])
	anim.speed_scale = speed


## Одноразовый экшен поверх базовой анимации. duration > 0 — уложить кусок клипа в это время.
func play_action(short: String, duration := 0.0) -> void:
	if anim == null or not _names.has(short):
		return
	var a: Animation = anim.get_animation(_names[short])
	var w: Array = CLIP_WINDOWS.get(short, [0.0, 1.0])
	_start_overlay(a, a.length * w[0], a.length * w[1], duration, short)


func _start_overlay(a: Animation, from: float, to: float, duration: float, label: String) -> void:
	_ov_anim = a
	_ov_from = from
	_ov_to = to
	_ov_t = from
	_ov_speed = (to - from) / duration if duration > 0.0 else 1.0
	_ov_name = label
	_ov_tracks.clear()
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := skeleton.find_bone(String(a.track_get_path(ti).get_subname(0)))
		if bone >= 0:
			_ov_tracks.append([ti, bone, _upper.has(bone)])


func is_acting() -> bool:
	return _ov_anim != null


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
	if _weapon_holder.get_child_count() > 0 and _stick_anims.size() == 3:
		var a := _stick_anims[combo_index % 3]
		_swing_kind = combo_index % 3
		_swing_len = STICK_TIME * (1.25 if _swing_kind == 2 else 1.0)
		_swing_t = 0.0
		_start_overlay(a, 0.0, a.length, _swing_len, a.resource_name)
		return
	var clips := ["box_01", "box_03", "box_02"]
	var c: String = clips[combo_index % 3]
	if not has_anim(c):
		for alt in ["box_01", "box_02", "box_03", "front_kick_01", "front_kick_02"]:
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
			play_action(c, 0.45)
			return


func double_jump() -> void:
	if has_anim("flip"):
		play_action("flip", 0.5)


## Прикрепить предмет к правой кисти (тапок апашки и т.п.). Координаты — в метрах.
func attach_to_hand(n: Node3D) -> void:
	if skeleton == null:
		add_child(n)
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = "mixamorig_RightHand"
	skeleton.add_child(ba)
	var holder := Node3D.new()
	holder.scale = Vector3.ONE / maxf(_base_scale, 0.001)
	ba.add_child(holder)
	holder.add_child(n)


## Падение/поражение: доиграть клип до конца и замереть.
func play_death() -> void:
	for c in ["defeat", "defeat_02"]:
		if has_anim(c):
			_ov_anim = null
			_locked = c
			anim.play(_names[c], 0.15)
			anim.speed_scale = 1.0
			return


func set_gnome(on: bool) -> void:
	_gnome_hat.visible = on


func attach_prop(scene: PackedScene, bone_name: String, offset: Vector3) -> void:
	if skeleton == null or scene == null:
		return
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var facing := global_basis * Basis(Vector3.UP, PI)
	var prop_pose := Transform3D(facing, pose.origin + global_basis * offset)
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	var prop := scene.instantiate() as Node3D
	prop.transform = pose.affine_inverse() * prop_pose
	attachment.add_child(prop)


func set_weapon(w: String) -> void:
	for c in _weapon_holder.get_children():
		c.queue_free()
	if w == "":
		return
	var path := "res://assets/models/items/%s.glb" % w
	if ResourceLoader.exists(path):
		# модель оружия: ось вдоль +Y, начало — торец рукояти; кулак держит ~10 см от торца
		var inst: Node3D = load(path).instantiate()
		inst.position = Vector3(0, -0.1, 0)
		_weapon_holder.add_child(inst)
	elif w == "stick":
		_weapon_holder.add_child(_make_stick())


func _make_stick() -> Node3D:
	## Деревянная палка-бита: рукоять с обмоткой в кулаке, конец смотрит вперёд из кулака.
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.36, 0.2)
	wood.roughness = 0.75
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.12, 0.12, 0.14)
	tape.roughness = 0.9
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.028
	cm.height = 0.95
	shaft.mesh = cm
	shaft.material_override = wood
	shaft.position = Vector3(0, 0.4, 0)
	root.add_child(shaft)
	var grip := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.033
	gm.bottom_radius = 0.033
	gm.height = 0.22
	grip.mesh = gm
	grip.material_override = tape
	root.add_child(grip)
	# Кость кисти Mixamo: Y — вдоль пальцев; палку разворачиваем поперёк ладони, из кулака вперёд.
	shaft.position = Vector3(0, 0.5, 0)
	grip.position = Vector3(0, 0.0, 0)
	return root


# ---------------------------------------------------------------- палка: кривая замаха

## Направление в пространстве персонажа (вперёд = -Z): yaw > 0 — влево, pitch > 0 — вверх.
static func _dir(yaw_deg: float, pitch_deg: float) -> Vector3:
	return Vector3(0, 0, -1).rotated(Vector3.RIGHT, deg_to_rad(pitch_deg)).rotated(Vector3.UP, deg_to_rad(yaw_deg))


## Кусочно-гладкая интерполяция по ключам [[u, value], ...]
static func _keys(u: float, k: Array) -> float:
	if u <= k[0][0]:
		return k[0][1]
	for i in range(1, k.size()):
		if u <= k[i][0]:
			var a: Array = k[i - 1]
			var b: Array = k[i]
			var a0: float = a[0]
			var b0: float = b[0]
			var f: float = (u - a0) / maxf(b0 - a0, 0.0001)
			return lerpf(a[1], b[1], f * f * (3.0 - 2.0 * f))
	return k[k.size() - 1][1]


func _swing_dir(u: float) -> Vector3:
	match _swing_kind:
		0:   # справа налево; попадание ~u=0.27 (HIT_DELAY игрока)
			return _dir(_keys(u, [[0.0, -115.0], [0.12, -100.0], [0.27, 0.0], [0.45, 80.0], [1.0, 70.0]]),
					_keys(u, [[0.0, 5.0], [0.27, -8.0], [1.0, -20.0]]))
		1:   # слева направо
			return _dir(_keys(u, [[0.0, 110.0], [0.12, 95.0], [0.27, 0.0], [0.45, -80.0], [1.0, -70.0]]),
					_keys(u, [[0.0, 5.0], [0.27, -8.0], [1.0, -20.0]]))
		_:   # сверху вниз
			return _dir(_keys(u, [[0.0, -10.0], [1.0, 5.0]]),
					_keys(u, [[0.0, 115.0], [0.1, 120.0], [0.22, -20.0], [0.35, -45.0], [1.0, -40.0]]))


func _swing_body_yaw(u: float) -> float:
	if _swing_kind == 2:
		return 0.0
	var sgn := 1.0 if _swing_kind == 0 else -1.0
	return deg_to_rad(sgn * _keys(u, [[0.0, -35.0], [0.12, -30.0], [0.3, 15.0], [0.5, 35.0], [1.0, 25.0]]))


func _update_stick(delta: float) -> void:
	if _weapon_holder.get_child_count() == 0 or skeleton == null or _hand_bone < 0:
		_trail.visible = false
		return
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(_hand_bone)
	var xf := global_transform
	var sc := xf.basis.get_scale().x
	# покой: палка опущена вниз-вперёд вдоль ноги
	var idle_dir := _dir(-20.0, -70.0)
	var dir := idle_dir
	var body_yaw := 0.0
	if _swing_t >= 0.0:
		_swing_t += delta
		var u := _swing_t / _swing_len
		_swing_w = 1.0 if u < 0.85 else clampf((1.25 - u) / 0.4, 0.0, 1.0)
		if u >= 1.25:
			_swing_t = -1.0
			_swing_w = 0.0
		dir = idle_dir.slerp(_swing_dir(minf(u, 1.0)), _swing_w)
		body_yaw = _swing_body_yaw(minf(u, 1.0)) * _swing_w
	if _inst:
		_inst.rotation.y = lerp_angle(_inst.rotation.y, PI + body_yaw, 1.0 - exp(-delta * 30.0))
	var wdir := (xf.basis.orthonormalized() * dir).normalized()
	var side := wdir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = xf.basis.x
	side = side.normalized()
	var fwd := side.cross(wdir).normalized()
	var grip := hand.origin + hand.basis.y.normalized() * 0.07 * sc
	_weapon_holder.global_transform = Transform3D(Basis(side, wdir, fwd).scaled(Vector3.ONE * sc), grip)
	# шлейф от конца палки во время замаха
	var swinging := _swing_t >= 0.0 and _swing_w > 0.5 and _swing_t / _swing_len > 0.08 and _swing_t / _swing_len < 0.6
	for p in _trail_pts:
		p[2] += delta
	if swinging:
		_trail_pts.push_front([grip + wdir * 0.35 * sc, grip + wdir * 1.0 * sc, 0.0])
	while _trail_pts.size() > 0 and (_trail_pts.back()[2] > 0.14 or _trail_pts.size() > 14):
		_trail_pts.pop_back()
	_trail_mesh.clear_surfaces()
	_trail.visible = _trail_pts.size() >= 2
	if _trail.visible:
		_trail.global_transform = Transform3D.IDENTITY
		_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _trail_pts.size():
			var p: Array = _trail_pts[i]
			var a := clampf(1.0 - p[2] / 0.14, 0.0, 1.0) * (1.0 - float(i) / _trail_pts.size())
			_trail_mesh.surface_set_color(Color(1.0, 0.95, 0.75, 0.0))
			_trail_mesh.surface_add_vertex(p[0])
			_trail_mesh.surface_set_color(Color(1.0, 0.9, 0.6, 0.85 * a))
			_trail_mesh.surface_add_vertex(p[1])
		_trail_mesh.surface_end()


# ---------------------------------------------------------------- логика анимаций

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		for mi in _meshes:
			mi.material_overlay = _hurt_mat if _flash > 0.0 else null
	if anim == null:
		return
	_update_base(delta)
	anim.advance(delta)
	_apply_overlay(delta)
	_crouch_w = move_toward(_crouch_w, 1.0 if _crouch else 0.0, delta * 7.0)
	if _crouch_w > 0.001 and not has_anim("crouch_walk"):
		_apply_crouch(_crouch_w)
	_update_stick(delta)


## Присед: своя анимация, если есть (crouch_idle / crouch_walk из Tripo), иначе сгибаем ноги процедурно.
func set_crouch(on: bool) -> void:
	_crouch = on


func _apply_crouch(w: float) -> void:
	if skeleton == null:
		return
	if _crouch_bones.is_empty():
		for k in ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "Spine", "Spine1"]:
			_crouch_bones[k] = skeleton.find_bone("mixamorig_" + k)
	var e := w * w * (3.0 - 2.0 * w)
	if _leg_len == Vector2.ZERO:
		var ul: int = _crouch_bones["LeftUpLeg"]
		var lg: int = _crouch_bones["LeftLeg"]
		var ft := skeleton.find_bone("mixamorig_LeftFoot")
		if ul >= 0 and lg >= 0 and ft >= 0:
			var gs := skeleton.global_basis.get_scale().y
			_leg_len = Vector2(skeleton.get_bone_rest(lg).origin.length(), skeleton.get_bone_rest(ft).origin.length()) * gs
	if _hips >= 0:
		# опускаем таз ровно настолько, чтобы стопы остались на земле
		var th := deg_to_rad(absf(CROUCH_THIGH))
		var sh := deg_to_rad(absf(CROUCH_KNEE) - absf(CROUCH_THIGH))
		var drop := (_leg_len.x * (1.0 - cos(th)) + _leg_len.y * (1.0 - cos(sh))) * 1.1
		if drop <= 0.0:
			drop = CROUCH_DROP
		var sk_scale := maxf(skeleton.global_basis.get_scale().y, 0.0001)
		var hp := skeleton.get_bone_pose_position(_hips)
		skeleton.set_bone_pose_position(_hips, hp + Vector3(0, -drop * e / sk_scale, 0))
	# порядок важен: сначала родители (бедро), потом дети (колено)
	for k in ["LeftUpLeg", "RightUpLeg"]:
		_bend(_crouch_bones[k], CROUCH_THIGH * e)
	for k in ["LeftLeg", "RightLeg"]:
		_bend(_crouch_bones[k], CROUCH_KNEE * e)
	_bend(_crouch_bones["Spine"], CROUCH_SPINE * e * 0.5)
	_bend(_crouch_bones["Spine1"], CROUCH_SPINE * e * 0.5)


## Поворот кости вокруг поперечной оси МОДЕЛИ (X скелета), а не своей локальной оси —
## у левой и правой ноги Mixamo локальные оси зеркальны.
func _bend(bone: int, deg: float) -> void:
	if bone < 0:
		return
	var parent := skeleton.get_bone_parent(bone)
	var parent_rot := Quaternion.IDENTITY
	if parent >= 0:
		parent_rot = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var axis := (parent_rot.inverse() * Vector3.RIGHT).normalized()
	var q := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, Quaternion(axis, deg_to_rad(deg)) * q)


func _update_base(delta: float) -> void:
	if _locked != "":
		return
	if not _on_floor:
		_air_t += delta
		if _air_t > 0.08 and has_anim("jump"):
			var jl := anim_length("jump")
			if anim.current_animation != _names["jump"]:
				anim.play(_names["jump"], 0.1)
				anim.seek(jl * 0.12, true)
			anim.speed_scale = 0.9 if _vy > 0.0 else 0.5
			if anim.current_animation_position > jl * 0.45:
				anim.seek(jl * 0.25, true)
		return
	_air_t = 0.0
	if _crouch and has_anim("crouch_walk"):
		if _speed > 0.3:
			play_loop("crouch_walk", clampf(_speed / 2.0, 0.8, 1.5))
		else:
			play_loop("crouch_idle" if has_anim("crouch_idle") else "crouch_walk", 1.0 if has_anim("crouch_idle") else 0.0)
		return
	if _speed > 3.5:
		play_loop("run", clampf(_speed / 6.5, 0.8, 1.5))
	elif _speed > 0.3:
		play_loop("walk", clampf(_speed / 2.0, 0.8, 1.6))
	else:
		play_loop(idle_name if has_anim(idle_name) else "idle")


func _apply_overlay(delta: float) -> void:
	if _ov_anim == null:
		_ov_weight = 0.0
		return
	_ov_t += delta * _ov_speed
	var span := maxf(_ov_to - _ov_from, 0.001)
	var k := (_ov_t - _ov_from) / span
	if k >= 1.0:
		_ov_anim = null
		return
	# плавный вход/выход экшена
	_ov_weight = clampf(minf(k / 0.12, (1.0 - k) / 0.2), 0.0, 1.0)
	_ov_full_body = force_full_body or (_on_floor and _speed < 1.2)
	for tr in _ov_tracks:
		var is_upper: bool = tr[2]
		if not is_upper and not _ov_full_body:
			continue
		var bone: int = tr[1]
		if bone == _hips and not _ov_full_body:
			continue
		var q := _ov_anim.rotation_track_interpolate(tr[0], _ov_t)
		var cur := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, cur.slerp(q, _ov_weight))
