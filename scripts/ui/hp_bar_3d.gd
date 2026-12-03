extends MeshInstance3D
## Полоска HP над обычным врагом: появляется после попадания, через пару секунд гаснет.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;
uniform float fill = 1.0;
uniform float ghost = 1.0;
uniform float alpha = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 uv = UV;
	vec3 c = vec3(0.08, 0.06, 0.14);
	float border = step(0.06, uv.x) * step(uv.x, 0.94) * step(0.18, uv.y) * step(uv.y, 0.82);
	float x = (uv.x - 0.06) / 0.88;
	if (border > 0.5) {
		c = vec3(0.25, 0.2, 0.3);
		if (x < ghost) c = vec3(1.0, 0.95, 0.75);
		if (x < fill) c = mix(vec3(1.0, 0.25, 0.35), vec3(1.0, 0.45, 0.55), uv.y);
	}
	ALBEDO = c;
	ALPHA = alpha;
}
"""
static var _shader: Shader

var _mat: ShaderMaterial
var _fill := 1.0
var _ghost := 1.0
var _show := 0.0


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.13)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func set_value(frac: float) -> void:
	_fill = clampf(frac, 0.0, 1.0)
	_show = 2.5
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_show -= delta
	_ghost = move_toward(_ghost, _fill, delta * 0.8)
	_mat.set_shader_parameter("fill", _fill)
	_mat.set_shader_parameter("ghost", _ghost)
	_mat.set_shader_parameter("alpha", clampf(_show / 0.4, 0.0, 1.0))
	if _show <= 0.0:
		visible = false
