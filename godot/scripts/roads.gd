extends Node3D
## Faixas procedurais adaptadas ao relevo.
## Protótipo M01: vias retas e cruzamentos visuais, sem pathfinding ainda.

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
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func build_road(start: Vector3, end: Vector3) -> bool:
	var from := Vector3(roundf(start.x / 3.0) * 3.0, 0.0, roundf(start.z / 3.0) * 3.0)
	var to := Vector3(roundf(end.x / 3.0) * 3.0, 0.0, roundf(end.z / 3.0) * 3.0)
	if from.distance_to(to) < 6.0:
		return false
	# A calçada é desenhada primeiro; o asfalto fica levemente acima.
	_strip(from, to, 11.8, 0.13, _sidewalk)
	_strip(from, to, 8.8, 0.19, _asphalt)
	var heading := (to - from).normalized()
	var segments := int(from.distance_to(to) / 8.0)
	for i in range(segments):
		var a: Vector3 = from + heading * (i * 8.0 + 1.8)
		var b: Vector3 = from + heading * (i * 8.0 + 5.1)
		if b.distance_to(from) < from.distance_to(to):
			_strip(a, b, 0.18, 0.225, _marking)
	road_count += 1
	return true


func _strip(from: Vector3, to: Vector3, width: float, lift: float, mat: Material) -> void:
	var delta := to - from
	var length := delta.length()
	var direction := delta / length
	var side := Vector3(-direction.z, 0.0, direction.x)
	var steps := maxi(1, int(ceil(length / 2.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(steps):
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var p0 := from.lerp(to, t0)
		var p1 := from.lerp(to, t1)
		var l0 := p0 - side * (width * 0.5)
		var r0 := p0 + side * (width * 0.5)
		var l1 := p1 - side * (width * 0.5)
		var r1 := p1 + side * (width * 0.5)
		for point in [l0, l1, r0, r0, l1, r1]:
			point.y = terrain.height_at(point.x, point.z) + lift
			st.set_uv(Vector2(point.x * 0.1, point.z * 0.1))
			st.add_vertex(point)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.name = "RoadSurface"
	add_child(instance)


func load_initial_roads() -> void:
	build_road(Vector3(-66, 0, 0), Vector3(75, 0, 0))
	build_road(Vector3(-12, 0, -78), Vector3(-12, 0, 76))
	build_road(Vector3(45, 0, -54), Vector3(45, 0, 51))
