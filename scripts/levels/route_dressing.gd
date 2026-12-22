extends RefCounted
## Декоративная геометрия городских маршрутов, сгруппированная по материалам.

const Util = preload("res://scripts/core/util.gd")

var _level: Node3D
var _boxes: Dictionary = {}


func build(level: Node3D, route: String, accent: Color) -> void:
	_level = level
	if route not in ["basketball", "medeu", "heaven"]:
		_ceiling(route, accent)
	match route:
		"loans": _office(accent)
		"turan": _campus(accent)
		"mall": _mall(accent)
		"pc_club": _pc_club(accent)
		"basketball": _court(accent)
		"casino": _casino(accent)
		"karaoke": _stage(accent, false)
		"concert": _stage(accent, true)
		"medeu": _mountain(accent)
		"heaven": _heaven(accent)
	_arena_finish(route, accent)
	_flush()


func _box(pos: Vector3, size: Vector3, color: Color, emission := 0.0, roof := false, yaw := 0.0) -> void:
	var key := [color, emission, roof]
	if not _boxes.has(key):
		_boxes[key] = []
	_boxes[key].append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled_local(size), pos))


func _flush() -> void:
	for key in _boxes:
		var mesh := BoxMesh.new()
		var tint: Color = key[0]
		var energy: float = key[1]
		mesh.material = Util.glow_mat(tint, energy) if energy > 0 else Util.make_mat(tint, false)
		var placements: Array = _boxes[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = placements.size()
		for i in placements.size():
			multi.set_instance_transform(i, placements[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = multi
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key[2]:
			inst.layers = 1 << 19 # пропустить на снимке мини-карты
		_level.add_child(inst)


func _ceiling(route: String, accent: Color) -> void:
	var frame := Color(0.31, 0.34, 0.39)
	var soffit := Color(0.76, 0.79, 0.79)
	if route in ["pc_club", "casino", "karaoke", "concert"]:
		soffit = accent.darkened(0.65)
	for z in [8.0, 26.8, 45.6, 64.4, 83.2]:
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 6.45, 6.35, z), Vector3(5.1, 0.32, 10.1), soffit, 0, true)
			_box(Vector3(side * 3.7, 6.17, z), Vector3(0.19, 0.25, 10.25), frame, 0, true)
			_box(Vector3(side * 5.75, 6.14, z), Vector3(0.14, 0.025, 4.4), accent.lightened(0.45), 0.55, true)
		_box(Vector3(0, 6.35, z + 5.1), Vector3(18, 0.20, 0.22), frame, 0, true)


func _office(accent: Color) -> void:
	for z in [5, 22, 42, 63, 81]:
		_level.add_instanced("scenery/filing_cabinet", Vector3(-8.1, 0, z), 90)
		_level.add_instanced("scenery/planter", Vector3(8.15, 0, z + 1), z * 7)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 8.92, 0.35, z + 4), Vector3(0.12, 0.35, 8.0), accent.darkened(0.28))
	_box(Vector3(0, 3.55, 95.96), Vector3(8.5, 0.42, 0.14), accent, 0.25)


func _campus(accent: Color) -> void:
	for z in [10, 29, 48]:
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 8.88, 2.55, z), Vector3(0.14, 1.38, 4.1), Color(0.23, 0.35, 0.35))
			_box(Vector3(side * 8.76, 1.79, z), Vector3(0.23, 0.09, 4.18), accent.lightened(0.35))
			_level.add_instanced("scenery/bench", Vector3(side * 7.5, 0, z + 4), 90 * side)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 1.91, 0.095, z), Vector3(0.075, 0.022, 3.88), accent.lightened(0.28), 0.35)


func _mall(accent: Color) -> void:
	for z in [8, 26, 46, 66, 84]:
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 8.39, 3.3, z), Vector3(0.27, 0.31, 5.4), accent, 0.72)
			_box(Vector3(side * 7.9, 4.15, z), Vector3(1.88, 0.22, 6.2), Color(0.84, 0.79, 0.79))
			_box(Vector3(side * 7.0, 4.62, z), Vector3(0.10, 0.72, 5.9), Color(0.58, 0.78, 0.82))
			_level.add_instanced("scenery/planter", Vector3(side * 5.7, 0, z + 3.5))


func _pc_club(accent: Color) -> void:
	var trim := Color(0.085, 0.11, 0.18)
	for z in [8, 26, 45, 66, 85]:
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 8.83, 0.95, z), Vector3(0.18, 1.9, 12), trim)
			_box(Vector3(side * 8.72, 1.65, z), Vector3(0.07, 0.053, 11.8), accent, 1.25)
			_box(Vector3(side * 3.2, 0.004, z), Vector3(0.045, 0.01, 8.5), accent, 0.25)


func _court(accent: Color) -> void:
	var chalk := Color(0.90, 0.86, 0.77)
	for z in [8, 27, 47, 69, 85]:
		for side in [-1.0, 1.0]:
			_level.add_instanced("scenery/bench", Vector3(side * 7.8, 0, z), side * -90.0)
		for i in 12:
			var a := TAU * i / 12.0
			_box(Vector3(cos(a) * 1.35, 0.017, z + sin(a) * 1.35),
				Vector3(0.072, 0.018, 0.71), chalk, 0, false, -rad_to_deg(a))
	for z in range(4, 94, 8):
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 8.5, 1.35, z), Vector3(0.10, 2.7, 0.10), accent.darkened(0.5))


func _casino(accent: Color) -> void:
	for z in [8.5, 28.0, 47.0, 67.0, 85.0]:
		_box(Vector3(0, 0.007, z), Vector3(3.5, 0.014, 12.5), Color(0.27, 0.11, 0.25))
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 1.73, 0.017, z), Vector3(0.035, 0.014, 12.5), Color(0.82, 0.64, 0.24))
			_box(Vector3(side * 8.85, 4.18, z), Vector3(0.13, 0.13, 10.5), accent, 1.16)


func _stage(accent: Color, concert: bool) -> void:
	var steel := Color(0.16, 0.19, 0.26)
	for z in ([8, 27, 46, 65, 73, 87] if concert else [10, 29, 49, 69, 86]):
		for side in [-1.0, 1.0]:
			if not concert:
				_level.add_instanced("scenery/chair_booth", Vector3(side * 7.6, 0, z + 2.0), side * -90)
			_box(Vector3(side * 7.7, 2.6, z), Vector3(0.10, 5.2, 0.10), steel)
		for h in [5.0, 5.48]:
			_box(Vector3(0, h, z), Vector3(15.5, 0.08, 0.14), steel, 0, true)
		for x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			_box(Vector3(x, 4.98, z), Vector3(0.19, 0.12, 0.40), accent.lightened(0.20), 1.0, true)


func _mountain(accent: Color) -> void:
	for z in [4.0, 11.0, 23.0, 29.0, 44.0, 52.0, 66.0, 75.0, 86.0]:
		var ground: float = _level._ground_y(z)
		for side in [-1.0, 1.0]:
			_level.add_instanced("scenery/spruce", Vector3(side * (10.1 + fmod(z, 2.3)), ground - .8, z), z * 12.0)
			_box(Vector3(side * 8.9, ground - 0.8, z), Vector3(4.0, 1.4, 4.1), accent.darkened(0.56), 0, false, z * 9)
	_box(Vector3(0, 7.12, 95.8), Vector3(10.6, 5.3, 0.44), Color(0.74, 0.82, 0.78))
	_box(Vector3(0, 9.65, 95.4), Vector3(12.1, 0.22, 1.4), Color(0.21, 0.38, 0.40))


func _heaven(accent: Color) -> void:
	var marble := Color(0.93, 0.88, 0.75)
	for z in [9, 28, 47, 64, 72, 87]:
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 5.9, 1.95, z), Vector3(0.38, 3.9, 0.38), marble)
			_box(Vector3(side * 5.9, 3.88, z), Vector3(0.68, 0.17, 0.68), accent, 0.35)
			_box(Vector3(side * 5.9, 0.1, z), Vector3(0.72, 0.20, 0.72), marble)
			_box(Vector3(side * 4.0, 0.012, z), Vector3(0.06, 0.023, 7.6), accent, 0.12)


func _arena_finish(route: String, accent: Color) -> void:
	var floor_y: float = _level._ground_y(73)
	var border := accent.darkened(0.36)
	var pale := accent.lightened(0.36)
	for side in [-1.0, 1.0]:
		var x: float = side * 5.7
		_box(Vector3(x, floor_y + 2.70, 75.65), Vector3(4.65, 2.4, 0.085), border)
		_box(Vector3(x, floor_y + 3.83, 75.58), Vector3(4.6, 0.093, 0.075), pale, 0.28)
		_box(Vector3(x, floor_y + 1.57, 75.58), Vector3(4.6, 0.091, 0.075), pale, 0.28)
		for offset in [-1.8, 0.0, 1.8]:
			_box(Vector3(x + offset, floor_y + 2.69, 75.56), Vector3(0.045, 2.22, 0.052), pale)
		_box(Vector3(side * 7.45, floor_y + 0.015, 68.25), Vector3(0.06, 0.02, 11.0), pale)
		if route in ["loans", "turan", "mall", "pc_club", "karaoke", "casino"]:
			_level.add_instanced("scenery/planter", Vector3(side * 7.2, floor_y, 73.55), 32 * side)
