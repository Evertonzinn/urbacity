extends Node3D
## M03: vias com greide longitudinal e plataforma transversal nivelada.
## Corte/aterro e colisao do terreno sao atualizados por WorldTerrain.

const ROAD_WIDTH := 8.8
const SIDEWALK_WIDTH := 11.8
const MAX_SLOPE := 0.05
const CONNECT_DISTANCE := 5.8

var terrain
var road_count := 0
var crosswalk_count := 0
var _profiles: Array[Dictionary] = []
var _junctions: Array[Dictionary] = []
var _materials: Dictionary = {}


func _ready() -> void:
	_materials["asphalt"] = _material(Color("#282d32"))
	_materials["sidewalk"] = _material(Color("#9d9e96"))
	_materials["curb"] = _material(Color("#d2c9b6"))
	_materials["marking"] = _material(Color("#eee8d5"))
	_materials["center"] = _material(Color("#ecb957"))
	_materials["seams"] = _material(Color("#838881"))
	var asphalt_material: StandardMaterial3D = _materials["asphalt"]
	asphalt_material.albedo_texture = _asphalt_grain()


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.96
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_BACK
	return material


func _asphalt_grain() -> ImageTexture:
	var noise := RandomNumberGenerator.new()
	noise.seed = 4527
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var v: float = noise.randf_range(0.78, 1.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _horizontal(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _profile_level(profile: Dictionary, t: float) -> float:
	return lerpf(float(profile["y0"]), float(profile["y1"]), clampf(t, 0.0, 1.0))


func _closest_existing(point: Vector3) -> Dictionary:
	var best_distance := CONNECT_DISTANCE
	var closest: Dictionary = {}
	for road in _profiles:
		var a: Vector2 = _horizontal(road["from"])
		var b: Vector2 = _horizontal(road["to"])
		var span: Vector2 = b - a
		var squared: float = span.length_squared()
		if squared < 0.01:
			continue
		var t: float = clampf((_horizontal(point) - a).dot(span) / squared, 0.0, 1.0)
		var separation: float = _horizontal(point).distance_to(a + span * t)
		if separation < best_distance:
			best_distance = separation
			closest = {"grade": _profile_level(road, t), "distance": separation}
	return closest


func _segment_intersection(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Dictionary:
	var p: Vector2 = _horizontal(a)
	var r: Vector2 = _horizontal(b) - p
	var q: Vector2 = _horizontal(c)
	var s: Vector2 = _horizontal(d) - q
	var cross: float = r.cross(s)
	if absf(cross) < 0.00001:
		return {}
	var t: float = (q - p).cross(s) / cross
	var u: float = (q - p).cross(r) / cross
	if t < -0.0001 or t > 1.0001 or u < -0.0001 or u > 1.0001:
		return {}
	return {"point": p + r * t, "t": clampf(t, 0.0, 1.0), "u": clampf(u, 0.0, 1.0)}


func load_initial_roads() -> void:
	_profiles.clear()
	# Uma cota de projeto compartilhada evita degraus nos cruzamentos.
	var datum: float = terrain.height_at(-12.0, 0.0) + 0.35
	for pair in [
		[Vector3(-66, 0, 0), Vector3(75, 0, 0)],
		[Vector3(-12, 0, -78), Vector3(-12, 0, 76)],
		[Vector3(45, 0, -54), Vector3(45, 0, 51)]
	]:
		_profiles.append({"from": pair[0], "to": pair[1], "y0": datum, "y1": datum})
	_refresh()


func build_road(start: Vector3, end: Vector3) -> bool:
	var a := Vector3(roundf(start.x / 3.0) * 3.0, 0.0, roundf(start.z / 3.0) * 3.0)
	var b := Vector3(roundf(end.x / 3.0) * 3.0, 0.0, roundf(end.z / 3.0) * 3.0)
	var length: float = _horizontal(a).distance_to(_horizontal(b))
	if length < 7.0:
		return false

	# Evita ruas exatamente duplicadas, que gerariam z-fighting.
	for existing in _profiles:
		var p: Vector3 = existing["from"]
		var q: Vector3 = existing["to"]
		if (a.distance_to(p) < 1.0 and b.distance_to(q) < 1.0) or (a.distance_to(q) < 1.0 and b.distance_to(p) < 1.0):
			return false

	var start_level: float = terrain.height_at(a.x, a.z)
	var end_level: float = terrain.height_at(b.x, b.z)
	var a_connection: Dictionary = _closest_existing(a)
	var b_connection: Dictionary = _closest_existing(b)
	if not a_connection.is_empty():
		start_level = float(a_connection["grade"])
	if not b_connection.is_empty():
		end_level = float(b_connection["grade"])

	# Cruzamentos novos compartilham a mesma cota viaria em toda a extensao
	# neste marco. Se houver duas cotas incompativeis, recusamos a obra.
	var crossing_grades: Array[float] = []
	for existing in _profiles:
		var crossing: Dictionary = _segment_intersection(a, b, existing["from"], existing["to"])
		if not crossing.is_empty():
			crossing_grades.append(_profile_level(existing, float(crossing["u"])))
	if not crossing_grades.is_empty():
		var level: float = crossing_grades[0]
		for value in crossing_grades:
			if absf(value - level) > 0.15:
				return false
		start_level = level
		end_level = level
	else:
		var allowed: float = length * MAX_SLOPE
		if not a_connection.is_empty() and not b_connection.is_empty() and absf(end_level - start_level) > allowed:
			return false
		if a_connection.is_empty() and not b_connection.is_empty():
			start_level = clampf(start_level, end_level - allowed, end_level + allowed)
		else:
			end_level = clampf(end_level, start_level - allowed, start_level + allowed)

	_profiles.append({"from": a, "to": b, "y0": start_level, "y1": end_level})
	_refresh()
	return true


func intersects_lots(start: Vector3, end: Vector3, lots: Array[Dictionary]) -> bool:
	# Distancia da reta proposta aos centros dos lotes, com folga para a pista.
	var from := Vector2(start.x, start.z)
	var delta := Vector2(end.x, end.z) - from
	var sq: float = delta.length_squared()
	if sq < 0.01:
		return true
	for lot in lots:
		var center: Vector2 = lot["center"]
		var t: float = clampf((center - from).dot(delta) / sq, 0.0, 1.0)
		var gap: float = center.distance_to(from + delta * t)
		var limit: float = maxf(float(lot["width"]), float(lot["depth"])) * 0.5 + SIDEWALK_WIDTH * 0.5 + 0.6
		if gap < limit:
			return true
	return false


func is_on_road(location: Vector3, margin: float = 1.5) -> bool:
	var point := Vector2(location.x, location.z)
	for profile in _profiles:
		var a: Vector3 = profile["from"]
		var b: Vector3 = profile["to"]
		var start := Vector2(a.x, a.z)
		var axis := Vector2(b.x - a.x, b.z - a.z)
		var len_sq: float = axis.length_squared()
		if len_sq <= 0.01:
			continue
		var t: float = clampf((point - start).dot(axis) / len_sq, 0.0, 1.0)
		if point.distance_to(start + axis * t) < SIDEWALK_WIDTH * 0.5 + margin:
			return true
	return false


func get_profiles() -> Array[Dictionary]:
	return _profiles.duplicate(true)


func get_junctions() -> Array[Dictionary]:
	return _junctions.duplicate(true)


func _refresh() -> void:
	road_count = _profiles.size()
	_junctions.clear()
	for i in range(_profiles.size()):
		for j in range(i + 1, _profiles.size()):
			var first: Dictionary = _profiles[i]
			var second: Dictionary = _profiles[j]
			var collision: Dictionary = _segment_intersection(first["from"], first["to"], second["from"], second["to"])
			if collision.is_empty():
				continue
			var first_y: float = _profile_level(first, float(collision["t"]))
			var second_y: float = _profile_level(second, float(collision["u"]))
			if absf(first_y - second_y) > 0.15:
				continue
			var point: Vector2 = collision["point"]
			var duplicate := false
			for known in _junctions:
				if point.distance_to(known["point"]) < 1.0:
					duplicate = true
					break
			if not duplicate:
				_junctions.append({"point": point, "grade": (first_y + second_y) * 0.5})

	terrain.set_road_profiles(_profiles)
	_rebuild_visuals()


func _near_junction(point: Vector2, radius: float) -> bool:
	for junction in _junctions:
		if point.distance_to(junction["point"]) < radius:
			return true
	return false


func _append_strip(st: SurfaceTool, start: Vector3, end: Vector3, y0: float, y1: float, width: float, offset: float, lift: float) -> void:
	var direction: Vector2 = _horizontal(end) - _horizontal(start)
	var length: float = direction.length()
	if length <= 0.0001:
		return
	var lateral := Vector3(-direction.y / length, 0.0, direction.x / length)
	var steps := maxi(1, int(ceil(length / 6.0)))
	for i in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var left0: Vector3 = start.lerp(end, t0) + lateral * (offset - width * 0.5)
		var right0: Vector3 = start.lerp(end, t0) + lateral * (offset + width * 0.5)
		var left1: Vector3 = start.lerp(end, t1) + lateral * (offset - width * 0.5)
		var right1: Vector3 = start.lerp(end, t1) + lateral * (offset + width * 0.5)
		left0.y = lerpf(y0, y1, t0) + lift
		right0.y = left0.y
		left1.y = lerpf(y0, y1, t1) + lift
		right1.y = left1.y
		# Essa ordem produz a normal frontal voltada para cima no Godot.
		for vertex in [left0, left1, right0, right0, left1, right1]:
			st.set_uv(Vector2(vertex.x * 0.18, vertex.z * 0.18))
			st.add_vertex(vertex)


func _append_junction(st: SurfaceTool, point: Vector2, grade: float) -> void:
	# Tampa a sobreposicao de asfalto coplanar dos dois eixos.
	# Quarteiroes ortogonais primeiro; geometrias complexas ficam para M04.
	var a := Vector3(point.x, 0.0, point.y - 5.95)
	var b := Vector3(point.x, 0.0, point.y + 5.95)
	_append_strip(st, a, b, grade, grade, 11.9, 0.0, 0.107)


func _append_crosswalks(st: SurfaceTool, junction: Dictionary) -> void:
	# Zebras nas quatro aproximacoes, independentes do modulo 3D importado.
	var center: Vector2 = junction["point"]
	for profile in _profiles:
		var a: Vector3 = profile["from"]
		var b: Vector3 = profile["to"]
		var start := Vector2(a.x, a.z)
		var length_axis := Vector2(b.x - a.x, b.z - a.z)
		var squared: float = length_axis.length_squared()
		if squared < 1.0:
			continue
		var t: float = clampf((center - start).dot(length_axis) / squared, 0.0, 1.0)
		if center.distance_to(start + length_axis * t) > 1.0:
			continue
		var length: float = sqrt(squared)
		var axis := Vector3(length_axis.x / length, 0.0, length_axis.y / length)
		var sideways := Vector3(-axis.z, 0.0, axis.x)
		for sign in [-1.0, 1.0]:
			var distance_on_road: float = length * t + sign * 7.7
			if distance_on_road < 3.0 or distance_on_road > length - 3.0:
				continue
			var position: Vector3 = a.lerp(b, distance_on_road / length)
			var level: float = _profile_level(profile, distance_on_road / length)
			for stripe_index in range(-3, 4):
				var stripe: Vector3 = position + sideways * (float(stripe_index) * 1.08)
				_append_strip(st, stripe - axis * 0.95, stripe + axis * 0.95,
						level, level, 0.66, 0.0, 0.112)
			# Linha de retencao antes da faixa, fora do miolo do cruzamento.
			var stop_distance: float = length * t + sign * 12.0
			if stop_distance > 2.0 and stop_distance < length - 2.0:
				var stop_center: Vector3 = a.lerp(b, stop_distance / length)
				var stop_level: float = _profile_level(profile, stop_distance / length)
				_append_strip(st, stop_center - sideways * 3.75,
						stop_center + sideways * 3.75,
						stop_level, stop_level, 0.18, 0.0, 0.112)
			crosswalk_count += 1


func _commit(st: SurfaceTool, label: String, material: Material) -> void:
	# SurfaceTool não possui get_vertex_count() no Godot 4.7.
	# Verificamos os vértices exportados antes de calcular as normais.
	var arrays: Array = st.commit_to_arrays()
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
		return
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return
	var surface := SurfaceTool.new()
	surface.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
	surface.generate_normals()
	var mesh: ArrayMesh = surface.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	add_child(instance)


func _rebuild_visuals() -> void:
	crosswalk_count = 0
	for child in get_children():
		if child is MeshInstance3D:
			remove_child(child)
			child.queue_free()

	var sidewalk := SurfaceTool.new()
	var asphalt := SurfaceTool.new()
	var curb := SurfaceTool.new()
	var paint := SurfaceTool.new()
	var center := SurfaceTool.new()
	var seams := SurfaceTool.new()
	for st in [sidewalk, asphalt, curb, paint, center, seams]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for road in _profiles:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var y0: float = road["y0"]
		var y1: float = road["y1"]
		var length: float = _horizontal(a).distance_to(_horizontal(b))
		_append_strip(asphalt, a, b, y0, y1, ROAD_WIDTH, 0.0, 0.075)
		for side in [-1.0, 1.0]:
			_append_strip(paint, a, b, y0, y1, 0.10, side * 3.93, 0.090)
		# As calcadas sao bandas externas, nunca um plano sob o asfalto.
		# Perto das esquinas elas param para abrir o cruzamento.
		var segment_count: int = maxi(1, int(ceil(length / 2.0)))
		for i in range(segment_count):
			var t0: float = float(i) / float(segment_count)
			var t1: float = float(i + 1) / float(segment_count)
			var mid: Vector3 = a.lerp(b, (t0 + t1) * 0.5)
			if _near_junction(_horizontal(mid), 6.4):
				continue
			for side in [-1.0, 1.0]:
				_append_strip(sidewalk, a.lerp(b, t0), a.lerp(b, t1),
						lerpf(y0, y1, t0), lerpf(y0, y1, t1),
						1.5, side * 5.15, 0.16)
				_append_strip(curb, a.lerp(b, t0), a.lerp(b, t1),
						lerpf(y0, y1, t0), lerpf(y0, y1, t1),
						0.18, side * 4.43, 0.185)

		var position := 1.6
		while position < length - 2.2:
			var next: float = minf(position + 3.0, length - 1.4)
			var midpoint: Vector3 = a.lerp(b, (position + next) * 0.5 / length)
			if not _near_junction(_horizontal(midpoint), 8.7):
				_append_strip(center, a.lerp(b, position / length), a.lerp(b, next / length),
						lerpf(y0, y1, position / length), lerpf(y0, y1, next / length),
						0.16, 0.0, 0.096)
			position += 8.0

		var seam_at := 3.0
		while seam_at < length - 1.0:
			var t: float = seam_at / length
			var y: float = lerpf(y0, y1, t)
			var center_position: Vector3 = a.lerp(b, t)
			var forward: Vector3 = (b - a).normalized()
			for side in [-1.0, 1.0]:
				_append_strip(seams, center_position - forward * 0.034,
						center_position + forward * 0.034, y, y,
						1.28, side * 5.13, 0.177)
			seam_at += 3.0

	for junction in _junctions:
		_append_junction(asphalt, junction["point"], float(junction["grade"]))
		_append_crosswalks(paint, junction)

	_commit(asphalt, "RoadSurface", _materials["asphalt"])
	_commit(sidewalk, "RoadSidewalk", _materials["sidewalk"])
	_commit(curb, "RoadCurb", _materials["curb"])
	_commit(paint, "RoadEdgePaint", _materials["marking"])
	_commit(center, "RoadLanePaint", _materials["center"])
	_commit(seams, "SidewalkJoints", _materials["seams"])
