extends Node3D
## M04: mobiliario urbano modular. Usa Quaternius quando importado;
## quando o pack nao existe, mantém marcos procedurais leves.

const BASE := "res://assets/quaternius/downtown/Exports/glTF (Godot)/"
const PLANTER := "Prop_Planter_Single.gltf"
const BOLLARD := "Prop_Bollard.gltf"

var terrain
var roads
var prop_count := 0
var imported_prop_count := 0
var _library: Dictionary = {}


func _ready() -> void:
	for filename in [PLANTER, BOLLARD]:
		var path: String = BASE + filename
		if ResourceLoader.exists(path):
			var resource: Resource = ResourceLoader.load(path)
			if resource is PackedScene:
				_library[filename] = resource
	rebuild()


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	prop_count = 0
	imported_prop_count = 0
	if roads == null or terrain == null:
		return
	var junctions: Array[Dictionary] = roads.get_junctions()
	for junction in junctions:
		var point: Vector2 = junction["point"]
		for side_x in [-1.0, 1.0]:
			for side_z in [-1.0, 1.0]:
				var location := Vector3(point.x + side_x * 7.3, 0.0, point.y + side_z * 7.3)
				location.y = terrain.mesh_height_at(location.x, location.z) + 0.24
				var filename: String = PLANTER if side_x == side_z else BOLLARD
				if _library.has(filename) and _add_imported(location, filename):
					imported_prop_count += 1
				else:
					_add_simple(location, filename == PLANTER)
				prop_count += 1


func _add_imported(location: Vector3, filename: String) -> bool:
	var source: PackedScene = _library[filename]
	var instance: Node = source.instantiate()
	if not instance is Node3D:
		instance.free()
		return false
	var model: Node3D = instance as Node3D
	var holder := Node3D.new()
	holder.name = "QuaterniusStreetProp"
	holder.position = location
	add_child(holder)
	holder.add_child(model)

	var mesh_nodes: Array[MeshInstance3D] = []
	if model is MeshInstance3D:
		mesh_nodes.append(model as MeshInstance3D)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		if child is MeshInstance3D:
			mesh_nodes.append(child as MeshInstance3D)

	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var has_mesh := false
	for mesh_node in mesh_nodes:
		if mesh_node.mesh == null:
			continue
		var bounds: AABB = mesh_node.get_aabb()
		var local_transform: Transform3D = model.global_transform.affine_inverse() * mesh_node.global_transform
		for i in range(8):
			var corner := bounds.position + Vector3(
				bounds.size.x * float(i & 1),
				bounds.size.y * float((i >> 1) & 1),
				bounds.size.z * float((i >> 2) & 1)
			)
			var point: Vector3 = local_transform * corner
			min_v = min_v.min(point)
			max_v = max_v.max(point)
			has_mesh = true
	var footprint: float = maxf(max_v.x - min_v.x, max_v.z - min_v.z)
	if not has_mesh or footprint < 0.0001:
		holder.queue_free()
		return false
	var target_width: float = 1.65 if filename == PLANTER else 0.65
	var scale_factor: float = target_width / footprint
	model.scale = Vector3.ONE * scale_factor
	model.position = Vector3(
		-(min_v.x + max_v.x) * 0.5 * scale_factor,
		-min_v.y * scale_factor,
		-(min_v.z + max_v.z) * 0.5 * scale_factor
	)
	return true


func _add_simple(location: Vector3, planter: bool) -> void:
	var mesh: Mesh
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.84
	if planter:
		var box := BoxMesh.new()
		box.size = Vector3(1.5, 0.65, 1.5)
		mesh = box
		mat.albedo_color = Color("#818f7b")
	else:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.15
		cylinder.bottom_radius = 0.2
		cylinder.height = 0.85
		cylinder.radial_segments = 6
		mesh = cylinder
		mat.albedo_color = Color("#687581")
	var instance := MeshInstance3D.new()
	instance.name = "StreetFurniture"
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = location + Vector3.UP * (0.325 if planter else 0.425)
	add_child(instance)
