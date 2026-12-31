extends Node3D
## Biblioteca provisória de habitações procedurais.
## Substituível por cenas glTF/GLB sem alterar a interface add_house().

var terrain
var house_count := 0
var _walls: Array[StandardMaterial3D] = []
var _roofs: Array[StandardMaterial3D] = []
var _window: StandardMaterial3D
var _door: StandardMaterial3D
var _trim: StandardMaterial3D


func _ready() -> void:
	for color in [Color("#e1d3b6"), Color("#cdd5d4"), Color("#e6d4be"), Color("#afc4b7")]:
		_walls.append(_material(color))
	for color in [Color("#7f493a"), Color("#4b5660"), Color("#8d644d"), Color("#59676a")]:
		_roofs.append(_material(color))
	_window = _material(Color("#345f70"))
	_door = _material(Color("#4d493b"))
	_trim = _material(Color("#efe9da"))


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _box(parent: Node3D, label: String, size: Vector3, location: Vector3, mat: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = box
	instance.material_override = mat
	instance.position = location
	parent.add_child(instance)


func _roof(parent: Node3D, mat: Material) -> void:
	var half_width := 3.95
	var half_depth := 4.05
	var eave_y := 4.55
	var ridge_y := 6.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [
		Vector3(-half_width, eave_y, -half_depth),
		Vector3(0.0, ridge_y, -half_depth),
		Vector3(half_width, eave_y, -half_depth),
		Vector3(-half_width, eave_y, half_depth),
		Vector3(0.0, ridge_y, half_depth),
		Vector3(half_width, eave_y, half_depth),
	]
	for face in [
		[0, 3, 1], [1, 3, 4],
		[1, 4, 2], [2, 4, 5],
		[0, 1, 2], [3, 5, 4]
	]:
		for idx in face:
			st.add_vertex(corners[idx])
	st.generate_normals()
	var roof_mesh := st.commit()
	roof_mesh.surface_set_material(0, mat)
	var roof_instance := MeshInstance3D.new()
	roof_instance.name = "PitchedRoof"
	roof_instance.mesh = roof_mesh
	parent.add_child(roof_instance)


func add_house(location: Vector3, style: int = 0) -> void:
	if terrain == null:
		return
	var variant := posmod(style, _walls.size())
	var home := Node3D.new()
	home.name = "House_%03d" % (house_count + 1)
	home.position = Vector3(location.x, terrain.height_at(location.x, location.z) + 0.08, location.z)
	add_child(home)

	_box(home, "Foundation", Vector3(7.0, 0.38, 7.0), Vector3(0, 0.15, 0), _trim)
	_box(home, "HouseWalls", Vector3(6.6, 4.1, 6.6), Vector3(0, 2.4, 0), _walls[variant])
	_roof(home, _roofs[variant])

	for side in [-1.0, 1.0]:
		_box(home, "FrontWindow", Vector3(1.28, 1.38, 0.14), Vector3(side * 1.85, 2.8, 3.38), _window)
		_box(home, "WindowSill", Vector3(1.49, 0.16, 0.33), Vector3(side * 1.85, 2.0, 3.43), _trim)
		_box(home, "BackWindow", Vector3(1.28, 1.38, 0.14), Vector3(side * 1.85, 2.8, -3.38), _window)
	_box(home, "FrontDoor", Vector3(1.1, 2.45, 0.17), Vector3(0, 1.52, 3.42), _door)
	_box(home, "DoorHandle", Vector3(0.11, 0.11, 0.14), Vector3(0.36, 1.45, 3.57), _trim)
	_box(home, "FrontStep", Vector3(1.9, 0.18, 1.05), Vector3(0.0, 0.2, 4.05), _trim)

	house_count += 1


func load_initial_neighborhood() -> void:
	var coordinates: Array[Vector2] = [
		Vector2(-54, -22), Vector2(-36, -22),
		Vector2(-54, 21), Vector2(-36, 21),
		Vector2(5, -22), Vector2(24, -22),
		Vector2(5, 22), Vector2(24, 22),
		Vector2(63, -24), Vector2(63, 23),
		Vector2(-54, 41), Vector2(4, 43)
	]
	for i in range(coordinates.size()):
		add_house(Vector3(coordinates[i].x, 0.0, coordinates[i].y), i)
