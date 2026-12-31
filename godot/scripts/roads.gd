extends Node3D
## M03+: vias com UV orientado, asfalto PBR procedural (pneus + normal + roughness),
## meio-fio 3D, validação de áreas compradas e saia externa em RoadVerticalTrim.

const ROAD_WIDTH := 8.8
const SIDEWALK_WIDTH := 11.8
const MAX_SLOPE := 0.05
const CONNECT_DISTANCE := 5.8
const ASPHALT_LIFT := 0.075
const EDGE_PAINT_LIFT := 0.098
const CENTER_PAINT_LIFT := 0.102
const JUNCTION_LIFT := 0.109
const CROSSWALK_LIFT := 0.118
const SIDEWALK_LIFT := 0.175
const SIDEWALK_SKIRT_BOTTOM := -0.35
const CURB_TOP_LIFT := 0.198
const CURB_BASE_LIFT := 0.068
const SEAM_LIFT := 0.189

var terrain
var road_count := 0
var crosswalk_count := 0
var _profiles: Array[Dictionary] = []
var _junctions: Array[Dictionary] = []
var _materials: Dictionary = {}


func _ready() -> void:
	var asphalt_mat := _material(Color.WHITE, 0.90)
	var asphalt_maps: Dictionary = _build_asphalt_maps()
	asphalt_mat.albedo_texture = asphalt_maps["albedo"]
	asphalt_mat.roughness_texture = asphalt_maps["roughness"]
	asphalt_mat.normal_enabled = true
	asphalt_mat.normal_texture = asphalt_maps["normal"]
	asphalt_mat.normal_scale = 0.65
	_materials["asphalt"] = asphalt_mat

	var sidewalk_mat := _material(Color.WHITE, 0.88)
	var sidewalk_maps: Dictionary = _build_sidewalk_maps()
	sidewalk_mat.albedo_texture = sidewalk_maps["albedo"]
	sidewalk_mat.normal_enabled = true
	sidewalk_mat.normal_texture = sidewalk_maps["normal"]
	sidewalk_mat.normal_scale = 0.45
	_materials["sidewalk"] = sidewalk_mat

	_materials["curb"] = _material(Color("#cfc8b7"), 0.86)
	_materials["marking"] = _material(Color("#ede8d8"), 0.72)
	_materials["center"] = _material(Color("#eab64f"), 0.70)
	_materials["seams"] = _material(Color("#727770"), 0.95)


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_BACK
	return material


func _hash2(x: int, y: int, seed_val: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


func _build_normal_from_heights(heights: PackedFloat32Array, size: int, strength: float) -> ImageTexture:
	var normal_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		var ym: int = (y - 1 + size) % size
		var yp: int = (y + 1) % size
		for x in range(size):
			var xm: int = (x - 1 + size) % size
			var xp: int = (x + 1) % size
			var dx: float = (heights[y * size + xp] - heights[y * size + xm]) * strength
			var dy: float = (heights[yp * size + x] - heights[ym * size + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	normal_img.generate_mipmaps()
	return ImageTexture.create_from_image(normal_img)


func _build_asphalt_maps() -> Dictionary:
	var size := 256
	var albedo_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rough_img := Image.create(size, size, false, Image.FORMAT_L8)
	var heights := PackedFloat32Array()
	heights.resize(size * size)
	for y in range(size):
		var v_wave: float = sin(float(y) / float(size) * TAU * 2.0) * 0.015
		for x in range(size):
			var u: float = float(x) / float(size)
			var g1: float = _hash2(x, y, 17)
			var g2: float = _hash2(x >> 1, y >> 1, 53)
			var grain: float = g1 * 0.65 + g2 * 0.35
			var track_l: float = exp(-pow((u - 0.27) / 0.095, 2.0))
			var track_r: float = exp(-pow((u - 0.73) / 0.095, 2.0))
			var track: float = maxf(track_l, track_r)
			var edge_dirt: float = smoothstep(0.38, 0.5, absf(u - 0.5))
			var base: float = clampf(0.175 + (grain - 0.5) * 0.085 - track * 0.032 - edge_dirt * 0.04 + v_wave, 0.08, 0.32)
			albedo_img.set_pixel(x, y, Color(base * 0.98, base, base * 1.05))
			var rough: float = clampf(0.94 - track * 0.22 + (grain - 0.5) * 0.08, 0.55, 0.99)
			rough_img.set_pixel(x, y, Color(rough, rough, rough))
			heights[y * size + x] = grain * (1.0 - track * 0.35)
	albedo_img.generate_mipmaps()
	rough_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"roughness": ImageTexture.create_from_image(rough_img),
		"normal": _build_normal_from_heights(heights, size, 1.8)
	}


func _build_sidewalk_maps() -> Dictionary:
	var size := 128
	var albedo_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var heights := PackedFloat32Array()
	heights.resize(size * size)
	for y in range(size):
		var seam_y: bool = (y % 64) < 3
		for x in range(size):
			var seam_x: bool = (x % 64) < 3
			var grain: float = _hash2(x, y, 91) * 0.7 + _hash2(x >> 2, y >> 2, 131) * 0.3
			var tile_tint: float = (_hash2(x >> 6, y >> 6, 211) - 0.5) * 0.045
			var val: float = 0.61 + (grain - 0.5) * 0.07 + tile_tint
			var h: float = grain * 0.5 + 0.5
			if seam_x or seam_y:
				val *= 0.66
				h = 0.1
			albedo_img.set_pixel(x, y, Color(val * 1.02, val * 1.01, val * 0.96))
			heights[y * size + x] = h
	albedo_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": _build_normal_from_heights(heights, size, 1.3)
	}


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


func _segment_within_owned_area(a: Vector3, b: Vector3, length: float) -> bool:
	if terrain == null or not terrain.has_method("is_world_owned"):
		return true
	var span_checks: int = maxi(2, int(ceil(length / 20.0)))
	for ci in range(span_checks + 1):
		var pt: Vector3 = a.lerp(b, float(ci) / float(span_checks))
		if not terrain.is_world_owned(pt.x, pt.z):
			return false
	return true


func load_initial_roads() -> void:
	_profiles.clear()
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
	if not _segment_within_owned_area(a, b, length):
		return false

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


func find_segment_at(location: Vector3, max_distance: float = 5.5) -> int:
	var point := Vector2(location.x, location.z)
	var best_distance: float = max_distance
	var best_index := -1
	for i in range(_profiles.size()):
		var road: Dictionary = _profiles[i]
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var start := Vector2(a.x, a.z)
		var axis := Vector2(b.x - a.x, b.z - a.z)
		var length_sq: float = axis.length_squared()
		if length_sq < 0.01:
			continue
		var t: float = clampf((point - start).dot(axis) / length_sq, 0.0, 1.0)
		var distance: float = point.distance_to(start + axis * t)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index


func demolish_segment(index: int) -> Dictionary:
	# Remove somente um segmento completo; nao subdivide cruzamentos.
	if index < 0 or index >= _profiles.size():
		return {}
	var removed: Dictionary = _profiles[index].duplicate(true)
	_profiles.remove_at(index)
	_refresh()
	return removed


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
				var dir_a: Vector2 = (_horizontal(first["to"]) - _horizontal(first["from"])).normalized()
				var dir_b: Vector2 = (_horizontal(second["to"]) - _horizontal(second["from"])).normalized()
				_junctions.append({
					"point": point,
					"grade": (first_y + second_y) * 0.5,
					"orthogonal": absf(dir_a.dot(dir_b)) < 0.18
				})

	terrain.set_road_profiles(_profiles)
	_rebuild_visuals()


func _near_junction(point: Vector2, radius: float) -> bool:
	for junction in _junctions:
		if point.distance_to(junction["point"]) < radius:
			return true
	return false


func _append_strip_uv(
	st: SurfaceTool,
	start: Vector3,
	end: Vector3,
	y0: float,
	y1: float,
	width: float,
	offset: float,
	lift: float,
	u0: float = 0.0,
	u1: float = 1.0,
	v0: float = 0.0,
	v1: float = 1.0
) -> void:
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
		var sv0: float = lerpf(v0, v1, t0)
		var sv1: float = lerpf(v0, v1, t1)
		st.set_uv(Vector2(u0, sv0)); st.add_vertex(left0)
		st.set_uv(Vector2(u0, sv1)); st.add_vertex(left1)
		st.set_uv(Vector2(u1, sv0)); st.add_vertex(right0)
		st.set_uv(Vector2(u1, sv0)); st.add_vertex(right0)
		st.set_uv(Vector2(u0, sv1)); st.add_vertex(left1)
		st.set_uv(Vector2(u1, sv1)); st.add_vertex(right1)


func _append_vertical_edge(
	st: SurfaceTool,
	start: Vector3,
	end: Vector3,
	y0: float,
	y1: float,
	offset: float,
	top_lift: float,
	bot_lift: float,
	face_positive_lateral: bool,
	v0: float,
	v1: float
) -> void:
	var direction: Vector2 = _horizontal(end) - _horizontal(start)
	var length: float = direction.length()
	if length <= 0.0001:
		return
	var lateral := Vector3(-direction.y / length, 0.0, direction.x / length)
	var steps := maxi(1, int(ceil(length / 6.0)))
	for i in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var p0: Vector3 = start.lerp(end, t0) + lateral * offset
		var p1: Vector3 = start.lerp(end, t1) + lateral * offset
		var top0 := Vector3(p0.x, lerpf(y0, y1, t0) + top_lift, p0.z)
		var top1 := Vector3(p1.x, lerpf(y0, y1, t1) + top_lift, p1.z)
		var bot0 := Vector3(p0.x, lerpf(y0, y1, t0) + bot_lift, p0.z)
		var bot1 := Vector3(p1.x, lerpf(y0, y1, t1) + bot_lift, p1.z)
		var sv0: float = lerpf(v0, v1, t0)
		var sv1: float = lerpf(v0, v1, t1)
		if face_positive_lateral:
			st.set_uv(Vector2(0.0, sv0)); st.add_vertex(top0)
			st.set_uv(Vector2(0.0, sv1)); st.add_vertex(top1)
			st.set_uv(Vector2(0.2, sv0)); st.add_vertex(bot0)
			st.set_uv(Vector2(0.2, sv0)); st.add_vertex(bot0)
			st.set_uv(Vector2(0.0, sv1)); st.add_vertex(top1)
			st.set_uv(Vector2(0.2, sv1)); st.add_vertex(bot1)
		else:
			st.set_uv(Vector2(0.0, sv0)); st.add_vertex(top0)
			st.set_uv(Vector2(0.2, sv0)); st.add_vertex(bot0)
			st.set_uv(Vector2(0.0, sv1)); st.add_vertex(top1)
			st.set_uv(Vector2(0.2, sv0)); st.add_vertex(bot0)
			st.set_uv(Vector2(0.2, sv1)); st.add_vertex(bot1)
			st.set_uv(Vector2(0.0, sv1)); st.add_vertex(top1)


func _append_junction(
	asphalt: SurfaceTool,
	sidewalk: SurfaceTool,
	curb: SurfaceTool,
	curb_faces: SurfaceTool,
	junction: Dictionary
) -> void:
	var point: Vector2 = junction["point"]
	var grade: float = float(junction["grade"])
	var is_ortho: bool = bool(junction.get("orthogonal", false))
	var half_span: float = 5.95 if not is_ortho else 6.45
	var width: float = 11.9 if not is_ortho else 8.95
	_append_strip_uv(asphalt, Vector3(point.x, 0.0, point.y - half_span),
			Vector3(point.x, 0.0, point.y + half_span), grade, grade, width, 0.0, JUNCTION_LIFT, 0.35, 0.65, 0.0, 1.0)
	if not is_ortho:
		return
	_append_strip_uv(asphalt, Vector3(point.x - half_span, 0.0, point.y),
			Vector3(point.x + half_span, 0.0, point.y), grade, grade, width, 0.0, JUNCTION_LIFT, 0.35, 0.65, 0.0, 1.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_append_strip_uv(sidewalk, Vector3(point.x + sx * 5.4, 0.0, point.y + sz * 4.4),
					Vector3(point.x + sx * 5.4, 0.0, point.y + sz * 6.45),
					grade, grade, 2.05, 0.0, SIDEWALK_LIFT)
			_append_strip_uv(curb, Vector3(point.x + sx * 4.43, 0.0, point.y + sz * 4.35),
					Vector3(point.x + sx * 4.43, 0.0, point.y + sz * 6.45),
					grade, grade, 0.20, 0.0, CURB_TOP_LIFT)
			_append_strip_uv(curb, Vector3(point.x + sx * 4.35, 0.0, point.y + sz * 4.43),
					Vector3(point.x + sx * 6.45, 0.0, point.y + sz * 4.43),
					grade, grade, 0.20, 0.0, CURB_TOP_LIFT)
			_append_vertical_edge(curb_faces, Vector3(point.x + sx * 4.33, 0.0, point.y + sz * 4.35),
					Vector3(point.x + sx * 4.33, 0.0, point.y + sz * 6.45),
					grade, grade, 0.0, CURB_TOP_LIFT, CURB_BASE_LIFT, (sx * sz) > 0.0, 0.0, 1.0)
			_append_vertical_edge(curb_faces, Vector3(point.x + sx * 4.35, 0.0, point.y + sz * 4.33),
					Vector3(point.x + sx * 6.45, 0.0, point.y + sz * 4.33),
					grade, grade, 0.0, CURB_TOP_LIFT, CURB_BASE_LIFT, (sx * sz) < 0.0, 0.0, 1.0)


func _append_crosswalks(st: SurfaceTool, junction: Dictionary) -> void:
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
		for sign_dir in [-1.0, 1.0]:
			var distance_on_road: float = length * t + sign_dir * 7.7
			if distance_on_road < 3.0 or distance_on_road > length - 3.0:
				continue
			var pos: Vector3 = a.lerp(b, distance_on_road / length)
			var level: float = _profile_level(profile, distance_on_road / length)
			for stripe_index in range(-3, 4):
				var stripe: Vector3 = pos + sideways * (float(stripe_index) * 1.08)
				_append_strip_uv(st, stripe - axis * 0.95, stripe + axis * 0.95,
						level, level, 0.66, 0.0, CROSSWALK_LIFT)
			var stop_distance: float = length * t + sign_dir * 12.0
			if stop_distance > 2.0 and stop_distance < length - 2.0:
				var stop_center: Vector3 = a.lerp(b, stop_distance / length)
				var stop_level: float = _profile_level(profile, stop_distance / length)
				_append_strip_uv(st, stop_center - sideways * 3.75,
						stop_center + sideways * 3.75,
						stop_level, stop_level, 0.20, 0.0, CROSSWALK_LIFT)
			crosswalk_count += 1


func _commit_to(parent: Node, st: SurfaceTool, label: String, material: Material) -> void:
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
	parent.add_child(instance)


func _rebuild_visuals() -> void:
	crosswalk_count = 0
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var sidewalk := SurfaceTool.new()
	var asphalt := SurfaceTool.new()
	var curb := SurfaceTool.new()
	var paint := SurfaceTool.new()
	var center := SurfaceTool.new()
	var seams := SurfaceTool.new()
	var curb_faces := SurfaceTool.new()
	var sidewalk_skirts := SurfaceTool.new()
	for st in [sidewalk, asphalt, curb, paint, center, seams, curb_faces, sidewalk_skirts]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for road in _profiles:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var y0: float = road["y0"]
		var y1: float = road["y1"]
		var length: float = _horizontal(a).distance_to(_horizontal(b))
		var v_road_end: float = maxf(1.0, length / 8.0)

		_append_strip_uv(asphalt, a, b, y0, y1, ROAD_WIDTH, 0.0, ASPHALT_LIFT, 0.0, 1.0, 0.0, v_road_end)
		for side in [-1.0, 1.0]:
			_append_strip_uv(paint, a, b, y0, y1, 0.12, side * 3.93, EDGE_PAINT_LIFT)

		var segment_count: int = maxi(1, int(ceil(length / 2.0)))
		for i in range(segment_count):
			var t0: float = float(i) / float(segment_count)
			var t1: float = float(i + 1) / float(segment_count)
			var mid: Vector3 = a.lerp(b, (t0 + t1) * 0.5)
			if _near_junction(_horizontal(mid), 6.4):
				continue
			var sa: Vector3 = a.lerp(b, t0)
			var sb: Vector3 = a.lerp(b, t1)
			var sy0: float = lerpf(y0, y1, t0)
			var sy1: float = lerpf(y0, y1, t1)
			var sv0: float = length * t0 / 4.0
			var sv1: float = length * t1 / 4.0
			for side in [-1.0, 1.0]:
				_append_strip_uv(sidewalk, sa, sb, sy0, sy1, 1.5, side * 5.15, SIDEWALK_LIFT, 0.0, 1.0, sv0, sv1)
				_append_strip_uv(curb, sa, sb, sy0, sy1, 0.20, side * 4.43, CURB_TOP_LIFT, 0.0, 1.0, sv0, sv1)
				_append_vertical_edge(curb_faces, sa, sb, sy0, sy1, side * 4.33,
						CURB_TOP_LIFT, CURB_BASE_LIFT, side < 0.0, sv0, sv1)
				_append_vertical_edge(sidewalk_skirts, sa, sb, sy0, sy1, side * 5.90,
						SIDEWALK_LIFT, SIDEWALK_SKIRT_BOTTOM, side > 0.0, sv0, sv1)

		var pos := 1.6
		while pos < length - 2.2:
			var next: float = minf(pos + 3.0, length - 1.4)
			var midpoint: Vector3 = a.lerp(b, (pos + next) * 0.5 / length)
			if not _near_junction(_horizontal(midpoint), 8.7):
				_append_strip_uv(center, a.lerp(b, pos / length), a.lerp(b, next / length),
						lerpf(y0, y1, pos / length), lerpf(y0, y1, next / length),
						0.17, 0.0, CENTER_PAINT_LIFT)
			pos += 8.0

		var seam_at := 3.0
		while seam_at < length - 1.0:
			var t: float = seam_at / length
			var y: float = lerpf(y0, y1, t)
			var center_pos: Vector3 = a.lerp(b, t)
			var forward: Vector3 = (b - a).normalized()
			if not _near_junction(_horizontal(center_pos), 6.4):
				for side in [-1.0, 1.0]:
					_append_strip_uv(seams, center_pos - forward * 0.036,
							center_pos + forward * 0.036, y, y,
							1.30, side * 5.15, SEAM_LIFT)
			seam_at += 3.0

	for junction in _junctions:
		_append_junction(asphalt, sidewalk, curb, curb_faces, junction)
		_append_crosswalks(paint, junction)

	_commit_to(self, asphalt, "RoadSurface", _materials["asphalt"])
	_commit_to(self, sidewalk, "RoadSidewalk", _materials["sidewalk"])
	_commit_to(self, curb, "RoadCurb", _materials["curb"])
	_commit_to(self, paint, "RoadEdgePaint", _materials["marking"])
	_commit_to(self, center, "RoadLanePaint", _materials["center"])
	_commit_to(self, seams, "SidewalkJoints", _materials["seams"])

	var vertical_trim := Node3D.new()
	vertical_trim.name = "RoadVerticalTrim"
	add_child(vertical_trim)
	_commit_to(vertical_trim, curb_faces, "CurbFaces", _materials["curb"])
	_commit_to(vertical_trim, sidewalk_skirts, "SidewalkSkirts", _materials["sidewalk"])


## Encaixa o cursor em pontas de vias (raio 7.5m) ou no eixo de uma via (raio 5.5m).
func snap_point(raw_pos: Vector3) -> Dictionary:
	var p := Vector2(raw_pos.x, raw_pos.z)
	var best_pt := p
	var best_d := 7.5
	var snapped := false
	for road in _profiles:
		for end_key in ["from", "to"]:
			var ep: Vector2 = _horizontal(road[end_key])
			var d: float = p.distance_to(ep)
			if d < best_d:
				best_d = d
				best_pt = ep
				snapped = true
	if not snapped:
		best_d = 5.5
		for road in _profiles:
			var a: Vector2 = _horizontal(road["from"])
			var span: Vector2 = _horizontal(road["to"]) - a
			var sq: float = span.length_squared()
			if sq < 0.01:
				continue
			var t: float = clampf((p - a).dot(span) / sq, 0.0, 1.0)
			var proj := a + span * t
			var d: float = p.distance_to(proj)
			if d < best_d:
				best_d = d
				best_pt = proj
				snapped = true
	if not snapped:
		best_pt = Vector2(roundf(p.x / 3.0) * 3.0, roundf(p.y / 3.0) * 3.0)
	var y: float = terrain.mesh_height_at(best_pt.x, best_pt.y)
	return {"position": Vector3(best_pt.x, y, best_pt.y), "snapped": snapped}


## Valida se um segmento é construível sem alterar o mapa (usado no Ghost Preview).
func can_build_road(start: Vector3, end: Vector3, lots: Array[Dictionary]) -> Dictionary:
	var a := Vector3(roundf(start.x / 3.0) * 3.0, 0.0, roundf(start.z / 3.0) * 3.0)
	var b := Vector3(roundf(end.x / 3.0) * 3.0, 0.0, roundf(end.z / 3.0) * 3.0)
	var length: float = _horizontal(a).distance_to(_horizontal(b))
	if length < 7.0:
		return {"ok": false, "reason": "Muito curta (< 7 m)", "length": length}
	if not _segment_within_owned_area(a, b, length):
		return {"ok": false, "reason": "Fora da área comprada", "length": length}
	for existing in _profiles:
		var p: Vector3 = existing["from"]
		var q: Vector3 = existing["to"]
		if (a.distance_to(p) < 1.0 and b.distance_to(q) < 1.0) or (a.distance_to(q) < 1.0 and b.distance_to(p) < 1.0):
			return {"ok": false, "reason": "Via duplicada", "length": length}
	if intersects_lots(a, b, lots):
		return {"ok": false, "reason": "Atravessa lote construído", "length": length}
	var start_level: float = terrain.height_at(a.x, a.z)
	var end_level: float = terrain.height_at(b.x, b.z)
	var a_conn: Dictionary = _closest_existing(a)
	var b_conn: Dictionary = _closest_existing(b)
	if not a_conn.is_empty():
		start_level = float(a_conn["grade"])
	if not b_conn.is_empty():
		end_level = float(b_conn["grade"])
	var crossing_grades: Array[float] = []
	for existing in _profiles:
		var crossing: Dictionary = _segment_intersection(a, b, existing["from"], existing["to"])
		if not crossing.is_empty():
			crossing_grades.append(_profile_level(existing, float(crossing["u"])))
	if not crossing_grades.is_empty():
		var lvl: float = crossing_grades[0]
		for v in crossing_grades:
			if absf(v - lvl) > 0.15:
				return {"ok": false, "reason": "Cotas de cruzamento incompatíveis", "length": length}
	else:
		if not a_conn.is_empty() and not b_conn.is_empty() and absf(end_level - start_level) > length * MAX_SLOPE:
			return {"ok": false, "reason": "Inclinação > 5%", "length": length}
	return {"ok": true, "reason": "", "length": length}


func load_profiles(saved_profiles: Array) -> void:
	_profiles.clear()
	for p in saved_profiles:
		if not (p is Dictionary):
			continue
		var f = p.get("from", [0, 0, 0])
		var t = p.get("to", [0, 0, 0])
		if not (f is Array) or not (t is Array) or f.size() < 3 or t.size() < 3:
			continue
		_profiles.append({
			"from": Vector3(float(f[0]), float(f[1]), float(f[2])),
			"to": Vector3(float(t[0]), float(t[1]), float(t[2])),
			"y0": float(p.get("y0", 0.0)),
			"y1": float(p.get("y1", 0.0)),
		})
	_refresh()