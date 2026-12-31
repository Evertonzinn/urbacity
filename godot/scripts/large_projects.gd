extends Node3D
## Grandes empreendimentos. O primeiro é um aeroporto regional, não um lote comum.
signal state_changed

const LENGTH := 600.0
const WIDTH := 160.0
const GRADING_MARGIN := 35.0
const AIRPORT_COST := 900000
const AIRPORT_MATERIALS := 90
const AIRPORT_GOODS := {"concrete": 18, "steel": 8}
const AIRPORT_BUILD_SECONDS := 90.0
const CARGO_COST := 280000
const CARGO_MATERIALS := 35
const CARGO_GOODS := {"concrete": 12, "steel": 6}
const CARGO_BUILD_SECONDS := 55.0

var terrain
var roads
var houses
var utility_network
var sim

var _airport: Dictionary = {}
var _supply_status := {"power": false, "water": false}
var _visual_root: Node3D
var _materials: Dictionary = {}

func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "AirfieldVisual"
	add_child(_visual_root)


func has_airport() -> bool:
	return not _airport.is_empty()


func road_conflicts(start: Vector3, finish: Vector3) -> bool:
	if not has_airport():
		return false
	var c: Vector2 = _airport["center"]
	var a := Vector2(start.x, start.z)
	var b := Vector2(finish.x, finish.z)
	var samples: int = maxi(1, int(ceilf(a.distance_to(b) / 12.0)))
	for i in range(samples + 1):
		var pos: Vector2 = a.lerp(b, float(i) / float(samples))
		if absf(pos.x - c.x) <= LENGTH * 0.5 + 12.0 and absf(pos.y - c.y) <= WIDTH * 0.5 + 12.0:
			return true
	return false


func is_airport_building() -> bool:
	return has_airport() and String(_airport.get("state", "")) == "building"


func has_ongoing_work() -> bool:
	return is_airport_building() or (has_airport() and String(_airport.get("cargo_state", "")) == "building")


func get_anchor() -> Vector2:
	return _airport.get("center", Vector2.ZERO)


func contains(point: Vector2) -> bool:
	if not has_airport():
		return false
	var c: Vector2 = _airport["center"]
	return absf(point.x - c.x) <= LENGTH * 0.5 and absf(point.y - c.y) <= WIDTH * 0.5


func conflicts_lot(point: Vector2) -> bool:
	if not has_airport():
		return false
	var c: Vector2 = _airport["center"]
	return absf(point.x - c.x) <= LENGTH * 0.5 + 7.0 and absf(point.y - c.y) <= WIDTH * 0.5 + 7.0


static func _distance_to_segment(point: Vector2, profile: Dictionary) -> float:
	var a := Vector2(float(profile["from"].x), float(profile["from"].z))
	var b := Vector2(float(profile["to"].x), float(profile["to"].z))
	var v := b - a
	var d: float = v.length_squared()
	if d <= 0.001:
		return point.distance_to(a)
	return point.distance_to(a + v * clampf((point - a).dot(v) / d, 0.0, 1.0))


func _road_connected() -> bool:
	if not has_airport() or roads == null:
		return false
	var c: Vector2 = _airport["center"]
	var entrance := c + Vector2(0.0, WIDTH * 0.5 + 32.0)
	for p in roads.get_profiles():
		if _distance_to_segment(entrance, p) <= 90.0:
			return true
	return false


func _network_connected(kind: String) -> bool:
	if not has_airport() or utility_network == null:
		return false
	var c: Vector2 = _airport["center"]
	var terminal := c + Vector2(-135.0, 74.0)
	return utility_network.nearest_installed_distance(kind, terminal) <= 85.0


func set_supply_status(status: Dictionary) -> void:
	_supply_status["power"] = bool(status.get("power", false))
	_supply_status["water"] = bool(status.get("water", false))


func is_operational() -> bool:
	return has_airport() and String(_airport.get("state", "")) == "operational" and _road_connected() and _network_connected("power") and _network_connected("water") and bool(_supply_status["power"]) and bool(_supply_status["water"])


func is_cargo_operational() -> bool:
	return is_operational() and String(_airport.get("cargo_state", "")) == "operational"


func utility_demand() -> Dictionary:
	if not has_airport() or String(_airport.get("state", "")) != "operational":
		return {}
	var center: Vector2 = _airport["center"]
	var cargo := String(_airport.get("cargo_state", "")) == "operational"
	return {"center": center + Vector2(-135.0, 74.0),
		"power": 52.0 + (28.0 if cargo else 0.0),
		"water": 34.0 + (16.0 if cargo else 0.0),
		"sewer": 34.0 + (16.0 if cargo else 0.0)}


func stats() -> Dictionary:
	var complete: bool = has_airport() and String(_airport.get("state", "")) == "operational"
	var cargo_complete: bool = complete and String(_airport.get("cargo_state", "")) == "operational"
	var active := is_operational()
	return {
		"airport_count": 1 if complete else 0,
		"airport_building": is_airport_building(),
		"airport_access": _road_connected() if has_airport() else false,
		"airport_operational": active,
		"cargo_operational": active and cargo_complete,
		"jobs": (140 if active else 0) + (70 if active and cargo_complete else 0),
		"income": (48000 if active else 0) + (36000 if active and cargo_complete else 0),
		"upkeep": (23000 if complete else 0) + (12000 if cargo_complete else 0),
		"passengers": 270 if active else 0,
		"cargo_tons": 95 if active and cargo_complete else 0
	}


func validate_site(center: Vector2, check_resources: bool = true) -> Dictionary:
	if has_airport():
		return {"ok": false, "reason": "Já existe um aeroporto regional no município."}
	if terrain == null or sim == null or roads == null or houses == null:
		return {"ok": false, "reason": "Infraestrutura do aeroporto não inicializada."}
	if sim.get_city_level() < 7:
		return {"ok": false, "reason": "Aeroporto regional requer nível urbano 7."}
	var hx: float = LENGTH * 0.5
	var hz: float = WIDTH * 0.5
	if not terrain.is_in_bounds(center.x - hx - GRADING_MARGIN, center.y - hz - GRADING_MARGIN) or not terrain.is_in_bounds(center.x + hx + GRADING_MARGIN, center.y + hz + GRADING_MARGIN):
		return {"ok": false, "reason": "A pista não cabe nos limites do mapa."}
	var low := INF
	var high := -INF
	var total := 0.0
	var sampled := 0
	for ix in range(-6, 7):
		for iz in range(-2, 3):
			var pos := center + Vector2(float(ix) * 50.0, float(iz) * 40.0)
			if not terrain.is_world_owned(pos.x, pos.y):
				return {"ok": false, "reason": "Compre todos os setores sob os 600 × 160 m do projeto."}
			var height: float = terrain._natural_height_at(pos.x, pos.y)
			low = minf(low, height)
			high = maxf(high, height)
			total += height
			sampled += 1
	if low <= terrain.get_water_level() - 0.6 or total / float(sampled) <= terrain.get_water_level() + 3.0:
		return {"ok": false, "reason": "O terreno contém água ou áreas alagadas."}
	if high - low > 35.0:
		return {"ok": false, "reason": "Declividade excessiva para terraplenagem (máximo 35 m de desnível)."}
	for lot in houses.get_lots():
		var loc: Vector2 = lot["center"]
		if absf(loc.x - center.x) < hx + 14.0 and absf(loc.y - center.y) < hz + 14.0:
			return {"ok": false, "reason": "Remova os edifícios que ocupam o terreno reservado."}
	for road in roads.get_profiles():
		var start := Vector2(float(road["from"].x), float(road["from"].z))
		var end := Vector2(float(road["to"].x), float(road["to"].z))
		var n: int = maxi(1, int(ceilf(start.distance_to(end) / 15.0)))
		for i in range(n + 1):
			var q: Vector2 = start.lerp(end, float(i) / float(n))
			if absf(q.x - center.x) < hx + GRADING_MARGIN and absf(q.y - center.y) < hz + GRADING_MARGIN:
				return {"ok": false, "reason": "Existe uma via atravessando a futura pista."}
	if check_resources:
		if not sim.can_afford(AIRPORT_COST):
			return {"ok": false, "reason": "A obra exige R$ 900 mil em caixa."}
		if not sim.can_afford_materials(AIRPORT_MATERIALS) or not sim.can_afford_goods(AIRPORT_GOODS):
			return {"ok": false, "reason": "Necessários 90t de materiais, 18 concreto e 8 aço."}
	return {"ok": true, "height": total / float(sampled), "reason": ""}


func begin_airport(center: Vector2) -> Dictionary:
	var check: Dictionary = validate_site(center)
	if not bool(check["ok"]):
		return check
	if not sim.spend(AIRPORT_COST):
		return {"ok": false, "reason": "Saldo insuficiente."}
	sim.spend_materials(AIRPORT_MATERIALS)
	sim.spend_goods(AIRPORT_GOODS)
	_airport = {
		"center": center, "height": float(check["height"]),
		"state": "building", "elapsed": 0.0,
		"cargo_state": "locked", "cargo_elapsed": 0.0
	}
	terrain.set_airfield_pads(get_terrain_pads())
	_rebuild_visuals()
	state_changed.emit()
	return {"ok": true, "reason": "Obra do aeroporto regional iniciada (90 segundos de tempo simulado)."}


func demolish_airport() -> Dictionary:
	if not has_airport():
		return {"ok": false, "reason": "Não existe aeroporto para demolir."}
	var refund: int = int(float(AIRPORT_COST) * (0.40 if is_airport_building() else 0.15))
	var cargo_state: String = String(_airport.get("cargo_state", "locked"))
	if cargo_state == "building":
		refund += int(float(CARGO_COST) * 0.40)
	elif cargo_state == "operational":
		refund += int(float(CARGO_COST) * 0.10)
	_airport.clear()
	_supply_status = {"power": false, "water": false}
	terrain.set_airfield_pads([])
	_rebuild_visuals()
	if sim != null:
		sim.refund(refund)
	state_changed.emit()
	return {"ok": true, "reason": "Área aeroportuária removida.", "refund": refund}


func begin_cargo() -> Dictionary:
	if not has_airport() or String(_airport.get("state", "")) != "operational":
		return {"ok": false, "reason": "Conclua a pista e o terminal de passageiros primeiro."}
	if String(_airport.get("cargo_state", "")) != "locked":
		return {"ok": false, "reason": "Terminal de cargas já contratado ou concluído."}
	if sim == null or sim.get_city_level() < 8:
		return {"ok": false, "reason": "Terminal de cargas requer nível urbano 8."}
	if not sim.can_afford(CARGO_COST) or not sim.can_afford_materials(CARGO_MATERIALS) or not sim.can_afford_goods(CARGO_GOODS):
		return {"ok": false, "reason": "Cargas: R$ 280 mil, 35t de materiais, 12 concreto e 6 aço."}
	if not sim.spend(CARGO_COST):
		return {"ok": false, "reason": "Saldo insuficiente."}
	sim.spend_materials(CARGO_MATERIALS)
	sim.spend_goods(CARGO_GOODS)
	_airport["cargo_state"] = "building"
	_airport["cargo_elapsed"] = 0.0
	_rebuild_visuals()
	state_changed.emit()
	return {"ok": true, "reason": "Terminal de cargas em construção (55 segundos simulados)."}


func advance(sim_delta: float) -> bool:
	if not has_airport() or sim_delta <= 0.0:
		return false
	var changed := false
	if String(_airport["state"]) == "building":
		_airport["elapsed"] = minf(AIRPORT_BUILD_SECONDS, float(_airport["elapsed"]) + sim_delta)
		if float(_airport["elapsed"]) >= AIRPORT_BUILD_SECONDS:
			_airport["state"] = "operational"
			changed = true
	if String(_airport["cargo_state"]) == "building":
		_airport["cargo_elapsed"] = minf(CARGO_BUILD_SECONDS, float(_airport["cargo_elapsed"]) + sim_delta)
		if float(_airport["cargo_elapsed"]) >= CARGO_BUILD_SECONDS:
			_airport["cargo_state"] = "operational"
			changed = true
	if changed:
		_rebuild_visuals()
		state_changed.emit()
	return changed


func get_description() -> String:
	if not has_airport():
		return "Nenhum aeroporto construído."
	var detail: String = "Pista e terminal: %s" % String(_airport["state"])
	if String(_airport["state"]) == "building":
		detail += " (%.0f%%)" % (float(_airport["elapsed"]) / AIRPORT_BUILD_SECONDS * 100.0)
	detail += "\nTerminal de cargas: %s" % String(_airport["cargo_state"])
	if String(_airport["cargo_state"]) == "building":
		detail += " (%.0f%%)" % (float(_airport["cargo_elapsed"]) / CARGO_BUILD_SECONDS * 100.0)
	detail += "\nRodovias: %s • Energia: %s • Água: %s" % [
		"próximas" if _road_connected() else "sem acesso",
		"atendida" if bool(_supply_status["power"]) else "sem oferta",
		"atendida" if bool(_supply_status["water"]) else "sem oferta"]
	var live: Dictionary = stats()
	detail += "\nReceita: R$ %d/mês • Manutenção: R$ %d/mês" % [int(live["income"]), int(live["upkeep"])]
	return detail


func get_terrain_pads() -> Array[Dictionary]:
	if not has_airport():
		return []
	return [{
		"center": _airport["center"], "height": float(_airport["height"]),
		"length": LENGTH, "width": WIDTH
	}]


func get_save_state() -> Dictionary:
	if not has_airport():
		return {}
	var c: Vector2 = _airport["center"]
	return {
		"x": c.x, "z": c.y, "height": float(_airport["height"]),
		"state": String(_airport["state"]), "elapsed": float(_airport["elapsed"]),
		"cargo_state": String(_airport["cargo_state"]),
		"cargo_elapsed": float(_airport["cargo_elapsed"])
	}


func load_state(data: Dictionary) -> void:
	_airport.clear()
	_supply_status = {"power": false, "water": false}
	if data.has("x") and data.has("z") and data.has("height"):
		var x: float = float(data["x"])
		var z: float = float(data["z"])
		var height: float = float(data["height"])
		var c := Vector2(x, z)
		# Validar limite, mantendo saves antigos sem o campo opcional.
		if not is_nan(x) and not is_inf(x) and not is_nan(z) and not is_inf(z) and not is_nan(height) and not is_inf(height) and terrain != null:
			if terrain.is_in_bounds(x - LENGTH * 0.5 - GRADING_MARGIN, z - WIDTH * 0.5 - GRADING_MARGIN) and terrain.is_in_bounds(x + LENGTH * 0.5 + GRADING_MARGIN, z + WIDTH * 0.5 + GRADING_MARGIN):
				_airport = {
					"center": c, "height": height,
					"state": "operational" if String(data.get("state", "")) == "operational" else "building",
					"elapsed": clampf(float(data.get("elapsed", 0.0)), 0.0, AIRPORT_BUILD_SECONDS),
					"cargo_state": String(data.get("cargo_state", "locked")) if String(data.get("cargo_state", "")) in ["locked", "building", "operational"] else "locked",
					"cargo_elapsed": clampf(float(data.get("cargo_elapsed", 0.0)), 0.0, CARGO_BUILD_SECONDS)
				}
	terrain.set_airfield_pads(get_terrain_pads())
	_rebuild_visuals()
	state_changed.emit()


func _mat(color: Color, emissive: bool = false) -> StandardMaterial3D:
	var key := color.to_html() + str(emissive)
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.84
	if emissive:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.55
	_materials[key] = m
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, name: String, glow: bool = false) -> void:
	var item := MeshInstance3D.new()
	item.name = name
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.position = pos
	item.material_override = _mat(col, glow)
	if size.y <= 0.5:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)


func _batch_boxes(parent: Node3D, size: Vector3, positions: Array[Vector3],
		color: Color, label: String, glow: bool = false) -> void:
	if positions.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	for i in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
	var container := MultiMeshInstance3D.new()
	container.name = label
	container.multimesh = mm
	container.material_override = _mat(color, glow)
	container.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(container)


func _rebuild_visuals() -> void:
	if _visual_root == null:
		return
	for child in _visual_root.get_children():
		_visual_root.remove_child(child)
		child.queue_free()
	if not has_airport():
		return
	var center: Vector2 = _airport["center"]
	_visual_root.position = Vector3(center.x, float(_airport["height"]) + 0.10, center.y)
	# O solo sob o aeroporto é nivelado exclusivamente no footprint.
	_box(_visual_root, Vector3(LENGTH, 0.30, WIDTH), Vector3(0.0, 0.14, 0.0),
		Color("#57676a"), "PlataformaAeroportuaria")
	_box(_visual_root, Vector3(552.0, 0.18, 29.0), Vector3(0.0, 0.36, -27.0),
		Color("#242a30"), "PistaPouso")
	var center_marks: Array[Vector3] = []
	var threshold_marks: Array[Vector3] = []
	for i in range(-13, 14):
		center_marks.append(Vector3(float(i) * 19.5, 0.48, -27.0))
	for i in [-1, 1]:
		var x: float = float(i) * 262.0
		for j in range(5):
			threshold_marks.append(Vector3(x, 0.48, -36.0 + j * 4.5))
	_batch_boxes(_visual_root, Vector3(9.0, 0.055, 0.46),
			center_marks, Color("#f5f3e7"), "EixoPistaMultiMesh")
	_batch_boxes(_visual_root, Vector3(3.8, 0.06, 1.25),
			threshold_marks, Color("#faf9ea"), "CabeceirasMultiMesh")
	_box(_visual_root, Vector3(476.0, 0.16, 10.5), Vector3(0.0, 0.40, 10.0),
		Color("#42494f"), "Taxiway")
	for x in [-205.0, 205.0]:
		_box(_visual_root, Vector3(11.5, 0.18, 40.0),
			Vector3(x, 0.43, -9.0), Color("#42494f"), "AcessoTaxiway_%d" % int(x))
	var lights: Array[Vector3] = []
	for i in range(-18, 19):
		var x: float = float(i) * 15.0
		for z in [-44.5, -9.5]:
			lights.append(Vector3(x, 0.60, z))
	_batch_boxes(_visual_root, Vector3(0.55, 0.23, 0.55),
			lights, Color("#f2dd99"), "BalizamentoMultiMesh", true)
	# Terminal, estacionamento e pátio são construídos ao concluir a obra.
	if String(_airport["state"]) == "operational":
		_box(_visual_root, Vector3(210.0, 0.18, 42.0),
			Vector3(-65.0, 0.40, 38.0), Color("#777d7e"), "PatioAeronaves")
		_box(_visual_root, Vector3(78.0, 7.8, 29.0),
			Vector3(-130.0, 4.35, 61.0), Color("#d2dadd"), "TerminalPassageiros")
		_box(_visual_root, Vector3(80.0, 0.65, 32.0),
			Vector3(-130.0, 8.55, 61.0), Color("#347788"), "CoberturaTerminal")
		for i in range(8):
			_box(_visual_root, Vector3(4.5, 3.5, 0.25),
				Vector3(-165.0 + float(i) * 10.0, 3.7, 76.0),
				Color("#4b9eae"), "FachadaTerminal_%d" % i)
		_box(_visual_root, Vector3(45.0, 0.20, 15.0),
			Vector3(-130.0, 0.48, 94.0), Color("#40494d"), "EntradaTerminal")
		_box(_visual_root, Vector3(4.5, 14.0, 5.0),
			Vector3(-80.0, 7.35, 60.0), Color("#c5d1ce"), "TorreControle")
		_box(_visual_root, Vector3(7.0, 3.2, 7.0),
			Vector3(-80.0, 15.4, 60.0), Color("#508b9d"), "SalaControle")
	if String(_airport["cargo_state"]) == "operational":
		_box(_visual_root, Vector3(100.0, 0.2, 43.0),
			Vector3(146.0, 0.45, 46.0), Color("#6c7880"), "PatioCargas")
		_box(_visual_root, Vector3(65.0, 6.7, 31.0),
			Vector3(157.0, 3.8, 66.0), Color("#718c9a"), "TerminalCargas")
		_box(_visual_root, Vector3(68.0, 0.55, 33.0),
			Vector3(157.0, 7.5, 66.0), Color("#c2c5b9"), "TelhadoCargas")
		for i in range(4):
			_box(_visual_root, Vector3(9.0, 3.0, 0.3),
				Vector3(135.0 + float(i) * 15.0, 2.5, 81.6),
				Color("#d8e3e2"), "DocasCargas_%d" % i)
