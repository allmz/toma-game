extends Node3D
## Стайка голубей: клюют, ходят. Подойдёшь ближе 4 м — с хлопаньем крыльев взлетают и улетают,
## через ~10 секунд возвращаются. Вся стая — два MultiMesh (тела и крылья), т.е. две отрисовки.

var count := 6
var radius := 1.8

var _birds: Array = []        # {pos, home, yaw, pitch, phase, vel}
var _state := "ground"        # ground | fly | gone
var _t := 0.0
var _player: Node3D
var _bodies: MultiMeshInstance3D
var _wings: MultiMeshInstance3D

static var _body_mesh: ArrayMesh
static var _wing_mesh: ArrayMesh
static var _mat: StandardMaterial3D


static func _add_ellipsoid(st: SurfaceTool, r: Vector3, c: Color, pos: Vector3) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(c)
		st.set_normal((norms[i] / r).normalized())
		st.add_vertex(verts[i] * r + pos)


static func _build_meshes() -> void:
	if _body_mesh:
		return
	var grey := Color(0.56, 0.58, 0.66)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ellipsoid(st, Vector3(0.11, 0.1, 0.17), grey, Vector3(0, 0.12, 0))                     # тело
	_add_ellipsoid(st, Vector3(0.06, 0.06, 0.06), grey.darkened(0.15), Vector3(0, 0.2, -0.12))    # голова
	_add_ellipsoid(st, Vector3(0.065, 0.05, 0.06), Color(0.35, 0.62, 0.52), Vector3(0, 0.17, -0.09))   # переливчатая шейка
	_add_ellipsoid(st, Vector3(0.015, 0.015, 0.03), Color(0.9, 0.75, 0.5), Vector3(0, 0.2, -0.18))   # клюв
	_add_ellipsoid(st, Vector3(0.05, 0.03, 0.1), grey.darkened(0.3), Vector3(0, 0.12, 0.17))      # хвост
	_body_mesh = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ellipsoid(st, Vector3(0.1, 0.02, 0.11), grey.lightened(0.1), Vector3(0.08, 0, 0.02))      # крыло: шарнир в начале координат
	_wing_mesh = st.commit()
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.75
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func _make_mm(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	mi.extra_cull_margin = 30.0    # улетающие голуби не должны пропадать из-за старой рамки
	add_child(mi)
	return mi


func _ready() -> void:
	_build_meshes()
	_bodies = _make_mm(_body_mesh, count)
	_wings = _make_mm(_wing_mesh, count * 2)
	for i in count:
		var a := randf() * TAU
		var home := Vector3(cos(a), 0, sin(a)) * randf_range(0.2, radius)
		var tint := Color.WHITE.darkened(randf_range(0.0, 0.35))
		_birds.append({"pos": home, "home": home, "yaw": randf() * TAU, "pitch": 0.0,
				"phase": randf() * TAU, "vel": Vector3.ZERO})
		_bodies.multimesh.set_instance_color(i, tint)
		_wings.multimesh.set_instance_color(i * 2, tint)
		_wings.multimesh.set_instance_color(i * 2 + 1, tint)
	_update(0.0)


func _update(flap: float) -> void:
	for i in _birds.size():
		var b: Dictionary = _birds[i]
		var basis := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, b.pitch)
		var xf := Transform3D(basis, b.pos)
		_bodies.multimesh.set_instance_transform(i, xf)
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			var wb := Basis(Vector3.BACK, flap * s) * Basis.from_scale(Vector3(s, 1, 1))   # сначала зеркалим, потом машем
			_wings.multimesh.set_instance_transform(i * 2 + side, xf * Transform3D(wb, Vector3(s * 0.08, 0.15, 0)))


func _process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	match _state:
		"ground":
			for b in _birds:
				b.phase += delta * randf_range(2.0, 4.0)
				b.pitch = -maxf(0.0, sin(b.phase)) * 0.45    # клюёт
				if randf() < delta * 0.4:
					b.yaw += randf_range(-1.0, 1.0)
				var fwd := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
				var np: Vector3 = b.pos + fwd * delta * 0.12
				if np.distance_to(b.home) < radius:
					b.pos = np
			_update(0.0)
			if _player and _player.global_position.distance_to(global_position) < 4.0:
				_state = "fly"
				_t = 0.0
				for b in _birds:
					var away: Vector3 = to_global(b.pos) - _player.global_position
					away.y = 0.0
					b.vel = away.normalized() * randf_range(3.0, 5.0) + Vector3(0, randf_range(4.0, 6.0), 0)
		"fly":
			for b in _birds:
				b.pos += b.vel * delta
				b.vel.y += delta * 0.8
				b.pitch = 0.4
				b.yaw = atan2(-b.vel.x, -b.vel.z)
			_update(sin(_t * 28.0) * 0.9)
			if _t > 3.5:
				_state = "gone"
				_t = 0.0
				visible = false
		"gone":
			if _t > 10.0 and (_player == null or _player.global_position.distance_to(global_position) > 12.0):
				_state = "ground"
				visible = true
				for b in _birds:
					b.pos = b.home
					b.pitch = 0.0
				_update(0.0)
