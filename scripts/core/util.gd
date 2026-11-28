extends RefCounted
## Вспомогательные функции: мультяшные материалы и быстрые меши-плейсхолдеры.

static func make_mat(color: Color, toon := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if toon:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	return m


static func glow_mat(color: Color, energy := 1.0) -> StandardMaterial3D:
	var m := make_mat(color, false)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func box(size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = make_mat(color)
	mi.mesh = bm
	mi.position = pos
	return mi


static func sphere(radius: float, color: Color, pos := Vector3.ZERO, height := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0 if height < 0.0 else height
	sm.material = make_mat(color)
	mi.mesh = sm
	mi.position = pos
	return mi


static func capsule(radius: float, height: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.material = make_mat(color)
	mi.mesh = cm
	mi.position = pos
	return mi


static func cylinder(radius: float, height: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.material = make_mat(color)
	mi.mesh = cm
	mi.position = pos
	return mi


static func label3d(text: String, pos: Vector3, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.outline_size = int(size / 5.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return l
