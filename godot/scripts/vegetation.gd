extends Node3D
## Floresta com apenas dois draws principais (tronco e copa) via MultiMesh.
## Seed fixa e posições estáveis para comparação de performance.

var terrain
const TREE_SEED := 17821
const TREE_ATTEMPTS := 350


func _ready() -> void:
	if terrain != null:
		_generate_forest()


func _generate_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var positions: Array[Vector3] = []
	var heights: Array[float] = []
	for i in range(TREE_ATTEMPTS):
		var x: float = rng.randf_range(-113.0, 113.0)
		var z: float = rng.randf_range(-113.0, 113.0)
		if absf(z) < 8.0 or absf(x + 12.0) < 8.0 or absf(x - 45.0) < 8.0:
			continue
		if absf(x) < 77.0 and absf(z) < 55.0:
			continue
		if Vector2(x + 76.0, z - 57.0).length() < 32.0:
			continue
		positions.append(Vector3(x, terrain.mesh_height_at(x, z), z))
		heights.append(rng.randf_range(0.78, 1.4))
	_create_instances("TreeTrunks", _trunk_mesh(), Color("#6d503c"), positions, heights, 0)
	_create_instances("TreeCrowns", _crown_mesh(), Color("#3e7047"), positions, heights, 1)


func _create_instances(label: String, source_mesh: Mesh, color: Color, positions: Array[Vector3], heights: Array[float], part: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = source_mesh
	mm.instance_count = positions.size()
	for i in range(positions.size()):
		var scale_factor := heights[i]
		var center := positions[i]
		if part == 0:
			center.y += 1.75 * scale_factor
		else:
			center.y += 4.0 * scale_factor
		var transform := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_factor), center)
		mm.set_instance_transform(i, transform)
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = mm
	instance.material_override = _material(color)
	add_child(instance)


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat


func _trunk_mesh() -> CylinderMesh:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.24
	trunk.bottom_radius = 0.43
	trunk.height = 3.5
	trunk.radial_segments = 5
	return trunk


func _crown_mesh() -> SphereMesh:
	var foliage := SphereMesh.new()
	foliage.radius = 2.6
	foliage.height = 5.0
	foliage.radial_segments = 7
	foliage.rings = 4
	return foliage
