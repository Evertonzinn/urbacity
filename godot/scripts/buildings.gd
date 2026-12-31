extends Node3D
## Biblioteca provisória de habitações procedurais.
## M02: substituição seletiva por glTF do Quaternius quando presente.
## Preserva a geometria procedural como fallback e não exige novos downloads.

const ASSET_FOLDER := "res://assets/quaternius/downtown/Exports/glTF (Godot)/"
const ASSET_BUILDINGS := [
	"Building_Small_1.gltf",
	"Building_Medium_2_001.gltf",
	"Building_Large_2.gltf",
]

var terrain
var roads
var house_count := 0
var imported_house_count := 0
var _lots: Array[Dictionary] = []
const LOT_WIDTH := 10.0
const LOT_DEPTH := 11.0
var _asset_models: Array[PackedScene] = []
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
	_load_asset_models()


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


func can_place_house(location: Vector3) -> bool:
	if absf(location.x) > 107.0 or absf(location.z) > 107.0:
		return false
	for lot in _lots:
		var center: Vector2 = lot["center"]
		if absf(location.x - center.x) < LOT_WIDTH + 2.0 and absf(location.z - center.y) < LOT_DEPTH + 2.0:
			return false
	return true


func get_lots() -> Array[Dictionary]:
	return _lots.duplicate(true)


func add_house(location: Vector3, style: int = 0, register_lot: bool = true) -> bool:
	if terrain == null:
		return false
	if register_lot:
		if not can_place_house(location):
			return false
		_lots.append({
			"center": Vector2(location.x, location.z),
			"width": LOT_WIDTH,
			"depth": LOT_DEPTH,
			"level": terrain.mesh_height_at(location.x, location.z)
		})
		terrain.set_lot_profiles(_lots)
		realign_to_terrain()
	var variant := posmod(style, _walls.size())
	var home := Node3D.new()
	home.name = "House_%03d" % (house_count + 1)
	home.position = Vector3(location.x, terrain.mesh_height_at(location.x, location.z) + 0.08, location.z)
	# A fachada +Z acompanha o lado da rua mais proxima.
	home.rotation.y = _facade_heading(location)
	add_child(home)

	# Apenas uma casa importada a cada quatro lotes durante o benchmark.
	# O custo gráfico inicial permanece controlado na GT 730.
	if _asset_models.size() > 0 and house_count % 4 == 0:
		var index: int = int(house_count / 4) % _asset_models.size()
		if _add_imported_model(home, _asset_models[index]):
			house_count += 1
			imported_house_count += 1
			return true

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
	return true


func realign_to_terrain() -> void:
	# Somente muda a cota, sem movimentar lotes lateralmente.
	for child in get_children():
		if child is Node3D and child.name.begins_with("House_"):
			var building: Node3D = child
			building.position.y = terrain.mesh_height_at(building.position.x, building.position.z) + 0.08


func load_initial_neighborhood() -> void:
	var coordinates: Array[Vector2] = [
		Vector2(-54, -22), Vector2(-36, -22),
		Vector2(-54, 21), Vector2(-36, 21),
		Vector2(5, -22), Vector2(24, -22),
		Vector2(5, 22), Vector2(24, 22),
		Vector2(63, -24), Vector2(63, 23),
		Vector2(-54, 41), Vector2(4, 43)
	]
	# Uma unica regeneracao da colisao para os 12 lotes iniciais.
	# O greide das ruas ja foi gerado antes deste passo.
	_lots.clear()
	for point in coordinates:
		_lots.append({
			"center": point,
			"width": LOT_WIDTH,
			"depth": LOT_DEPTH,
			"level": terrain.mesh_height_at(point.x, point.y)
		})
	terrain.set_lot_profiles(_lots)
	for i in range(coordinates.size()):
		add_house(Vector3(coordinates[i].x, 0.0, coordinates[i].y), i, false)


func _facade_heading(location: Vector3) -> float:
	if roads == null:
		return 0.0
	var nearest_distance := INF
	var toward_road := Vector2(0.0, 1.0)
	for road in roads.get_profiles():
		var start: Vector3 = road["from"]
		var finish: Vector3 = road["to"]
		var a := Vector2(start.x, start.z)
		var segment := Vector2(finish.x - start.x, finish.z - start.z)
		var segment_sq: float = segment.length_squared()
		if segment_sq < 0.01:
			continue
		var point := Vector2(location.x, location.z)
		var t: float = clampf((point - a).dot(segment) / segment_sq, 0.0, 1.0)
		var delta := a + segment * t - point
		var distance_to_road: float = delta.length()
		if distance_to_road > 0.001 and distance_to_road < nearest_distance:
			nearest_distance = distance_to_road
			toward_road = delta.normalized()
	return atan2(toward_road.x, toward_road.y)


func _load_asset_models() -> void:
	for filename in ASSET_BUILDINGS:
		var path: String = ASSET_FOLDER + filename
		if not ResourceLoader.exists(path):
			continue
		var resource: Resource = ResourceLoader.load(path)
		if resource is PackedScene:
			_asset_models.append(resource as PackedScene)


func _add_imported_model(home: Node3D, scene: PackedScene) -> bool:
	var root_node: Node = scene.instantiate()
	if not root_node is Node3D:
		root_node.free()
		return false
	var model: Node3D = root_node as Node3D
	home.add_child(model)

	# Normaliza o modelo de origem usando o AABB combinado das malhas.
	# Assim não dependemos de assumir dimensões ou pivô dos glTF.
	var meshes: Array[MeshInstance3D] = []
	if model is MeshInstance3D:
		meshes.append(model as MeshInstance3D)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		if child is MeshInstance3D:
			meshes.append(child as MeshInstance3D)
	var has_bounds := false
	var minimum := Vector3(INF, INF, INF)
	var maximum := Vector3(-INF, -INF, -INF)
	for mesh_node in meshes:
		if mesh_node.mesh == null:
			continue
		var bounds: AABB = mesh_node.get_aabb()
		var relative: Transform3D = model.global_transform.affine_inverse() * mesh_node.global_transform
		for i in range(8):
			var corner := bounds.position + Vector3(
				bounds.size.x * float(i & 1),
				bounds.size.y * float((i >> 1) & 1),
				bounds.size.z * float((i >> 2) & 1)
			)
			var point: Vector3 = relative * corner
			minimum = minimum.min(point)
			maximum = maximum.max(point)
			has_bounds = true
	if not has_bounds:
		model.queue_free()
		return false
	var extent: Vector3 = maximum - minimum
	var footprint: float = maxf(extent.x, extent.z)
	if footprint <= 0.001:
		model.queue_free()
		return false
	# Nao esticar edificios altos para caber no lote: altura maxima varia
	# conforme a categoria, mantendo a proporcao real do modelo.
	var height_limit: float = 8.5
	if house_count % 12 == 4:
		height_limit = 11.0
	elif house_count % 12 == 8:
		height_limit = 13.0
	var factor: float = minf(7.8 / footprint, height_limit / maxf(extent.y, 0.01))
	model.scale *= factor
	model.position = Vector3(
		-(minimum.x + maximum.x) * 0.5 * factor,
		-minimum.y * factor + 0.3,
		-(minimum.z + maximum.z) * 0.5 * factor
	)
	model.name = "QuaterniusBuilding"
	return true
