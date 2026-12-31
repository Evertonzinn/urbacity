extends Node3D
## Tráfego leve em MultiMesh (GL Compatibility) seguindo as vias de roads.gd.

const LANE_OFFSET := 2.05
const ASPHALT_LIFT := 0.075
const MIN_ROAD_LEN := 10.0

const CAR_COLORS: Array[Color] = [
	Color("#d9483b"),
	Color("#e6e9ec"),
	Color("#355c8a"),
	Color("#3c444d"),
	Color("#c9a13b"),
	Color("#4e7a5e"),
]

var terrain
var roads
var car_count := 0

var _cars: Array[Dictionary] = []
var _night_factor := 0.0
var _body_mat: StandardMaterial3D
var _cabin_mat: StandardMaterial3D
var _headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _mm_body: MultiMesh
var _mm_cabin: MultiMesh
var _mm_head: MultiMesh
var _mm_tail: MultiMesh


func _ready() -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.vertex_color_use_as_albedo = true
	_body_mat.roughness = 0.35
	_body_mat.metallic = 0.35

	_cabin_mat = StandardMaterial3D.new()
	_cabin_mat.albedo_color = Color("#1e2936")
	_cabin_mat.roughness = 0.18
	_cabin_mat.metallic = 0.4

	_headlight_mat = StandardMaterial3D.new()
	_headlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	set_night_factor(_night_factor)
	rebuild()


func set_night_factor(night: float) -> void:
	_night_factor = clampf(night, 0.0, 1.0)
	if _headlight_mat != null:
		_headlight_mat.albedo_color = Color("#b8bec4").lerp(Color("#fff1c2"), _night_factor)
	if _taillight_mat != null:
		_taillight_mat.albedo_color = Color("#7a2222").lerp(Color("#ff3a30"), _night_factor)


func _create_mmi(label: String, mesh: Mesh, mat: Material, count: int, use_colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = mm
	instance.material_override = mat
	var half: float = (float(terrain.HALF_SIZE) + 40.0) if terrain != null else 880.0
	instance.custom_aabb = AABB(Vector3(-half, -40.0, -half), Vector3(half * 2.0, 140.0, half * 2.0))
	add_child(instance)
	return mm


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_cars.clear()
	_mm_body = null
	_mm_cabin = null
	_mm_head = null
	_mm_tail = null
	car_count = 0

	if roads == null or _body_mat == null:
		return

	var profiles: Array[Dictionary] = roads.get_profiles()
	var seed_idx := 0
	for road in profiles:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var delta := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length: float = delta.length()
		if length < MIN_ROAD_LEN:
			continue
		var dir: Vector3 = delta / length
		var lateral := Vector3(-dir.z, 0.0, dir.x)
		var y0: float = float(road["y0"])
		var y1: float = float(road["y1"])
		var per_lane: int = clampi(int(length / 40.0), 1, 4)
		for dir_flag_raw in [1.0, -1.0]:
			var dir_flag: float = float(dir_flag_raw)
			var lane_speed: float = 7.8 + (1.2 if dir_flag > 0.0 else 0.0)
			for i in range(per_lane):
				var offset: float = 0.25 if dir_flag > 0.0 else 0.7
				var base_t: float = (float(i) + offset) / float(per_lane)
				_cars.append({
					"from": a,
					"to": b,
					"y0": y0,
					"y1": y1,
					"length": length,
					"dir": dir,
					"lateral": lateral,
					"dir_flag": dir_flag,
					"t": clampf(base_t, 0.05, 0.95),
					"speed": lane_speed,
					"color": CAR_COLORS[seed_idx % CAR_COLORS.size()],
				})
				seed_idx += 1

	car_count = _cars.size()
	if car_count == 0:
		return

	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.75, 0.66, 3.80)
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.50, 0.52, 1.95)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(1.36, 0.16, 0.08)
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(1.36, 0.14, 0.08)

	_mm_body = _create_mmi("CarBodies", body_mesh, _body_mat, car_count, true)
	_mm_cabin = _create_mmi("CarCabins", cabin_mesh, _cabin_mat, car_count, false)
	_mm_head = _create_mmi("CarHeadlights", head_mesh, _headlight_mat, car_count, false)
	_mm_tail = _create_mmi("CarTaillights", tail_mesh, _taillight_mat, car_count, false)

	for i in range(car_count):
		var col: Color = _cars[i]["color"]
		_mm_body.set_instance_color(i, col)

	_update_transforms()


func _process(delta: float) -> void:
	if _cars.is_empty() or _mm_body == null:
		return
	for car in _cars:
		var t: float = float(car["t"]) + float(car["dir_flag"]) * (float(car["speed"]) * delta / float(car["length"]))
		if t > 0.96:
			t = 0.04
		elif t < 0.04:
			t = 0.96
		car["t"] = t
	_update_transforms()


func _update_transforms() -> void:
	for i in range(_cars.size()):
		var car: Dictionary = _cars[i]
		var a: Vector3 = car["from"]
		var b: Vector3 = car["to"]
		var dir: Vector3 = car["dir"]
		var lateral: Vector3 = car["lateral"]
		var dir_flag: float = float(car["dir_flag"])
		var t: float = float(car["t"])

		var pos: Vector3 = a.lerp(b, t) + lateral * (LANE_OFFSET * dir_flag)
		pos.y = lerpf(float(car["y0"]), float(car["y1"]), t) + ASPHALT_LIFT

		var heading: Vector3 = dir * dir_flag
		var basis := Basis(Vector3.UP, atan2(heading.x, heading.z))
		var car_tf := Transform3D(basis, pos)

		_mm_body.set_instance_transform(i, car_tf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.48, 0.0)))
		_mm_cabin.set_instance_transform(i, car_tf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.04, -0.20)))
		_mm_head.set_instance_transform(i, car_tf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 1.91)))
		_mm_tail.set_instance_transform(i, car_tf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.54, -1.91)))