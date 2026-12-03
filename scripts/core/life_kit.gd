extends RefCounted
## «Живость» уровней: цветы и трава (MultiMesh с ветром), рисунки мелом, бабочки, тополиный пух,
## горы на горизонте, качание деревьев и белья, голуби, коты. Всё дешёвое: одна-две отрисовки на группу.

const TEX := "res://assets/textures/life/"
const PigeonsScript = preload("res://scripts/objects/pigeons.gd")
const ButterfliesScript = preload("res://scripts/objects/butterflies.gd")

# индексы в атласе flowers.png (4×2)
const GRASS := 0
const DANDELION := 1
const PUFF := 2
const TULIP_RED := 3
const TULIP_YELLOW := 4
const DAISY := 5
const MARIGOLD := 6
const PETUNIA := 7

const MEADOW := [GRASS, GRASS, GRASS, GRASS, DANDELION, DANDELION, PUFF, DAISY]
const BED := [TULIP_RED, TULIP_YELLOW, MARIGOLD, PETUNIA, DAISY, MARIGOLD]
const WEEDS := [GRASS, GRASS, GRASS, DANDELION, PUFF]

static var _flower_mat: ShaderMaterial
static var _cross_mesh: ArrayMesh
static var _chalk_mats := {}

const FLOWER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 0.12;
varying float cell;
void vertex() {
	cell = INSTANCE_CUSTOM.r * 8.0;
	float h = VERTEX.y;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.7 + wp.x * 0.37 + wp.z * 0.29 + INSTANCE_CUSTOM.g * 6.28;
	VERTEX.x += sin(t) * wind * h * h;
	VERTEX.z += cos(t * 0.83) * wind * 0.6 * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	float c = floor(cell + 0.5);
	vec2 uv = vec2((mod(c, 4.0) + UV.x) / 4.0, (floor(c / 4.0) + UV.y) / 2.0);
	vec4 tx = texture(atlas, uv);
	ALBEDO = tx.rgb * mix(0.8, 1.05, UV.y < 0.98 ? 1.0 - UV.y : 0.0);
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25, 0.3, 0.15);
}
"""


static func _flowers_material() -> ShaderMaterial:
	if _flower_mat == null:
		var sh := Shader.new()
		sh.code = FLOWER_SHADER
		_flower_mat = ShaderMaterial.new()
		_flower_mat.shader = sh
		_flower_mat.set_shader_parameter("atlas", load(TEX + "flowers.png"))
	return _flower_mat


static func _cross() -> ArrayMesh:
	## Две перекрещенные плоскости 1×1, низ на y = 0 — классика для травы и цветов.
	if _cross_mesh:
		return _cross_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0, PI / 2.0]:
		var dx := Vector3(cos(a), 0, sin(a)) * 0.5
		var v := [-dx, dx, dx + Vector3.UP, -dx + Vector3.UP]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(v[i])
	_cross_mesh = st.commit()
	return _cross_mesh


## Цветы/трава в прямоугольнике center ± size/2 (по XZ, y — уровень земли).
static func flowers(parent: Node3D, center: Vector3, size: Vector2, count: int, kinds: Array,
		scale_range := Vector2(0.38, 0.62), seed := 0) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed != 0 else hash(center)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _cross()
	mm.instance_count = count
	for i in count:
		var s := rng.randf_range(scale_range.x, scale_range.y)
		var kind: int = kinds[rng.randi() % kinds.size()]
		if kind == GRASS:
			s *= 0.85
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.1, s, s * 1.1))
		var p := Vector3(rng.randf_range(-size.x, size.x) * 0.5, 0, rng.randf_range(-size.y, size.y) * 0.5)
		mm.set_instance_transform(i, Transform3D(b, p))
		mm.set_instance_custom_data(i, Color(kind / 8.0, rng.randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _flowers_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = center
	mi.visibility_range_end = 55.0
	mi.visibility_range_end_margin = 4.0
	parent.add_child(mi)
	return mi


## Цветы по кругу (клумба-покрышка, круглая клумба).
static func flower_ring(parent: Node3D, center: Vector3, radius: float, count: int, kinds: Array, seed := 0) -> MultiMeshInstance3D:
	var mi := flowers(parent, center, Vector2(radius * 2, radius * 2), count, kinds, Vector2(0.3, 0.5), seed)
	var mm := mi.multimesh
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(center) + 7
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		t.origin = Vector3(cos(a) * r, 0, sin(a) * r)
		mm.set_instance_transform(i, t)
	return mi


## Рисунок мелом на асфальте.
static func chalk(parent: Node3D, name: String, pos: Vector3, size: Vector2, yaw_deg := 0.0) -> MeshInstance3D:
	if not _chalk_mats.has(name):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX + "chalk_%s.png" % name)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.render_priority = -1
		_chalk_mats[name] = m
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _chalk_mats[name]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0.015, 0)
	mi.rotation_degrees.y = yaw_deg
	mi.visibility_range_end = 50.0
	parent.add_child(mi)
	return mi


## Рисунок мелом/маркером на стене (вертикальная плоскость, смотрит в +Z, повёрнута на yaw).
static func wall_chalk(parent: Node3D, name: String, pos: Vector3, size: Vector2, yaw_deg: float) -> MeshInstance3D:
	var mi := chalk(parent, name, Vector3.ZERO, size, 0.0)
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	return mi


## Картина на стене (мурал): плоскость, смотрящая в normal_dir.
static func mural(parent: Node3D, tex: String, pos: Vector3, size: Vector2, yaw_deg: float) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + tex)
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	qm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func pigeons(parent: Node3D, pos: Vector3, count := 6, radius := 1.8) -> Node3D:
	var p := PigeonsScript.new()
	p.count = count
	p.radius = radius
	p.position = pos
	parent.add_child(p)
	return p


static func butterflies(parent: Node3D, center: Vector3, count := 4, radius := 5.0) -> Node3D:
	var b := ButterfliesScript.new()
	b.count = count
	b.radius = radius
	b.position = center
	parent.add_child(b)
	return b


## Тополиный пух: облачко частиц вокруг игрока (следует за ним, сами пушинки летят в мире).
static func fluff(parent: Node3D, amount := 70) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-20, -6, -20), Vector3(40, 14, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 3, 16)
	pm.direction = Vector3(1, 0.1, 0.4)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0.12, -0.04, 0.06)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.15, 1))
	curve.add_point(Vector2(0.85, 1))
	curve.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + "fluff.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1, 1, 0.97, 0.9)
	qm.material = m
	p.draw_pass_1 = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_script(load("res://scripts/objects/follow_player.gd"))
	parent.add_child(p)
	return p


## Горы на горизонте (Заилийский Алатау): кольцо-хребет со снежными шапками.
## from_deg..to_deg — сектор (0° = +Z, 90° = +X), radius — расстояние.
static func mountains(parent: Node3D, center: Vector3, radius: float, from_deg: float, to_deg: float,
		max_h: float, seed := 3, snow := true, rock := Color(0.42, 0.48, 0.72), haze := 0.25) -> MeshInstance3D:
	const SKY := Color(0.62, 0.8, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var peaks := []
	var a := from_deg
	while a < to_deg:
		peaks.append([deg_to_rad(a), rng.randf_range(0.45, 1.0) * max_h])
		a += rng.randf_range(3.0, 9.0)
	var segs := int((to_deg - from_deg) * 2.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := []
	for i in segs + 1:
		var ang := deg_to_rad(lerpf(from_deg, to_deg, float(i) / segs))
		var h := 0.0
		for pk in peaks:
			var d := absf(ang - float(pk[0])) * radius
			h = maxf(h, float(pk[1]) - d * 0.75)
		h += sin(ang * 37.0) * max_h * 0.03
		# края сектора уходят вниз, чтобы не было обрыва
		var edge := minf(float(i), float(segs - i)) / (segs * 0.08)
		h *= clampf(edge, 0.15, 1.0)
		var dir := Vector3(sin(ang), 0, cos(ang))
		var rows := [[-30.0, rock.darkened(0.15)], [h * 0.62, rock], [h, rock.lightened(0.15)]]
		if snow and h > max_h * 0.55:
			rows[2][1] = Color(0.97, 0.98, 1.0)
			rows[1] = [h * 0.72, rock.lightened(0.05)]
		var col := []
		for r in rows:
			col.append([center + dir * radius + Vector3(0, r[0], 0), r[1]])
		if not prev.is_empty():
			for k in 2:
				var q := [prev[k], col[k], col[k + 1], prev[k + 1]]
				for idx in [0, 1, 2, 0, 2, 3]:
					var vc: Color = q[idx][1]
					st.set_color(vc.lerp(SKY, haze * (1.0 - clampf(q[idx][0].y / maxf(max_h, 1.0), 0.0, 1.0) * 0.5)))
					st.add_vertex(q[idx][0])
		prev = col
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true      # дымку рисуем сами (haze) — иначе туман выбеливает горы до облаков
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 50.0
	parent.add_child(mi)
	return mi


## Деревья и бельё качаются на ветру (один общий узел на уровень).
static func sway(level: Node, node: Node3D, amp_deg := 1.4, speed := 1.0) -> void:
	var mgr: Node = level.get_node_or_null("WindSway")
	if mgr == null:
		mgr = load("res://scripts/objects/wind_sway.gd").new()
		mgr.name = "WindSway"
		level.add_child(mgr)
	mgr.add(node, amp_deg, speed)
