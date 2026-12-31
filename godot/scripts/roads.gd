extends Node3D
## M02: superfícies com normais voltadas para cima, altura do terreno real
## e subdivisões para minimizar interpenetração em terrenos inclinados.
## Malha procedural permanece até validarmos as dimensões dos módulos glTF.

var terrain
var road_count := 0
var _asphalt: StandardMaterial3D
var _sidewalk: StandardMaterial3D
var _marking: StandardMaterial3D


func _ready() -> void:
	_asphalt = _make_material(Color(0.115, 0.14, 0.165))
	_sidewalk = _make_material(Color(0.56, 0.55, 0.49))
	_marking = _make_material(Color(0.93, 0.84, 0.59))


func _make_material(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	return mat


func build_road(start: Vector3, end: Vector3) -> bool:
	var from := Vector3(roundf(start.x / 3.0) * 3.0, 0.0, roundf(start.z / 3.0) * 3.0)
	var to := Vector3(roundf(end.x / 3.0) * 3.0, 0.0, roundf(end.z / 3.0) * 3.0)
	if from.distance_to(to) < 6.0:
		return false

	# Camadas independentes evitam a interseção entre calçada e asfalto.
	_strip(from, to, 11.8, 0.25, _sidewalk)
	_strip(from, to, 8.8, 0.30, _asphalt)

	var heading := (to - from).normalized()
	var segments := int(from.distance_to(to) / 8.0)
	for i in range(segments):
		var a: Vector3 = from + heading * (i * 8.0 + 1.8)
		var b: Vector3 = from + heading * (i * 8.0 + 5.1)
		if b.distance_to(from) < from.distance_to(to):
			_strip(a, b, 0.18, 0.335, _marking)
	road_count += 1
	return true


func _strip(from: Vector3, to: Vector3, width: float, lift: float, mat: Material) -> void:
	var delta: Vector3 = to - from
	var length: float = delta.length()
	if length <= 0.001:
		return
	var direction: Vector3 = delta / length
	var side := Vector3(-direction.z, 0.0, direction.x)
	var steps: int = maxi(1, int(ceil(length / 1.5)))
	var across: int = maxi(1, int(ceil(width / 1.5)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(steps):
		var p0: Vector3 = from.lerp(to, float(i) / float(steps))
		var p1: Vector3 = from.lerp(to, float(i + 1) / float(steps))
		for j in range(across):
			var u0: float = float(j) / float(across) - 0.5
			var u1: float = float(j + 1) / float(across) - 0.5
			var l0: Vector3 = p0 + side * (u0 * width)
			var r0: Vector3 = p0 + side * (u1 * width)
			var l1: Vector3 = p1 + side * (u0 * width)
			var r1: Vector3 = p1 + side * (u1 * width)
			# Godot 4 usa winding clockwise na face frontal, vista de cima.
			# Os triângulos anteriores estavam com a face virada para baixo.
			for point in [l0, l1, r0, r0, l1, r1]:
				point.y = terrain.mesh_height_at(point.x, point.z) + lift
				st.set_uv(Vector2(point.x * 0.1, point.z * 0.1))
				st.add_vertex(point)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.name = "RoadSurface"
	add_child(instance)


func load_initial_roads() -> void:
	build_road(Vector3(-66, 0, 0), Vector3(75, 0, 0))
	build_road(Vector3(-12, 0, -78), Vector3(-12, 0, 76))
	build_road(Vector3(45, 0, -54), Vector3(45, 0, 51))
