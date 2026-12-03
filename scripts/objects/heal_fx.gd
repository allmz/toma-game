extends Node3D
## Лечение за Bueno: зелёные плюсики поднимаются вокруг Томы и «+HP».

var _t := 0.0
static var _plus_mesh: Mesh


static func _make_plus() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in [Rect2(-0.05, -0.15, 0.1, 0.3), Rect2(-0.15, -0.05, 0.3, 0.1)]:
		var a := Vector3(r.position.x, r.position.y, 0)
		var b := Vector3(r.end.x, r.position.y, 0)
		var c := Vector3(r.end.x, r.end.y, 0)
		var d := Vector3(r.position.x, r.end.y, 0)
		for v in [a, b, c, a, c, d]:
			st.add_vertex(v)
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(0.45, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 1.0, 0.45)
	mat.emission_energy_multiplier = 2.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mat)
	return m


func _ready() -> void:
	if _plus_mesh == null:
		_plus_mesh = _make_plus()
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.7
	p.amount = 8
	p.lifetime = 0.7
	p.mesh = _plus_mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.55
	p.emission_ring_inner_radius = 0.3
	p.emission_ring_height = 0.6
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.2
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	add_child(p)
	p.emitting = true
	var lbl := Label3D.new()
	lbl.text = "+HP"
	lbl.font_size = 64
	lbl.outline_size = 16
	lbl.modulate = Color(0.55, 1.0, 0.6)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.pixel_size = 0.004
	lbl.position = Vector3(randf_range(-0.3, 0.3), 1.0, 0)
	add_child(lbl)
	var tw := create_tween().set_parallel()
	tw.tween_property(lbl, "position:y", 1.6, 0.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6).set_delay(0.2)


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.9:
		queue_free()
