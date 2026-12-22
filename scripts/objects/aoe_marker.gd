extends Node3D
## Предупреждение об атаке по площади: красный круг на земле заполняется за `delay`,
## потом бьёт всех внутри (игрока — через take_damage, перекат спасает). Сигнал `hit` — для эффектов.

signal hit(pos: Vector3)

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float flash = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.25, 0.2, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float rim = smoothstep(0.9, 0.96, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float fill = step(r, progress) * 0.35;
	float stripes = step(0.5, fract((p.x + p.y) * 4.0 - TIME * 2.0)) * 0.12;
	ALBEDO = mix(color.rgb, vec3(1.0), flash);
	ALPHA = clamp(rim * 0.95 + fill + stripes * (1.0 - progress) + flash, 0.0, 1.0) * color.a;
}
"""
static var _shader: Shader

var radius := 2.5
var delay := 1.0
var damage := 20.0
var color := Color(1.0, 0.25, 0.2)
var warmup_only := false
var knock_from := Vector3.ZERO     # откуда отбрасывает (по умолчанию — от центра)
var _t := 0.0
var _mat: ShaderMaterial
var _fired := false


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("color", color)
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.04
	add_child(mi)
	if warmup_only:
		set_process(false)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		queue_free()


func _process(delta: float) -> void:
	_t += delta
	if not _fired:
		_mat.set_shader_parameter("progress", clampf(_t / delay, 0.0, 1.0))
		if _t >= delay:
			_fire()
	else:
		var k := (_t - delay) / 0.25
		_mat.set_shader_parameter("flash", clampf(1.0 - k, 0.0, 1.0))
		if k >= 1.0:
			queue_free()


func _fire() -> void:
	_fired = true
	hit.emit(global_position)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var d := p.global_position - global_position
	d.y = 0.0
	if d.length() <= radius + 0.3 and absf(p.global_position.y - global_position.y) < 2.2:
		var from := d if knock_from == Vector3.ZERO else p.global_position - knock_from
		p.take_damage(damage, from)
