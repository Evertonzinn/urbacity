extends Node3D
## Florestas naturais em 4 MultiMeshes para o mapa 1.68 x 1.68 km,
## evitando lagos, encostas ingremes e o bairro inicial, com limpeza ao construir.

const TREE_SEED := 17821
const TREE_ATTEMPTS := 2400

var terrain
var tree_count := 0

var _dec_pos: Array[Vector3] = []
var _dec_scale: Array[float] = []
var _con_pos: Array[Vector3] = []
var _con_scale: Array[float] = []
var _mm_dec_trunk: MultiMesh
var _mm_dec_crown: MultiMesh
var _mm_con_trunk: MultiMesh
var _mm_con_crown: MultiMesh


func _ready() -> void:
	if terrain != null:
		_generate_forest()


func _generate_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var grove_noise := FastNoiseLite.new()
	grove_noise.seed = TREE_SEED + 31
	grove_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grove_noise.frequency = 0.0065

	var half_limit: float = float(terrain.HALF_SIZE) - 18.0
	var water_lvl: float = float(terrain.get_water_level())

	_dec_pos.clear()
	_dec_scale.clear()
	_con_pos.clear()
	_con_scale.clear()

	for i in range(TREE_ATTEMPTS):
		var x: float = rng.randf_range(-half_limit, half_limit)
		var z: float = rng.randf_range(-half_limit, half_limit)
		# Mantem area inicial e ruas iniciais limpas
		if absf(x) < 122.0 and absf(z) < 122.0:
			if absf(z) < 9.0 or absf(x + 12.0) < 9.0 or absf(x - 45.0) < 9.0:
				continue
			if absf(x) < 79.0 and absf(z) < 57.0:
				continue
			if Vector2(x + 76.0, z - 57.0).length() < 32.0:
				continue
		# Agrupamento natural em bosques (menos arvores no vale plano central)
		var dist_center: float = Vector2(x, z).length()
		var grove_val: float = grove_noise.get_noise_2d(x, z) * 0.5 + 0.5
		if dist_center > 130.0 and grove_val < 0.34 and rng.randf() < 0.80:
			continue
		var y: float = terrain.height_at(x, z)
		if y < water_lvl + 0.9 or y > 36.0:
			continue
		# Evita paredoes muito ingremes
		var hx: float = absf(terrain.height_at(x + 4.0, z) - y)
		var hz: float = absf(terrain.height_at(x, z + 4.0) - y)
		if maxf(hx, hz) > 2.6:
			continue
		var render_y: float = terrain.mesh_height_at(x, z)
		var pos := Vector3(x, render_y, z)
		var far_boost: float = lerpf(1.0, 1.38, smoothstep(180.0, 760.0, dist_center))
		var is_pine: bool = (y > 11.0 and rng.randf() < 0.65) or rng.randf() < 0.34
		if is_pine:
			_con_pos.append(pos)
			_con_scale.append(rng.randf_range(0.88, 1.30) * far_boost)
		else:
			_dec_pos.append(pos)
			_dec_scale.append(rng.randf_range(0.78, 1.34) * far_boost)

	tree_count = _dec_pos.size() + _con_pos.size()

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

	_mm_dec_trunk = _create_instances("TreeTrunks", trunk, Color("#6d503c"), _dec_pos, _dec_scale, 1.75)
	_mm_dec_crown = _create_instances("TreeCrowns", rounded, Color("#487a45"), _dec_pos, _dec_scale, 4.1)
	_mm_con_trunk = _create_instances("PineTrunks", trunk, Color("#665044"), _con_pos, _con_scale, 1.75)
	_mm_con_crown = _create_instances("PineCrowns", conical, Color("#355b43"), _con_pos, _con_scale, 4.1)


func _create_instances(label: String, source: Mesh, color: Color, positions: Array[Vector3], scales: Array[float], offset_y: float) -> MultiMesh:
	if positions.is_empty():
		return null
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
	instance.custom_aabb = AABB(Vector3(-880.0, -40.0, -880.0), Vector3(1760.0, 160.0, 1760.0))
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	instance.material_override = material
	add_child(instance)
	return multimesh


func _hide_in_pair(mm_t: MultiMesh, mm_c: MultiMesh, idx: int) -> void:
	var hidden := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))
	if mm_t != null and idx < mm_t.instance_count:
		mm_t.set_instance_transform(idx, hidden)
	if mm_c != null and idx < mm_c.instance_count:
		mm_c.set_instance_transform(idx, hidden)


func clear_area(center: Vector2, radius: float) -> void:
	var r_sq: float = radius * radius
	for i in range(_dec_pos.size()):
		var p: Vector3 = _dec_pos[i]
		if Vector2(p.x - center.x, p.z - center.y).length_squared() <= r_sq:
			_hide_in_pair(_mm_dec_trunk, _mm_dec_crown, i)
	for i in range(_con_pos.size()):
		var p: Vector3 = _con_pos[i]
		if Vector2(p.x - center.x, p.z - center.y).length_squared() <= r_sq:
			_hide_in_pair(_mm_con_trunk, _mm_con_crown, i)


func clear_segment(a: Vector3, b: Vector3, half_width: float = 9.0) -> void:
	var p0 := Vector2(a.x, a.z)
	var span := Vector2(b.x - a.x, b.z - a.z)
	var sq: float = span.length_squared()
	var hw_sq: float = half_width * half_width
	if sq < 0.01:
		return
	for i in range(_dec_pos.size()):
		var pt := Vector2(_dec_pos[i].x, _dec_pos[i].z)
		var t: float = clampf((pt - p0).dot(span) / sq, 0.0, 1.0)
		if pt.distance_squared_to(p0 + span * t) <= hw_sq:
			_hide_in_pair(_mm_dec_trunk, _mm_dec_crown, i)
	for i in range(_con_pos.size()):
		var pt := Vector2(_con_pos[i].x, _con_pos[i].z)
		var t: float = clampf((pt - p0).dot(span) / sq, 0.0, 1.0)
		if pt.distance_squared_to(p0 + span * t) <= hw_sq:
			_hide_in_pair(_mm_con_trunk, _mm_con_crown, i)