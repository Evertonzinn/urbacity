extends Node3D
## Raio-X Subsolo (tecla U): água, esgoto, dutos elétricos, ramais prediais e metrô animado.

var terrain
var roads
var buildings
var active := false

var _trains: Array[Dictionary] = []
var _train_mmi: MultiMeshInstance3D
var _metro_line: Dictionary = {}


func _ready() -> void:
	visible = false
	rebuild()


func set_active(enabled: bool) -> void:
	active = enabled
	visible = enabled
	if terrain != null and terrain.has_method("set_xray_mode"):
		terrain.set_xray_mode(enabled)
	if enabled:
		rebuild()


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_trains.clear()
	_train_mmi = null
	_metro_line = {}

	if roads == null:
		return
	var profiles: Array[Dictionary] = roads.get_profiles()
	if profiles.is_empty():
		return

	var water_xfs: Array[Transform3D] = []
	var sewer_xfs: Array[Transform3D] = []
	var power_xfs: Array[Transform3D] = []
	var tunnel_xfs: Array[Transform3D] = []
	var rail_xfs: Array[Transform3D] = []
	var node_xfs: Array[Transform3D] = []

	var longest_len := 0.0
	for p in profiles:
		var a: Vector3 = p["from"]
		var b: Vector3 = p["to"]
		var y0: float = float(p["y0"])
		var y1: float = float(p["y1"])
		var seg := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length: float = seg.length()
		if length < 0.5:
			continue
		var fwd: Vector3 = seg / length
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var yaw: float = atan2(fwd.x, fwd.z)
		var mid := Vector3((a.x + b.x) * 0.5, (y0 + y1) * 0.5, (a.z + b.z) * 0.5)
		var slope_pitch: float = -atan2(y1 - y0, length)
		var basis_len := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope_pitch)

		water_xfs.append(Transform3D(basis_len.scaled(Vector3(0.45, 0.45, length)), mid + right * -1.8 + Vector3.UP * -1.6))
		sewer_xfs.append(Transform3D(basis_len.scaled(Vector3(0.58, 0.58, length)), mid + right * 1.8 + Vector3.UP * -2.2))
		power_xfs.append(Transform3D(basis_len.scaled(Vector3(0.28, 0.28, length)), mid + Vector3.UP * -1.1))

		if length > longest_len:
			longest_len = length
			_metro_line = {"a": a, "b": b, "y0": y0 - 4.4, "y1": y1 - 4.4, "length": length, "fwd": fwd, "yaw": yaw}

	# Túnel de metrô sob a avenida mais longa
	if not _metro_line.is_empty():
		var ma: Vector3 = _metro_line["a"]
		var mb: Vector3 = _metro_line["b"]
		var ml: float = float(_metro_line["length"])
		var mmid := Vector3((ma.x + mb.x) * 0.5, (float(_metro_line["y0"]) + float(_metro_line["y1"])) * 0.5, (ma.z + mb.z) * 0.5)
		var mb_basis := Basis(Vector3.UP, float(_metro_line["yaw"]))
		var m_right := mb_basis * Vector3.RIGHT
		tunnel_xfs.append(Transform3D(mb_basis.scaled(Vector3(4.6, 2.6, ml)), mmid))
		rail_xfs.append(Transform3D(mb_basis.scaled(Vector3(0.22, 0.14, ml)), mmid + m_right * -0.9 + Vector3.UP * -1.05))
		rail_xfs.append(Transform3D(mb_basis.scaled(Vector3(0.22, 0.14, ml)), mmid + m_right * 0.9 + Vector3.UP * -1.05))

	# Caixas de inspeção nos cruzamentos
	for j in roads.get_junctions():
		var pt: Vector2 = j["point"]
		var g: float = float(j["grade"])
		node_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.2, 1.8, 2.2)), Vector3(pt.x, g - 1.8, pt.y)))

	# Ramais de ligação dos lotes até a via mais próxima
	if buildings != null:
		for lot in buildings.get_lots():
			var c: Vector2 = lot["center"]
			var ly: float = float(lot.get("level", 0.0))
			var best := Vector2.ZERO
			var best_d := INF
			var best_y := ly
			for p in profiles:
				var a2 := Vector2(p["from"].x, p["from"].z)
				var d2 := Vector2(p["to"].x, p["to"].z) - a2
				var l2: float = d2.length_squared()
				if l2 < 0.01:
					continue
				var t: float = clampf((c - a2).dot(d2) / l2, 0.0, 1.0)
				var proj := a2 + d2 * t
				var dist: float = c.distance_to(proj)
				if dist < best_d:
					best_d = dist
					best = proj
					best_y = lerpf(float(p["y0"]), float(p["y1"]), t)
			if best_d < 36.0 and best_d > 0.5:
				var start_p := Vector3(c.x, ly - 1.6, c.y)
				var end_p := Vector3(best.x, best_y - 1.6, best.y)
				var mid_p := (start_p + end_p) * 0.5
				var dir_p := (end_p - start_p)
				var yaw_p: float = atan2(dir_p.x, dir_p.z)
				water_xfs.append(Transform3D(Basis(Vector3.UP, yaw_p).scaled(Vector3(0.22, 0.22, dir_p.length())), mid_p))
				node_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.55, 1.8, 0.55)), Vector3(c.x, ly - 0.85, c.y)))

	var box := BoxMesh.new(); box.size = Vector3.ONE
	_spawn("WaterPipes", box, _glow_mat(Color("#2da8ff"), 0.92), water_xfs)
	_spawn("SewerPipes", box, _glow_mat(Color("#60c96e"), 0.90), sewer_xfs)
	_spawn("PowerConduits", box, _glow_mat(Color("#f7c143"), 0.95), power_xfs)
	_spawn("UtilityNodes", box, _glow_mat(Color("#d8e6f2"), 0.85), node_xfs)
	_spawn("MetroRails", box, _glow_mat(Color("#7cf5ff"), 0.95), rail_xfs)
	_spawn("MetroTunnel", box, _tunnel_mat(), tunnel_xfs)

	if not _metro_line.is_empty():
		_trains = [
			{"t": 0.15, "dir": 1.0, "speed": 18.0},
			{"t": 0.82, "dir": -1.0, "speed": 18.0},
		]
		var train_mesh := BoxMesh.new(); train_mesh.size = Vector3(1.9, 1.5, 10.5)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = train_mesh
		mm.instance_count = _trains.size()
		_train_mmi = MultiMeshInstance3D.new()
		_train_mmi.name = "MetroTrains"
		_train_mmi.multimesh = mm
		_train_mmi.material_override = _glow_mat(Color("#ff6b4a"), 1.0)
		add_child(_train_mmi)
		_update_trains()


func _process(delta: float) -> void:
	if not active or _train_mmi == null or _metro_line.is_empty():
		return
	var ml: float = maxf(float(_metro_line["length"]), 1.0)
	for tr in _trains:
		var nt: float = float(tr["t"]) + (float(tr["speed"]) * delta / ml) * float(tr["dir"])
		if nt > 0.96:
			tr["dir"] = -1.0
			nt = 0.96
		elif nt < 0.04:
			tr["dir"] = 1.0
			nt = 0.04
		tr["t"] = nt
	_update_trains()


func _update_trains() -> void:
	var a: Vector3 = _metro_line["a"]
	var b: Vector3 = _metro_line["b"]
	var y0: float = float(_metro_line["y0"])
	var y1: float = float(_metro_line["y1"])
	var yaw: float = float(_metro_line["yaw"])
	var m_right := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	for i in range(_trains.size()):
		var tr: Dictionary = _trains[i]
		var t: float = float(tr["t"])
		var side: float = -0.9 if float(tr["dir"]) > 0.0 else 0.9
		var pos := Vector3(lerpf(a.x, b.x, t), lerpf(y0, y1, t) - 0.15, lerpf(a.z, b.z, t)) + m_right * side
		_train_mmi.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), pos))


func _glow_mat(col: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _tunnel_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.22, 0.30, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _spawn(label: String, mesh: Mesh, mat: Material, xfs: Array[Transform3D]) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)