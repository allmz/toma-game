extends Node3D
## Витрина персонажей: Тома, Амина, Аружан, Сымбат на подиуме. Камера медленно облетает.
## Мышь/стрелки — крутить камеру, Esc — в меню.

const Util = preload("res://scripts/core/util.gd")
const GirlModel = preload("res://scripts/characters/girl_model.gd")
const Presets = preload("res://scripts/characters/character_presets.gd")

const ROLES := {
	"Тома": "главная героиня",
	"Амина": "босс: концерт Мэдкида",
	"Аружан": "босс: баскетбольная площадка",
	"Сымбат": "босс: Turan University",
}

var _cam_pivot: Node3D
var _cam: Camera3D
var _yaw := 0.0
var _models: Array = []
var _t := 0.0


func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.75, 0.8)
	sm.sky_horizon_color = Color(1.0, 0.72, 0.85)
	sm.ground_horizon_color = Color(1.0, 0.72, 0.85)
	sm.ground_bottom_color = Color(0.5, 0.35, 0.6)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.4
	env.tonemap_exposure = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_bloom = 0.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -30, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.93, 0.85)
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 160, 0)
	rim.light_energy = 0.8
	rim.light_color = Color(0.6, 0.9, 1.0)
	add_child(rim)

	var floor_mi := Util.cylinder(7.0, 0.4, Color(0.85, 0.5, 0.68), Vector3(0, -0.2, 0))
	add_child(floor_mi)
	var ring := Util.cylinder(7.3, 0.3, Color(0.506, 0.847, 0.816), Vector3(0, -0.3, 0))
	add_child(ring)

	var presets := Presets.ALL
	for i in presets.size():
		var p: Dictionary = presets[i]
		var x := -3.3 + i * 2.2
		var ped := Util.cylinder(0.7, 0.3, Color(0.95, 0.9, 0.98), Vector3(x, 0.15, 0))
		add_child(ped)
		var m := GirlModel.new()
		m.preset = p
		m.position = Vector3(x, 1.1, 0)
		m.rotation.y = PI   # лицом к камере (камера на +Z)
		add_child(m)
		_models.append(m)
		add_child(Util.label3d(p.name, Vector3(x, 2.45, 0), 64))
		var role := Util.label3d(ROLES.get(p.name, ""), Vector3(x, 2.15, 0), 22)
		role.modulate = Color(1, 0.95, 0.7)
		add_child(role)

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0, 1.3, 0)
	add_child(_cam_pivot)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 0.6, 7.5)
	_cam.fov = 50
	_cam_pivot.add_child(_cam)
	_cam.look_at(Vector3(0, 1.2, 0))
	_cam.current = true

	var layer := CanvasLayer.new()
	add_child(layer)
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font_size = 18
	ls.outline_size = 6
	ls.outline_color = Color.BLACK
	l.label_settings = ls
	l.text = "Персонажи (плейсхолдеры по фото-референсам)   ←/→ — крутить   Esc — меню"
	l.position = Vector2(24, 20)
	layer.add_child(l)


func _process(delta: float) -> void:
	_t += delta
	var turn := Input.get_axis("move_left", "move_right")
	_yaw += (turn * 1.5 + 0.12) * delta
	_cam_pivot.rotation.y = sin(_yaw) * 0.6
	# по очереди кто-то делает «удар» и подпрыгивает
	var k := int(_t / 1.5) % _models.size()
	var phase := fmod(_t, 1.5)
	for i in _models.size():
		var m = _models[i]
		if i == k and phase < 0.05:
			m.punch(int(_t))
		m.set_motion(0.0, true, 0.0)
		m.position.y = 1.1 + (absf(sin(phase * PI / 0.6)) * 0.25 if i == k and phase < 0.6 else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Game.go_to_menu()
