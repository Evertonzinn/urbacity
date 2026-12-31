extends Node3D
## Acabamento leve dos lotes: tres MultiMeshes, sem um draw call por cerca.
## Reutiliza o nivelamento e os limites criados no M04.

var terrain
var buildings
var lot_count := 0
var _path_mat: StandardMaterial3D
var _border_mat: StandardMaterial3D
var _shrub_mat: StandardMaterial3D


func _ready() -> void:
	_path_mat = _material(Color("#b8b7a8"))
	_border_mat = _material(Color("#8c8270"))
	_shrub_mat = _material(Color("#496e3c"))
	rebuild()


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	return mat


func _mesh_box() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh


func _shrub_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 4
	return mesh


func _render_multimesh(label: String, source: Mesh, mat: Material, placements: Array[Transform3D]) -> void:
	if placements.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = source
	mm.instance_count = placements.size()
	for i in range(placements.size()):
		mm.set_instance_transform(i, placements[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = mm
	instance.material_override = mat
	add_child(instance)


func _transform(position: Vector3, yaw: float, scale: Vector3) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw)
	return Transform3D(basis.scaled(scale), position)


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	lot_count = 0
	if buildings == null or terrain == null:
		return
	var paths: Array[Transform3D] = []
	var borders: Array[Transform3D] = []
	var shrubs: Array[Transform3D] = []
	var lots: Array[Dictionary] = buildings.get_lots()
	for i in range(lots.size()):
		var lot: Dictionary = lots[i]
		var center2d: Vector2 = lot["center"]
		var height: float = terrain.mesh_height_at(center2d.x, center2d.y)
		var home: Node3D = buildings.get_node_or_null(String(lot.get("node_name", "House_%03d" % (i + 1)))) as Node3D
		var yaw: float = home.rotation.y if home != null else 0.0
		var basis := Basis(Vector3.UP, yaw)
		var origin := Vector3(center2d.x, height, center2d.y)
		# Faixa de acesso na frente da casa (fachada orientada para a via).
		var front: Vector3 = origin + basis * Vector3(0.0, 0.0, 4.45)
		paths.append(_transform(front + Vector3.UP * 0.12, yaw, Vector3(1.7, 0.14, 2.05)))
		# Duas muretas laterais finas, com entrada frontal aberta.
		for side in [-1.0, 1.0]:
			var border_center: Vector3 = origin + basis * Vector3(side * 4.8, 0.0, 0.0)
			borders.append(_transform(border_center + Vector3.UP * 0.23, yaw, Vector3(0.20, 0.46, 10.0)))
			for j in range(3):
				var flower: Vector3 = origin + basis * Vector3(side * 4.1, 0.0, -3.6 + float(j) * 3.3)
				shrubs.append(_transform(flower + Vector3.UP * 0.45, yaw, Vector3(0.88, 0.88, 0.88)))
		# Fundo delimitado; frente permanece aberta para acesso a pe.
		var rear: Vector3 = origin + basis * Vector3(0.0, 0.0, -5.0)
		borders.append(_transform(rear + Vector3.UP * 0.23, yaw, Vector3(9.8, 0.46, 0.20)))
		lot_count += 1

	_render_multimesh("LotPaths", _mesh_box(), _path_mat, paths)
	_render_multimesh("LotBorders", _mesh_box(), _border_mat, borders)
	_render_multimesh("LotShrubs", _shrub_mesh(), _shrub_mat, shrubs)