extends Node3D
## Эффект попадания: вспышка-звезда, искры-штрихи и кольцо ударной волны. Сам удаляется.

var strength := 1.0
var _t := 0.0
var _star: MeshInstance3D
var _ring: MeshInstance3D
var _star_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D

static var _star_tex: ImageTexture


static func _make_star_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) / 2.0
	for y in n:
		for x in n:
			var d := Vector2(x, y) - c
			var r := d.length() / (n / 2.0)
			var a := atan2(d.y, d.x)
			# 8-лучевая «комиксная» звезда + мягкое ядро
			var spikes := pow(absf(cos(a * 4.0)), 18.0) * 0.75 + 0.25
			var v := clampf((spikes - r) * 3.0, 0.0, 1.0)
			v = maxf(v, clampf(1.0 - r * 2.2, 0.0, 1.0))
			img.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(img)


func _ready() -> void:
	if _star_tex == null:
		_star_tex = _make_star_tex()
	_star = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_star.mesh = q
	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_star_mat.albedo_texture = _star_tex
	_star_mat.albedo_color = Color(1, 0.92, 0.6)
	_star_mat.no_depth_test = true
	_star.material_override = _star_mat
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.rotation.z = randf() * TAU
	add_child(_star)

	_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.9
	tor.outer_radius = 1.0
	tor.rings = 24
	tor.ring_segments = 6
	_ring.mesh = tor
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1, 1, 1, 0.8)
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = int(14 * strength)
	sparks.lifetime = 0.35
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 8.0 * strength
	sparks.gravity = Vector3(0, -6, 0)
	sparks.damping_min = 6.0
	sparks.damping_max = 10.0
	sparks.particle_flag_align_y = true
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.2
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.22, 0.025)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1, 0.95, 0.7)
	sm.emission_enabled = true
	sm.emission = Color(1, 0.8, 0.3)
	sm.emission_energy_multiplier = 2.0
	bm.material = sm
	sparks.mesh = bm
	add_child(sparks)
	sparks.emitting = true


func _process(delta: float) -> void:
	_t += delta
	var k := _t / 0.22
	var s := (0.4 + ease(minf(k, 1.0), 0.3) * 0.9) * strength
	_star.scale = Vector3.ONE * s
	_star_mat.albedo_color.a = clampf(1.0 - k, 0.0, 1.0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_ring.look_at(cam.global_position, Vector3.UP)
		_ring.rotate_object_local(Vector3.RIGHT, PI / 2)
	_ring.scale = Vector3.ONE * (0.2 + k * 0.7) * strength
	_ring_mat.albedo_color.a = clampf(0.8 - k, 0.0, 1.0)
	if _t > 0.45:
		queue_free()
