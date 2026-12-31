extends Node3D
## M05: duas silhuetas de arvores com instanciamento, sem aumentar a
## quantidade de individuos do M04 nem o custo por arvore.

const TREE_SEED := 17821
const TREE_ATTEMPTS := 350

var terrain
var tree_count := 0


func _ready() -> void:
	if terrain != null:
		_generate_forest()


func _generate_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var deciduous: Array[Vector3] = []
	var deciduous_scales: Array[float] = []
	var conifers: Array[Vector3] = []
	var conifer_scales: Array[float] = []
	for i in range(TREE_ATTEMPTS):
		var x: float = rng.randf_range(-113.0, 113.0)
		var z: float = rng.randf_range(-113.0, 113.0)
		if absf(z) < 8.0 or absf(x + 12.0) < 8.0 or absf(x - 45.0) < 8.0:
			continue
		if absf(x) < 77.0 and absf(z) < 55.0:
			continue
		if Vector2(x + 76.0, z - 57.0).length() < 32.0:
			continue
		var position := Vector3(x, terrain.mesh_height_at(x, z), z)
		if rng.randf() < 0.33:
			conifers.append(position)
			conifer_scales.append(rng.randf_range(0.86, 1.26))
		else:
			deciduous.append(position)
			deciduous_scales.append(rng.randf_range(0.76, 1.31))
	tree_count = deciduous.size() + conifers.size()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.24
	trunk.bottom_radius = 0.43
	trunk.height = 3.5
	trunk.radial_segments = 5
	var rounded := SphereMesh.new()
	rounded.radius = 2.6
	rounded.height = 4.6
	rounded.radial_segments = 7
	rounded.rings = 4
	var conical := CylinderMesh.new()
	conical.top_radius = 0.0
	conical.bottom_radius = 2.35
	conical.height = 5.6
	conical.radial_segments = 7
	_create_instances("TreeTrunks", trunk, Color("#6d503c"), deciduous, deciduous_scales, 1.75)
	_create_instances("TreeCrowns", rounded, Color("#487a45"), deciduous, deciduous_scales, 4.1)
	_create_instances("PineTrunks", trunk, Color("#665044"), conifers, conifer_scales, 1.75)
	_create_instances("PineCrowns", conical, Color("#355b43"), conifers, conifer_scales, 4.1)


func _create_instances(label: String, source: Mesh, color: Color, positions: Array[Vector3], scales: Array[float], offset_y: float) -> void:
	if positions.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = source
	multimesh.instance_count = positions.size()
	for i in range(positions.size()):
		var size: float = scales[i]
		var location: Vector3 = positions[i] + Vector3.UP * (offset_y * size)
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), location))
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multimesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	instance.material_override = material
	add_child(instance)
