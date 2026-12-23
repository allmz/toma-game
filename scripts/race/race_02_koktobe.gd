extends "res://scripts/race/race_01_alfarabi.gd"
## Ночная гонка по серпантину Кок-Тобе.


func _init() -> void:
	race_id = "race_koktobe"
	race_title = "Кок-Тобе"


func _track_points() -> Array:
	return [
		Vector3(0, 0, -5), Vector3(0, 0, -30), Vector3(0, 0, -59),
		Vector3(-24, 0, -83), Vector3(-58, 0, -95), Vector3(-77, 0, -117),
		Vector3(-74, 0, -145), Vector3(-43, 0, -155), Vector3(-10, 0, -143),
		Vector3(15, 0, -121), Vector3(47, 0, -116), Vector3(62, 0, -94),
		Vector3(38, 0, -68), Vector3(35, 0, -41), Vector3(58, 0, -20),
		Vector3(81, 0, -5), Vector3(86, 0, 16), Vector3(66, 0, 32),
		Vector3(37, 0, 48), Vector3(14, 0, 63), Vector3(1, 0, 53),
	]


func _spawn_cars() -> void:
	super._spawn_cars()
	for car in cars:
		if car.is_ai:
			car.ai_speed += 1.8


func _build_scenery() -> void:
	var ridge := Util.make_mat(Color(0.11, 0.12, 0.22))
	var pole := Util.make_mat(Color(0.22, 0.26, 0.32))
	var head := Util.glow_mat(Color(0.72, 0.86, 1.0), 2.5)
	for i in 9:
		var ridge_pos := Vector3(-180 + i * 45.0, 0, -270 - (i % 3) * 12)
		_cone(_beyond_road(ridge_pos, Vector3.FORWARD, 58.0), 58.0, 38.0 + (i * 11) % 44, ridge, 5)
	var d := 0.0
	var index := 0
	var trees: Array[Transform3D] = []
	while d < track_len:
		var p := track.sample_baked(d)
		var tangent := (track.sample_baked(fposmod(d + 1, track_len)) - p).normalized()
		var side := Vector3(tangent.z, 0, -tangent.x)
		for sign in [-1, 1]:
			var base: Vector3 = p + side * sign * (16.0 + (index % 3) * 2.3)
			var scale_factor := 1.25 + (index % 5) * 0.17
			if _road_distance(base) >= ROAD_W * .5 + 1.5 + 3.2 * scale_factor:
				var tree_basis := Basis(Vector3.UP, index * 0.77).scaled_local(Vector3.ONE * scale_factor)
				trees.append(Transform3D(tree_basis, base))
		if index % 3 == 0:
			var base := _beyond_road(p + side * 8.55, side, .6)
			var post := Util.cylinder(0.1, 5.4, Color.WHITE, base + Vector3.UP * 2.7)
			post.material_override = pole
			add_child(post)
			var lamp := Util.box(Vector3(0.62, 0.18, 0.50), Color.WHITE, base + Vector3.UP * 5.4)
			lamp.material_override = head
			add_child(lamp)
			var light := OmniLight3D.new()
			light.position = lamp.position - side * 1.2
			light.light_color = Color(0.72, 0.86, 1.0)
			light.light_energy = 2.1
			light.omni_range = 14.0
			add_child(light)
		d += 8.0
		index += 1
	_add_spruces(trees)
	var tower_base := _beyond_road(Vector3(105, 0, -136), Vector3.RIGHT, 4.0)
	var tower := Util.cylinder(0.95, 51.0, Color(0.36, 0.39, 0.48), tower_base + Vector3.UP * 25.5)
	add_child(tower)
	var deck := Util.cylinder(3.8, 2.4, Color(0.33, 0.42, 0.53), tower_base + Vector3.UP * 40.0)
	deck.material_override = head
	add_child(deck)


func _road_distance(point: Vector3) -> float:
	var ground := Vector3(point.x, 0, point.z)
	return ground.distance_to(track.get_closest_point(ground))


func _beyond_road(origin: Vector3, outward: Vector3, footprint: float) -> Vector3:
	var at := origin
	var clearance: float = ROAD_W * 0.5 + footprint + 1.6
	while _road_distance(at) < clearance:
		at += outward * 2.0
	return at


func _add_spruces(placements: Array[Transform3D]) -> void:
	var scene := preload("res://assets/models/scenery/spruce.glb").instantiate()
	var model := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = model.mesh
	multi.instance_count = placements.size()
	for i in placements.size():
		multi.set_instance_transform(i, placements[i] * model.transform)
	var grove := MultiMeshInstance3D.new()
	grove.multimesh = multi
	grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grove)
	scene.free()


func _cone(base: Vector3, radius: float, height: float, material: Material, sides: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = base + Vector3.UP * height * 0.5
	node.add_to_group("race_ridges")
	node.set_meta("footprint", radius)
	add_child(node)
