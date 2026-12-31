extends Node
## Rede construível por segmento de via; IDs geométricos estáveis para Save v2.
## As conexões são cruzamentos/terminações coplanares. Sem cargas por frame.
const TYPES := ["power", "water", "sewer"]
const CONNECTION_TOLERANCE := 2.0
const SERVICE_RADIUS := 45.0
const COST_PER_METER := {"power": 35.0, "water": 30.0, "sewer": 25.0}
const MIN_COST := 900
# Trechos originais recebem infraestrutura municipal herdada.
# Ruas novas nunca recebem tubulacoes gratuitas ao carregar um save antigo.
const STARTER_KEYS := ["-66,0|75,0", "-12,-78|-12,76", "45,-54|45,51"]

var roads
var _installed: Dictionary = {"power": {}, "water": {}, "sewer": {}}


static func _xy(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func road_key(profile: Dictionary) -> String:
	var a: Vector3 = profile["from"]
	var b: Vector3 = profile["to"]
	var p := "%d,%d" % [roundi(a.x), roundi(a.z)]
	var q := "%d,%d" % [roundi(b.x), roundi(b.z)]
	return p + "|" + q if p < q else q + "|" + p


static func _distance_to_segment(point: Vector2, profile: Dictionary) -> float:
	var a: Vector2 = _xy(profile["from"])
	var b: Vector2 = _xy(profile["to"])
	var ab: Vector2 = b - a
	var den: float = ab.length_squared()
	if den < 0.01:
		return INF
	var t: float = clampf((point - a).dot(ab) / den, 0.0, 1.0)
	return point.distance_to(a + ab * t)


static func _touch(a: Dictionary, b: Dictionary) -> bool:
	# Detecta cruzamentos em 2D e encontros ponta/segmento.
	var p: Vector2 = _xy(a["from"])
	var r: Vector2 = _xy(a["to"]) - p
	var q: Vector2 = _xy(b["from"])
	var s: Vector2 = _xy(b["to"]) - q
	var denom: float = r.cross(s)
	if absf(denom) > 0.0001:
		var t: float = (q - p).cross(s) / denom
		var u: float = (q - p).cross(r) / denom
		if t >= -0.001 and t <= 1.001 and u >= -0.001 and u <= 1.001:
			return true
	return _distance_to_segment(p, b) <= CONNECTION_TOLERANCE or _distance_to_segment(p + r, b) <= CONNECTION_TOLERANCE or _distance_to_segment(q, a) <= CONNECTION_TOLERANCE or _distance_to_segment(q + s, a) <= CONNECTION_TOLERANCE


func seed_initial() -> void:
	if roads == null:
		return
	var profiles: Array[Dictionary] = roads.get_profiles()
	for profile in profiles:
		var key: String = road_key(profile)
		if STARTER_KEYS.has(key):
			for kind in TYPES:
				_installed[kind][key] = true


func load_state(saved: Dictionary) -> void:
	for kind in TYPES:
		_installed[kind].clear()
	if saved.is_empty():
		# Compatibilidade de saves legados sem dados de tubulacoes.
		seed_initial()
		return
	for kind in TYPES:
		var items = saved.get(kind, [])
		if not (items is Array):
			continue
		for item in items:
			if item is String:
				_installed[kind][item] = true
	sync_roads()


func save_state() -> Dictionary:
	var result := {}
	for kind in TYPES:
		var keys: Array = _installed[kind].keys()
		keys.sort()
		result[kind] = keys
	return result


func sync_roads() -> void:
	if roads == null:
		return
	var valid := {}
	for p in roads.get_profiles():
		valid[road_key(p)] = true
	for kind in TYPES:
		for key in _installed[kind].keys():
			if not valid.has(key):
				_installed[kind].erase(key)


func nearest_installed_distance(kind: String, pos: Vector2) -> float:
	var closest := INF
	for profile in installed_profiles(kind):
		closest = minf(closest, _distance_to_segment(pos, profile))
	return closest


func is_installed(kind: String, profile: Dictionary) -> bool:
	return _installed.has(kind) and _installed[kind].has(road_key(profile))


func segment_cost(kind: String, profile: Dictionary) -> int:
	if not COST_PER_METER.has(kind):
		return 0
	var length: float = _xy(profile["from"]).distance_to(_xy(profile["to"]))
	return maxi(MIN_COST, int(ceil(length * float(COST_PER_METER[kind]))))


func install(kind: String, index: int) -> Dictionary:
	if not TYPES.has(kind) or roads == null:
		return {"ok": false, "reason": "Rede inválida."}
	var profiles: Array[Dictionary] = roads.get_profiles()
	if index < 0 or index >= profiles.size():
		return {"ok": false, "reason": "Escolha uma via existente."}
	var profile: Dictionary = profiles[index]
	var key: String = road_key(profile)
	if _installed[kind].has(key):
		return {"ok": false, "reason": "Esta rede já está instalada no trecho."}
	_installed[kind][key] = true
	return {"ok": true, "cost": segment_cost(kind, profile)}


func installed_profiles(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if roads == null or not TYPES.has(kind):
		return out
	for profile in roads.get_profiles():
		if is_installed(kind, profile):
			out.append(profile)
	return out


func _components(kind: String) -> Dictionary:
	var profiles: Array[Dictionary] = installed_profiles(kind)
	var ids: Array[int] = []
	ids.resize(profiles.size())
	ids.fill(-1)
	var group_count := 0
	for i in range(profiles.size()):
		if ids[i] >= 0:
			continue
		ids[i] = group_count
		var queue: Array[int] = [i]
		var cursor := 0
		while cursor < queue.size():
			var node: int = queue[cursor]
			cursor += 1
			for j in range(profiles.size()):
				if ids[j] < 0 and _touch(profiles[node], profiles[j]):
					ids[j] = group_count
					queue.append(j)
		group_count += 1
	return {"profiles": profiles, "ids": ids, "count": group_count}


static func _nearest_component(pos: Vector2, network: Dictionary, radius: float = SERVICE_RADIUS) -> int:
	var profiles: Array[Dictionary] = network["profiles"]
	var ids: Array[int] = network["ids"]
	var distance := radius
	var group := -1
	for i in range(profiles.size()):
		var d: float = _distance_to_segment(pos, profiles[i])
		if d < distance:
			distance = d
			group = ids[i]
	return group


static func _starter_component(network: Dictionary) -> int:
	var profiles: Array[Dictionary] = network["profiles"]
	var ids: Array[int] = network["ids"]
	for i in range(profiles.size()):
		if STARTER_KEYS.has(road_key(profiles[i])):
			return ids[i]
	return -1


func evaluate(lots: Array[Dictionary], contract_power: int, contract_water: int,
		contract_sewer: int, power_output: int, water_output: int, sewer_output: int,
		additional_demand: Dictionary = {}) -> Dictionary:
	var network_power := _components("power")
	var network_water := _components("water")
	var network_sewer := _components("sewer")
	var per_kind := {"power": network_power, "water": network_water, "sewer": network_sewer}
	var capacity := {"power": {}, "water": {}, "sewer": {}}
	var consumption := {"power": {}, "water": {}, "sewer": {}}
	var served := {"power": 0.0, "water": 0.0, "sewer": 0.0}
	var total := {"power": 0.0, "water": 0.0, "sewer": 0.0}
	var source_count := {"power": 0, "water": 0, "sewer": 0}
	var contracted := {"power": true, "water": true, "sewer": true}
	var external_groups := {"power": -1, "water": -1, "sewer": -1}
	var external_supplied := {"power": false, "water": false, "sewer": false}

	for kind in TYPES:
		var graph: Dictionary = per_kind[kind]
		for component in range(int(graph["count"])):
			capacity[kind][component] = 0.0
			consumption[kind][component] = 0.0

	for lot in lots:
		var tier: int = int(lot.get("operational_tier", lot.get("tier", 1)))
		if tier <= 0:
			continue
		var zone: String = String(lot.get("zone", "residential"))
		var pos: Vector2 = lot["center"]
		if zone in ["power_plant", "water_plant", "sewage_plant"]:
			var source_kind := "power" if zone == "power_plant" else "water" if zone == "water_plant" else "sewer"
			var source_group: int = _nearest_component(pos, per_kind[source_kind])
			if source_group >= 0:
				var value: float = float(power_output if source_kind == "power" else water_output if source_kind == "water" else sewer_output) * float(tier)
				capacity[source_kind][source_group] += value
				source_count[source_kind] += 1
		# A demanda total e calculada no simulador; aqui registramos cada
		# predio para identificar cobertura por conexao e capacidade efetiva.
		var demand := {"power": 0.0, "water": 0.0, "sewer": 0.0}
		match zone:
			"power_plant": demand = {"power": 0.0, "water": 24.0 * tier, "sewer": 24.0 * tier}
			"water_plant": demand = {"power": 20.0 * tier, "water": 0.0, "sewer": 0.0}
			"sewage_plant": demand = {"power": 12.0 * tier, "water": 6.0 * tier, "sewer": 0.0}
			"residential": demand = {"power": 14.0 * tier, "water": 16.0 * tier, "sewer": 16.0 * tier}
			"commercial": demand = {"power": 22.0 * tier, "water": 14.0 * tier, "sewer": 14.0 * tier}
			"industrial": demand = {"power": 10.0 * tier, "water": 10.0 * tier, "sewer": 10.0 * tier}
			"factory": demand = {"power": 28.0 * tier, "water": 20.0 * tier, "sewer": 20.0 * tier}
			"sawmill": demand = {"power": 12.0 * tier, "water": 6.0 * tier, "sewer": 6.0 * tier}
			"concrete_plant": demand = {"power": 24.0 * tier, "water": 18.0 * tier, "sewer": 18.0 * tier}
			"steelworks": demand = {"power": 36.0 * tier, "water": 25.0 * tier, "sewer": 25.0 * tier}
			"materials_depot": demand = {"power": 10.0 * tier, "water": 8.0 * tier, "sewer": 8.0 * tier}
			"telecom_5g": demand = {"power": 18.0 * tier, "water": 0.0, "sewer": 0.0}
			"bus_stop": demand = {"power": 4.0 * tier, "water": 0.0, "sewer": 0.0}
			"police": demand = {"power": 16.0 * tier, "water": 10.0 * tier, "sewer": 10.0 * tier}
			"fire_station": demand = {"power": 14.0 * tier, "water": 22.0 * tier, "sewer": 22.0 * tier}
			"school": demand = {"power": 18.0 * tier, "water": 18.0 * tier, "sewer": 18.0 * tier}
			"health_center": demand = {"power": 26.0 * tier, "water": 32.0 * tier, "sewer": 32.0 * tier}
			"city_hall": demand = {"power": 22.0 * tier, "water": 16.0 * tier, "sewer": 16.0 * tier}
			"park": demand = {"power": 0.0, "water": 8.0 * tier, "sewer": 8.0 * tier}
		for kind in TYPES:
			var amount: float = float(demand[kind])
			if amount <= 0.0:
				continue
			total[kind] += amount
			var group: int = _nearest_component(pos, per_kind[kind])
			if group >= 0:
				consumption[kind][group] += amount

	# Grandes empreendimentos também consomem recursos reais das malhas.
	if not additional_demand.is_empty():
		var external_center: Vector2 = additional_demand.get("center", Vector2.ZERO)
		for kind in TYPES:
			var extra: float = maxf(0.0, float(additional_demand.get(kind, 0.0)))
			if extra <= 0.0:
				continue
			total[kind] += extra
			var external_group: int = _nearest_component(external_center, per_kind[kind], 85.0)
			external_groups[kind] = external_group
			if external_group >= 0:
				consumption[kind][external_group] += extra

	for kind in TYPES:
		var net: Dictionary = per_kind[kind]
		var start_group: int = _starter_component(net)
		# Fonte local cancela somente a concessao da malha inicial.
		contracted[kind] = start_group < 0 or float(capacity[kind].get(start_group, 0.0)) <= 0.0
		if start_group >= 0 and bool(contracted[kind]):
			capacity[kind][start_group] += float(contract_power if kind == "power" else contract_water if kind == "water" else contract_sewer)
		for component in range(int(net["count"])):
			served[kind] += minf(float(capacity[kind][component]), float(consumption[kind][component]))
		var external_id: int = int(external_groups[kind])
		if external_id >= 0:
			var available: float = float(capacity[kind].get(external_id, 0.0))
			var required: float = maxf(float(consumption[kind].get(external_id, 0.0)), 1.0)
			external_supplied[kind] = available > 0.0 and available >= required * 0.70
	var fractions := {}
	var capacities := {}
	for kind in TYPES:
		fractions[kind] = clampf(float(served[kind]) / maxf(float(total[kind]), 1.0), 0.0, 1.0)
		var gross := 0.0
		for amount in capacity[kind].values():
			gross += float(amount)
		capacities[kind] = int(roundf(gross))
	return {"fraction": fractions, "capacity": capacities, "contracted": contracted,
		"plants": source_count, "demand": total, "served": served,
		"external_supplied": external_supplied}
