extends Node
## Simulação urbana leve e determinística:
## R/C/I, energia, água, materiais (fábricas + compra/venda no depósito),
## serviços por raio (5G, ônibus, polícia, bombeiros, escola, prefeitura, parques),
## detalhamento de orçamento/impostos, ocorrências (assaltos e incêndios), marcos e save.

signal stats_changed(snapshot: Dictionary)
signal milestone_reached(title: String, reward: int)
signal incident_started(incident: Dictionary)
signal incident_resolved(incident: Dictionary, outcome: String, message: String)
signal materials_changed(stock: int, capacity: int)
signal mission_claimed(mission: Dictionary)

enum Speed { PAUSE = 0, NORMAL = 1, FAST = 2, ULTRA = 3 }

const MONTH_SECONDS := 12.0
const ROAD_COST := 15000
const ROAD_DEMOLITION_COST := 6000
const ECONOMY_INCOME_MULTIPLIER := 0.57
const ECONOMY_OPERATING_COST_MULTIPLIER := 1.30
const STARTING_FUNDS := 480000
const STARTING_MATERIALS := 140
const BASE_MAT_STORAGE := 250
# Concessões provisórias e pagas. Não existe geração gratuita.
const CONTRACT_POWER_SUPPLY := 230
const CONTRACT_WATER_SUPPLY := 225
const CONTRACT_POWER_MONTHLY := 3000
const CONTRACT_WATER_MONTHLY := 2200
const CONTRACT_SEWER_SUPPLY := 225
const CONTRACT_SEWER_MONTHLY := 1400
const SEWAGE_PLANT_OUTPUT := 320
const POWER_PLANT_OUTPUT := 380
const WATER_PLANT_OUTPUT := 360

const MAT_BASE_BUY_UNIT := 250
const MAT_BASE_SELL_UNIT := 210
const MARKET_RULES = preload("res://scripts/material_market.gd")
const MISSION_CATALOG = preload("res://scripts/mission_catalog.gd")
const GOVERNMENT_POLICIES = preload("res://scripts/government_policies.gd")
const INDUSTRIAL_GOODS = preload("res://scripts/industrial_goods.gd")

const MAX_ACTIVE_INCIDENTS := 2
const FIRST_INCIDENT_DELAY := 28.0

const ZONE_COSTS := {
	"residential": 21000,
	"commercial": 34000,
	"industrial": 39000,
	"factory": 75000,
	"sawmill": 48000,
	"concrete_plant": 90000,
	"steelworks": 170000,
	"materials_depot": 35000,
	"power_plant": 110000,
	"water_plant": 85000,
	"sewage_plant": 68000,
	"telecom_5g": 95000,
	"bus_stop": 18000,
	"police": 90000,
	"fire_station": 115000,
	"school": 100000,
	"health_center": 150000,
	"city_hall": 200000,
	"park": 25000,
}

# Fabrica, Deposito e Ruas custam 0t para evitar soft-lock se o estoque zerar.
const ZONE_MATERIAL_COSTS := {
	"residential": 12,
	"commercial": 18,
	"industrial": 16,
	"factory": 0,
	"sawmill": 0,
	"concrete_plant": 0,
	"steelworks": 0,
	"materials_depot": 0,
	"power_plant": 22,
	"water_plant": 16,
	"sewage_plant": 12,
	"telecom_5g": 16,
	"bus_stop": 5,
	"police": 18,
	"fire_station": 18,
	"school": 20,
	"health_center": 35,
	"city_hall": 35,
	"park": 6,
}

const SERVICE_RADII := {
	"telecom_5g": {"base": 95.0, "per_tier": 32.0},
	"bus_stop": {"base": 75.0, "per_tier": 22.0},
	"police": {"base": 115.0, "per_tier": 35.0},
	"fire_station": {"base": 120.0, "per_tier": 35.0},
	"park": {"base": 72.0, "per_tier": 24.0},
	"school": {"base": 125.0, "per_tier": 35.0},
	"health_center": {"base": 140.0, "per_tier": 40.0},
}

const CITY_LEVEL_POPULATION := [0, 200, 500, 1000, 1800, 3000, 4500, 6500, 9000, 12000]
const SERVICE_UNLOCK_LEVELS := {
	"concrete_plant": 2,
	"steelworks": 3,
	"bus_stop": 2,
	"police": 2,
	"fire_station": 3,
	"school": 2,
	"health_center": 3,
	"city_hall": 4,
	"telecom_5g": 4,
}
const UPGRADE_UNLOCK_LEVELS := {2: 3, 3: 5}
const INCIDENT_RESPONSE_SERVICES := {
	"robbery": "police",
	"fire": "fire_station",
}

const MILESTONES := [
	{"pop": 200, "title": "Vila Estruturada", "reward": 50000},
	{"pop": 450, "title": "Bairro em Expansão", "reward": 90000},
	{"pop": 900, "title": "Centro Urbano", "reward": 160000},
	{"pop": 1800, "title": "Metrópole Regional", "reward": 280000},
]

var buildings
var roads
var terrain
var utility_network
var large_projects

var funds := STARTING_FUNDS
var materials := STARTING_MATERIALS
var materials_cap := BASE_MAT_STORAGE
var materials_prod := 0
var materials_net := 0
var depot_count := 0
var depot_max_tier := 0
var city_hall_count := 0
var city_hall_max_tier := 0

var month := 1
var year := 2026
var tax_rate := 9
var speed := Speed.NORMAL

var population := 0
var jobs := 0
var power_supply := CONTRACT_POWER_SUPPLY
var power_contracted := true
var power_demand := 0
var water_supply := CONTRACT_WATER_SUPPLY
var water_contracted := true
var water_demand := 0
var sewer_supply := CONTRACT_SEWER_SUPPLY
var sewer_demand := 0
var sewer_contracted := true
var utility_coverage := {"power": 1.0, "water": 1.0, "sewer": 1.0}
var happiness := 84
var education_pct := 0
var health_pct := 0
var safety_pct := 0
var fire_cov_pct := 0
var telecom_pct := 0
var transit_pct := 0
var park_pct := 0

var demand_r := 0.65
var demand_c := 0.50
var demand_i := 0.45
var monthly_income := 0
var monthly_upkeep := 0
var tax_income_pct := 0
var tax_demand_pct := 0
var tax_happiness_delta := 0

var _budget_breakdown := {
	"inc_res": 0,
	"inc_com": 0,
	"inc_ind": 0,
	"inc_5g": 0,
	"inc_bus": 0,
	"inc_park": 0,
	"global_mult_pct": 0,
	"up_roads": 0,
	"up_lots": 0,
	"up_industry": 0,
	"up_infra": 0,
	"up_public": 0,
}

var _service_counts := {
	"residential": 0,
	"commercial": 0,
	"industrial": 0,
	"factory": 0,
	"sawmill": 0,
	"concrete_plant": 0,
	"steelworks": 0,
	"materials_depot": 0,
	"power_plant": 0,
	"water_plant": 0,
	"sewage_plant": 0,
	"telecom_5g": 0,
	"bus_stop": 0,
	"police": 0,
	"fire_station": 0,
	"school": 0,
	"health_center": 0,
	"city_hall": 0,
	"park": 0,
}

var _month_timer := 0.0
var _incident_cooldown := FIRST_INCIDENT_DELAY
var _incident_penalty := 0.0
var _next_incident_id := 1
var _active_incidents: Array[Dictionary] = []
var _reached_milestones: Array[int] = []
var _claimed_missions: Array[String] = []
var _government_choices: Dictionary = {}
var _goods_stock: Dictionary = INDUSTRIAL_GOODS.START_STOCK.duplicate()
var _goods_production: Dictionary = {"wood": 0, "concrete": 0, "steel": 0}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261230
	recalculate()


func _process(delta: float) -> void:
	if speed == Speed.PAUSE:
		return
	var mult := 1.0
	if speed == Speed.FAST:
		mult = 2.0
	elif speed == Speed.ULTRA:
		mult = 3.0
	var sim_delta: float = delta * mult

	_month_timer += sim_delta
	if _month_timer >= MONTH_SECONDS:
		_month_timer -= MONTH_SECONDS
		_advance_month()

	_update_incidents(sim_delta)


func set_speed(new_speed: int) -> void:
	speed = clampi(new_speed, Speed.PAUSE, Speed.ULTRA)
	emit_snapshot()


func toggle_pause() -> void:
	set_speed(Speed.NORMAL if speed == Speed.PAUSE else Speed.PAUSE)


func set_tax_rate(rate: int) -> void:
	tax_rate = clampi(rate, 5, 16)
	recalculate()


func get_city_level() -> int:
	var level := 1
	for i in range(1, CITY_LEVEL_POPULATION.size()):
		if population >= int(CITY_LEVEL_POPULATION[i]):
			level = i + 1
	return level


func get_build_unlock(zone: String) -> Dictionary:
	var min_level: int = int(SERVICE_UNLOCK_LEVELS.get(zone, 1))
	var current_level: int = get_city_level()
	if current_level >= min_level:
		return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "%s desbloqueia no nível urbano %d (atual %d)." % [zone.capitalize().replace("_", " "), min_level, current_level]}


func is_incident_unlocked(incident_type: String) -> bool:
	# Ocorrências só começam quando o serviço correspondente está disponível.
	var service: String = String(INCIDENT_RESPONSE_SERVICES.get(incident_type, ""))
	if service.is_empty():
		return false
	return bool(get_build_unlock(service)["ok"])


func get_upgrade_unlock(zone: String, next_tier: int) -> Dictionary:
	var required: int = int(UPGRADE_UNLOCK_LEVELS.get(next_tier, 1))
	var current_level: int = get_city_level()
	if current_level >= required:
		return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "Evolução para nível %d exige cidade nível %d (atual %d)." % [next_tier, required, current_level]}


func get_road_demolition_cost() -> int:
	return ROAD_DEMOLITION_COST


func get_zone_cost(zone: String) -> int:
	return int(ZONE_COSTS.get(zone, 10000))


func get_material_cost(zone: String) -> int:
	return int(ZONE_MATERIAL_COSTS.get(zone, 0))


func get_upgrade_cost(zone: String, current_tier: int) -> int:
	var t: int = maxi(1, current_tier)
	if zone in ["residential", "commercial", "industrial"]:
		return 22000 * t * t
	var raw: float = float(get_zone_cost(zone)) * 0.75 * float(t * t)
	return maxi(6000, int(roundf(raw / 1000.0)) * 1000)


func get_upgrade_material_cost(zone: String, current_tier: int) -> int:
	var t: int = maxi(1, current_tier)
	if zone in ["factory", "materials_depot", "sawmill", "concrete_plant", "steelworks"]:
		return 0
	if zone == "bus_stop":
		return 4 * t
	if zone == "park":
		return 5 * t
	if zone == "city_hall":
		return 20 * t
	return 10 * t


func get_build_duration(zone: String, tier: int = 1, is_upgrade: bool = false) -> float:
	var base := 10.0
	match zone:
		"bus_stop": base = 6.0
		"park": base = 7.5
		"residential": base = 9.5
		"commercial": base = 13.0
		"materials_depot": base = 11.0
		"factory": base = 15.0
		"industrial": base = 14.0
		"telecom_5g": base = 12.0
		"police", "fire_station": base = 14.0
		"school": base = 14.5
		"health_center": base = 18.0
		"power_plant": base = 17.0
		"city_hall": base = 20.0
	if is_upgrade:
		return maxf(5.5, base * 0.72 + float(tier - 1) * 2.0)
	return base + float(maxi(0, tier - 1)) * 2.0


func get_tier_label(zone: String, tier: int) -> String:
	var t: int = clampi(tier, 1, 3)
	match zone:
		"health_center":
			if t == 1: return "Posto de Saúde"
			if t == 2: return "Clínica Regional"
			return "Hospital Geral"
		"school":
			if t == 1: return "Ensino Fundamental"
			if t == 2: return "Ensino Médio"
			return "Campus Universitário"
		"city_hall":
			if t == 1: return "Prefeitura"
			if t == 2: return "Centro Administrativo"
			return "Palácio do Governo"
		"power_plant":
			if t == 1: return "Central Básica"
			if t == 2: return "Central Dupla"
			return "Complexo Energético"
		"police":
			if t == 1: return "Posto Policial"
			if t == 2: return "Delegacia Distrital"
			return "Batalhão Urbano"
		"fire_station":
			if t == 1: return "Posto de Bombeiros"
			if t == 2: return "Quartel Regional"
			return "Comando Geral"
		"factory":
			if t == 1: return "Oficina / Fábrica"
			if t == 2: return "Indústria Média"
			return "Polo de Materiais"
		"materials_depot":
			if t == 1: return "Depósito Local"
			if t == 2: return "Centro Logístico"
			return "Hub de Materiais"
		"park":
			if t == 1: return "Praça de Bairro"
			if t == 2: return "Parque Urbano"
			return "Parque Monumental"
		_:
			return "Nível %d" % t


func get_service_radius(zone: String, tier: int = 1) -> float:
	if not SERVICE_RADII.has(zone):
		return 0.0
	var cfg: Dictionary = SERVICE_RADII[zone]
	return float(cfg["base"]) + float(clampi(tier, 1, 3) - 1) * float(cfg["per_tier"])


func can_afford(amount: int) -> bool:
	return funds >= amount


func spend(amount: int) -> bool:
	if funds < amount:
		return false
	funds -= amount
	recalculate()
	return true


func refund(amount: int) -> void:
	funds += maxi(0, amount)
	recalculate()


func can_afford_materials(qty: int) -> bool:
	return materials >= maxi(0, qty)


func spend_materials(qty: int) -> bool:
	var q: int = maxi(0, qty)
	if materials < q:
		return false
	materials -= q
	materials_changed.emit(materials, materials_cap)
	recalculate()
	return true


func add_materials(qty: int) -> int:
	var q: int = maxi(0, qty)
	var before: int = materials
	materials = mini(materials + q, materials_cap)
	var added: int = materials - before
	if added > 0:
		materials_changed.emit(materials, materials_cap)
	return added


func has_depot() -> bool:
	return depot_count > 0


func get_city_hall_count() -> int:
	return city_hall_count


func get_mat_trade_prices() -> Dictionary:
	return MARKET_RULES.prices(depot_max_tier, city_hall_count, MAT_BASE_BUY_UNIT, MAT_BASE_SELL_UNIT)


func buy_materials(requested_qty: int) -> Dictionary:
	if depot_count <= 0:
		return {"ok": false, "qty": 0, "cost": 0, "reason": "Construa um Depósito de Materiais primeiro."}
	var free_space: int = materials_cap - materials
	if free_space <= 0:
		return {"ok": false, "qty": 0, "cost": 0, "reason": "Estoque cheio — evolua ou construa outro Depósito."}
	var qty: int = mini(maxi(1, requested_qty), free_space)
	var prices: Dictionary = get_mat_trade_prices()
	var cost: int = qty * int(prices["buy_unit"])
	if funds < cost:
		return {"ok": false, "qty": 0, "cost": cost, "reason": "Caixa insuficiente (precisa de R$ %.1f mil)." % (float(cost) / 1000.0)}
	funds -= cost
	materials += qty
	materials_changed.emit(materials, materials_cap)
	recalculate()
	return {"ok": true, "qty": qty, "cost": cost, "reason": ""}


func sell_materials(requested_qty: int) -> Dictionary:
	if depot_count <= 0:
		return {"ok": false, "qty": 0, "gain": 0, "reason": "Construa um Depósito de Materiais primeiro."}
	if materials <= 0:
		return {"ok": false, "qty": 0, "gain": 0, "reason": "Sem materiais em estoque para vender."}
	var qty: int = mini(maxi(1, requested_qty), materials)
	var prices: Dictionary = get_mat_trade_prices()
	var gain: int = qty * int(prices["sell_unit"])
	materials -= qty
	funds += gain
	materials_changed.emit(materials, materials_cap)
	recalculate()
	return {"ok": true, "qty": qty, "gain": gain, "reason": ""}


func _collect_sources(lots: Array[Dictionary]) -> Dictionary:
	var sources: Dictionary = {
		"telecom_5g": [],
		"bus_stop": [],
		"police": [],
		"fire_station": [],
		"park": [],
		"school": [],
		"health_center": [],
	}
	for lot in lots:
		var z: String = String(lot.get("zone", "residential"))
		if sources.has(z):
			var active_tier: int = int(lot.get("operational_tier", lot.get("tier", 1)))
			if active_tier <= 0:
				continue
			var c: Vector2 = lot["center"]
			var tier: int = clampi(active_tier, 1, 3)
			var arr: Array = sources[z]
			arr.append({"pos": c, "radius": get_service_radius(z, tier), "tier": tier})
	return sources


func _is_covered_by_list(point: Vector2, src_list: Array) -> bool:
	for s in src_list:
		var sp: Vector2 = s["pos"]
		var r: float = float(s["radius"])
		if point.distance_squared_to(sp) <= r * r:
			return true
	return false


func get_coverage_at(pos: Vector2) -> Dictionary:
	var out := {
		"telecom_5g": false,
		"bus_stop": false,
		"police": false,
		"fire_station": false,
		"park": false,
		"school": false,
		"health_center": false,
	}
	if buildings == null:
		return out
	var sources: Dictionary = _collect_sources(buildings.get_lots())
	for k in out.keys():
		out[k] = _is_covered_by_list(pos, sources[k])
	return out


func get_coverage_sources(filter_zone: String = "") -> Dictionary:
	if buildings == null:
		return {}
	var sources: Dictionary = _collect_sources(buildings.get_lots())
	if filter_zone.is_empty() or filter_zone == "all":
		return sources
	if sources.has(filter_zone):
		return {filter_zone: sources[filter_zone]}
	return {}


func recalculate() -> void:
	if buildings == null:
		return
	var lots: Array[Dictionary] = buildings.get_lots()
	var sources: Dictionary = _collect_sources(lots)

	var res_cap := 0
	var com_jobs := 0
	var ind_jobs := 0
	var p_sup := 0
	var w_sup := 0
	var p_dem := 0
	var w_dem := 0
	var mat_cap := BASE_MAT_STORAGE
	var mat_prod := 0
	var factory_tiers: Array[int] = [0, 0, 0]
	var specialty_output := {"wood": 0, "concrete": 0, "steel": 0}
	var dep_cnt := 0
	var dep_max := 0
	var ch_cnt := 0
	var ch_max := 0
	var up_industry := 0
	var up_infra := 0
	var up_public := 0
	var global_park_bonus := 0.0
	var school_bonus := 0.0

	var r_count := 0
	var rc_count := 0
	var cov_5g := 0
	var cov_bus := 0
	var cov_police := 0
	var cov_fire := 0
	var cov_park := 0
	var cov_school := 0
	var cov_health := 0
	var com_5g_bonus_jobs := 0.0
	var rc_bus_bonus := 0.0
	var rc_park_bonus := 0.0

	var counts := {
		"residential": 0,
		"commercial": 0,
		"industrial": 0,
		"factory": 0,
		"sawmill": 0,
		"concrete_plant": 0,
		"steelworks": 0,
		"materials_depot": 0,
		"power_plant": 0,
		"water_plant": 0,
		"sewage_plant": 0,
		"telecom_5g": 0,
		"bus_stop": 0,
		"police": 0,
		"fire_station": 0,
		"school": 0,
		"health_center": 0,
		"city_hall": 0,
		"park": 0,
	}

	for lot in lots:
		# A economia usa somente o tier operacional; o tier visual pode estar em obra.
		var tier: int = int(lot.get("operational_tier", lot.get("tier", 1)))
		if tier <= 0:
			continue
		tier = clampi(tier, 1, 3)
		var z: String = String(lot.get("zone", "residential"))
		var c: Vector2 = lot["center"]

		if counts.has(z):
			counts[z] = int(counts[z]) + 1

		match z:
			"residential":
				res_cap += 26 * tier
				p_dem += 14 * tier
				w_dem += 16 * tier
				r_count += 1
				rc_count += 1
				if _is_covered_by_list(c, sources["police"]): cov_police += 1
				if _is_covered_by_list(c, sources["fire_station"]): cov_fire += 1
				if _is_covered_by_list(c, sources["school"]): cov_school += 1
				if _is_covered_by_list(c, sources["health_center"]): cov_health += 1
				if _is_covered_by_list(c, sources["bus_stop"]):
					cov_bus += 1
					rc_bus_bonus += float(tier)
				if _is_covered_by_list(c, sources["park"]):
					cov_park += 1
					rc_park_bonus += float(tier)
				if _is_covered_by_list(c, sources["telecom_5g"]):
					cov_5g += 1
			"commercial":
				com_jobs += 20 * tier
				p_dem += 22 * tier
				w_dem += 14 * tier
				rc_count += 1
				if _is_covered_by_list(c, sources["police"]): cov_police += 1
				if _is_covered_by_list(c, sources["fire_station"]): cov_fire += 1
				if _is_covered_by_list(c, sources["telecom_5g"]):
					cov_5g += 1
					com_5g_bonus_jobs += float(20 * tier)
				if _is_covered_by_list(c, sources["bus_stop"]):
					cov_bus += 1
					rc_bus_bonus += float(tier)
				if _is_covered_by_list(c, sources["park"]):
					cov_park += 1
					rc_park_bonus += float(tier)
			"industrial":
				# Industria leve consome recursos: nao e usina nem abastecimento publico.
				ind_jobs += 22 * tier
				p_dem += 10 * tier
				w_dem += 10 * tier
				mat_prod += 6 * tier
			"factory":
				factory_tiers[tier - 1] += 1
				ind_jobs += 26 * tier
				mat_prod += 22 * tier
				p_dem += 28 * tier
				w_dem += 20 * tier
				up_industry += 320 * tier
			"sawmill", "concrete_plant", "steelworks":
				var connected: bool = utility_network == null or (
						utility_network.nearest_installed_distance("power", c) < 45.0 and
						utility_network.nearest_installed_distance("water", c) < 45.0)
				if connected:
					var output: Dictionary = INDUSTRIAL_GOODS.facility_output(z, tier)
					for good in output.keys():
						specialty_output[good] = int(specialty_output[good]) + int(output[good])
				if z == "sawmill":
					ind_jobs += 14 * tier
					p_dem += 12 * tier
					w_dem += 6 * tier
					up_industry += 270 * tier
				elif z == "concrete_plant":
					ind_jobs += 20 * tier
					p_dem += 24 * tier
					w_dem += 18 * tier
					up_industry += 510 * tier
				else:
					ind_jobs += 28 * tier
					p_dem += 36 * tier
					w_dem += 25 * tier
					up_industry += 980 * tier
			"materials_depot":
				ind_jobs += 10 * tier
				mat_cap += 200 * tier
				dep_cnt += 1
				dep_max = maxi(dep_max, tier)
				p_dem += 10 * tier
				w_dem += 8 * tier
				up_industry += 220 * tier
			"power_plant":
				ind_jobs += 16 * tier
				p_sup += POWER_PLANT_OUTPUT * tier
				w_dem += 24 * tier
				up_industry += 520 * tier
			"water_plant":
				ind_jobs += 12 * tier
				w_sup += WATER_PLANT_OUTPUT * tier
				p_dem += 20 * tier
				up_industry += 780 * tier
			"sewage_plant":
				ind_jobs += 10 * tier
				p_dem += 12 * tier
				w_dem += 6 * tier
				up_infra += 550 * tier
			"telecom_5g":
				p_dem += 18 * tier
				up_infra += 260 * tier
			"bus_stop":
				p_dem += 4 * tier
				up_infra += 120 * tier
			"police":
				ind_jobs += 12 * tier
				p_dem += 16 * tier
				w_dem += 10 * tier
				up_public += 480 * tier
			"fire_station":
				ind_jobs += 12 * tier
				p_dem += 14 * tier
				w_dem += 22 * tier
				up_public += 460 * tier
			"school":
				ind_jobs += 14 * tier
				p_dem += 18 * tier
				w_dem += 18 * tier
				school_bonus += float(tier) * 4.5
				up_public += 420 * tier
			"health_center":
				ind_jobs += 18 * tier
				p_dem += 26 * tier
				w_dem += 32 * tier
				up_public += 1600 * tier
			"city_hall":
				com_jobs += 18 * tier
				p_dem += 22 * tier
				w_dem += 16 * tier
				mat_cap += 100 * tier
				ch_cnt += 1
				ch_max = maxi(ch_max, tier)
				up_public += 550 * tier
			"park":
				w_dem += 8 * tier
				global_park_bonus += 3.5 * float(tier)
				up_public += 140 * tier

	# Fornecimento depende de dutos instalados e malhas viarias conectadas.
	# O contrato abastece somente a malha inicial; novas ruas exigem ramais.
	if utility_network != null:
		var airport_demand: Dictionary = large_projects.utility_demand() if large_projects != null else {}
		var supply: Dictionary = utility_network.evaluate(lots,
				CONTRACT_POWER_SUPPLY, CONTRACT_WATER_SUPPLY, CONTRACT_SEWER_SUPPLY,
				POWER_PLANT_OUTPUT, WATER_PLANT_OUTPUT, SEWAGE_PLANT_OUTPUT,
				airport_demand)
		p_dem += int(airport_demand.get("power", 0))
		w_dem += int(airport_demand.get("water", 0))
		if large_projects != null:
			large_projects.set_supply_status(supply.get("external_supplied", {}))
		var capacities: Dictionary = supply["capacity"]
		var contracts: Dictionary = supply["contracted"]
		utility_coverage = supply["fraction"]
		p_sup = int(capacities["power"])
		w_sup = int(capacities["water"])
		sewer_supply = int(capacities["sewer"])
		sewer_demand = int(roundf(float(supply["demand"]["sewer"])))
		power_contracted = bool(contracts["power"])
		water_contracted = bool(contracts["water"])
		sewer_contracted = bool(contracts["sewer"])
	else:
		power_contracted = int(counts["power_plant"]) == 0
		water_contracted = int(counts["water_plant"]) == 0
		sewer_contracted = int(counts["sewage_plant"]) == 0
		if power_contracted:
			p_sup += CONTRACT_POWER_SUPPLY
		if water_contracted:
			w_sup += CONTRACT_WATER_SUPPLY
		sewer_supply = CONTRACT_SEWER_SUPPLY if sewer_contracted else SEWAGE_PLANT_OUTPUT * int(counts["sewage_plant"])
		sewer_demand = w_dem
		utility_coverage = {"power": 1.0, "water": 1.0, "sewer": 1.0}

	# Sem oferta suficiente, a indústria especializada interrompe produção,
	# mas a manutenção e o consumo permanecem no orçamento.
	var production_ok := utility_network == null or (
			float(utility_coverage["power"]) >= 0.75 and
			float(utility_coverage["water"]) >= 0.75)
	_goods_production = {
		"wood": factory_tiers[0] * 5 + factory_tiers[1] * 7 + factory_tiers[2] * 9 + (int(specialty_output["wood"]) if production_ok else 0),
		"concrete": factory_tiers[1] * 4 + factory_tiers[2] * 6 + (int(specialty_output["concrete"]) if production_ok else 0),
		"steel": factory_tiers[2] * 3 + (int(specialty_output["steel"]) if production_ok else 0)
	}
	materials_cap = mat_cap
	materials = mini(materials, materials_cap)
	materials_prod = mat_prod
	materials_net = mat_prod
	depot_count = dep_cnt
	depot_max_tier = dep_max
	city_hall_count = ch_cnt
	city_hall_max_tier = ch_max
	_service_counts = counts

	safety_pct = int(roundf(float(cov_police) / float(rc_count) * 100.0)) if rc_count > 0 else 0
	fire_cov_pct = int(roundf(float(cov_fire) / float(rc_count) * 100.0)) if rc_count > 0 else 0
	telecom_pct = int(roundf(float(cov_5g) / float(rc_count) * 100.0)) if rc_count > 0 else 0
	transit_pct = int(roundf(float(cov_bus) / float(rc_count) * 100.0)) if rc_count > 0 else 0
	park_pct = int(roundf(float(cov_park) / float(rc_count) * 100.0)) if rc_count > 0 else 0
	education_pct = clampi(int(roundf((float(cov_school) / maxf(float(r_count), 1.0)) * 70.0 + school_bonus)), 0, 100) if r_count > 0 else 0
	health_pct = int(roundf(float(cov_health) / float(r_count) * 100.0)) if r_count > 0 else 0

	var power_ok: float = clampf(float(utility_coverage["power"]), 0.18, 1.0)
	var water_ok: float = clampf(float(utility_coverage["water"]), 0.18, 1.0)
	var sewer_ok: float = clampf(float(utility_coverage["sewer"]), 0.0, 1.0)
	if utility_network == null:
		power_ok = 1.0 if p_sup >= p_dem else clampf(float(p_sup) / maxf(float(p_dem), 1.0), 0.25, 1.0)
		water_ok = 1.0 if w_sup >= w_dem else clampf(float(w_sup) / maxf(float(w_dem), 1.0), 0.25, 1.0)
		sewer_ok = clampf(float(sewer_supply) / maxf(float(sewer_demand), 1.0), 0.0, 1.0)
	var tax_penalty: float = clampf(float(tax_rate - 9) * 3.5, -10.0, 26.0)
	var service_lift: float = minf(global_park_bonus, 14.0) + float(ch_max * 4) + float(education_pct) * 0.08 + float(safety_pct) * 0.05 + float(fire_cov_pct) * 0.04 + float(transit_pct) * 0.04 + float(telecom_pct) * 0.04

	tax_happiness_delta = int(roundf(-tax_penalty))
	var government_modifiers: Dictionary = GOVERNMENT_POLICIES.modifiers(_government_choices)
	var health_penalty: float = float(100 - health_pct) * 0.16 if r_count > 0 else 0.0
	var sanitation_penalty: float = (1.0 - sewer_ok) * 16.0
	happiness = clampi(int(roundf((power_ok * 40.0 + water_ok * 40.0 + 6.0) + service_lift - tax_penalty - _incident_penalty - health_penalty - sanitation_penalty + float(government_modifiers["happiness"]))), 12, 100)
	population = int(roundf(float(res_cap) * clampf(float(happiness) / 76.0, 0.50, 1.25)))
	var airport_metrics: Dictionary = large_projects.stats() if large_projects != null else {}
	jobs = com_jobs + ind_jobs + int(airport_metrics.get("jobs", 0))
	power_supply = p_sup
	power_demand = p_dem
	water_supply = w_sup
	water_demand = w_dem

	var tax_factor: float = clampf(1.0 - float(tax_rate - 9) * 0.06, 0.45, 1.35)
	tax_demand_pct = int(roundf((tax_factor - 1.0) * 100.0))
	demand_r = clampf(((float(jobs) * 1.15 - float(population) * 0.65) / maxf(float(population + 120), 120.0) + 0.56) * tax_factor, 0.08, 1.0)
	demand_c = clampf(((float(population) * 0.55 - float(com_jobs)) / maxf(float(population + 100), 100.0) + 0.48) * tax_factor, 0.08, 1.0)
	var util_pressure: float = 0.55 if (p_sup < p_dem + 140 or w_sup < w_dem + 140 or materials < 40) else 0.16
	demand_i = clampf((0.36 + util_pressure) * tax_factor, 0.10, 1.0)

	# Economia detalhada: base + bonus de 5G/Onibus/Parques * multiplicador global * impostos.
	var road_cnt: int = int(roads.road_count) if roads != null else 0
	var tax_mult: float = float(tax_rate) / 9.0
	tax_income_pct = int(roundf((tax_mult - 1.0) * 100.0))

	var base_r: float = float(population) * 110.0
	var base_c: float = float(com_jobs) * 165.0
	var base_i: float = float(ind_jobs) * 115.0
	var bonus_5g: float = com_5g_bonus_jobs * 52.0
	var bonus_bus: float = rc_bus_bonus * 950.0
	var bonus_park: float = rc_park_bonus * 1050.0
	var global_mult: float = 1.0 + float(ch_max) * 0.15 + float(education_pct) * 0.0022
	var total_mult: float = global_mult * tax_mult

	var inc_res: int = int(roundf(base_r * total_mult * ECONOMY_INCOME_MULTIPLIER))
	var inc_com: int = int(roundf(base_c * total_mult * ECONOMY_INCOME_MULTIPLIER))
	var inc_ind: int = int(roundf(base_i * total_mult * ECONOMY_INCOME_MULTIPLIER))
	var inc_5g: int = int(roundf(bonus_5g * total_mult * ECONOMY_INCOME_MULTIPLIER))
	var inc_bus: int = int(roundf(bonus_bus * total_mult * ECONOMY_INCOME_MULTIPLIER))
	var inc_park: int = int(roundf(bonus_park * total_mult * ECONOMY_INCOME_MULTIPLIER))
	monthly_income = int(roundf(float(inc_res + inc_com + inc_ind + inc_5g + inc_bus + inc_park) * (1.0 + float(government_modifiers["income_pct"]) / 100.0))) + int(airport_metrics.get("income", 0))

	var up_roads: int = road_cnt * 950
	var up_lots: int = lots.size() * 420
	up_industry = int(roundf(float(up_industry) * ECONOMY_OPERATING_COST_MULTIPLIER))
	up_infra = int(roundf(float(up_infra) * ECONOMY_OPERATING_COST_MULTIPLIER))
	up_public = int(roundf(float(up_public) * ECONOMY_OPERATING_COST_MULTIPLIER))
	var up_power_contract: int = CONTRACT_POWER_MONTHLY if power_contracted else 0
	var up_water_contract: int = CONTRACT_WATER_MONTHLY if water_contracted else 0
	var up_sewer_contract: int = CONTRACT_SEWER_MONTHLY if sewer_contracted else 0
	monthly_upkeep = maxi(0, up_roads + up_lots + up_industry + up_infra + up_public + up_power_contract + up_water_contract + up_sewer_contract + int(government_modifiers["upkeep"]) + int(airport_metrics.get("upkeep", 0)))

	_budget_breakdown = {
		"inc_res": inc_res,
		"inc_com": inc_com,
		"inc_ind": inc_ind,
		"inc_5g": inc_5g,
		"inc_bus": inc_bus,
		"inc_park": inc_park,
		"inc_airport": int(airport_metrics.get("income", 0)),
		"global_mult_pct": int(roundf((global_mult - 1.0) * 100.0)),
		"up_roads": up_roads,
		"up_lots": up_lots,
		"up_industry": up_industry,
		"up_infra": up_infra,
		"up_public": up_public,
		"up_power_contract": up_power_contract,
		"up_water_contract": up_water_contract,
		"up_sewer_contract": up_sewer_contract,
		"up_government": int(government_modifiers["upkeep"]),
		"up_airport": int(airport_metrics.get("upkeep", 0)),
	}

	emit_snapshot()


func _advance_month() -> void:
	_incident_penalty = maxf(0.0, _incident_penalty - 2.0)
	recalculate()
	funds += (monthly_income - monthly_upkeep)
	if materials_prod > 0:
		add_materials(materials_prod)
	for good in INDUSTRIAL_GOODS.GOODS:
		var kind: String = String(good["id"])
		_goods_stock[kind] = mini(INDUSTRIAL_GOODS.STORAGE_LIMIT,
				int(_goods_stock.get(kind, 0)) + int(_goods_production.get(kind, 0)))
	month += 1
	if month > 12:
		month = 1
		year += 1

	for i in range(MILESTONES.size()):
		if _reached_milestones.has(i):
			continue
		var m: Dictionary = MILESTONES[i]
		if population >= int(m["pop"]):
			_reached_milestones.append(i)
			funds += int(m["reward"])
			milestone_reached.emit(String(m["title"]), int(m["reward"]))

	emit_snapshot()


func _update_incidents(sim_delta: float) -> void:
	if buildings == null:
		return
	# Consulta indexada: nunca duplica profundamente todos os lotes a cada frame.
	var i: int = _active_incidents.size() - 1
	while i >= 0:
		var inc: Dictionary = _active_incidents[i]
		if not buildings.is_lot_operational(String(inc["node_name"])):
			_active_incidents.remove_at(i)
			i -= 1
			continue

		if bool(inc["covered"]):
			inc["auto_timer"] = float(inc["auto_timer"]) - sim_delta
			if float(inc["auto_timer"]) <= 0.0:
				var resolved_auto: Dictionary = inc.duplicate(true)
				_active_incidents.remove_at(i)
				var auto_msg := "Polícia conteve o assalto!" if String(inc["type"]) == "robbery" else "Bombeiros apagaram o incêndio!"
				incident_resolved.emit(resolved_auto, "auto", auto_msg)
				emit_snapshot()
		else:
			inc["timer"] = float(inc["timer"]) - sim_delta
			if float(inc["timer"]) <= 0.0:
				var resolved_fail: Dictionary = inc.duplicate(true)
				_active_incidents.remove_at(i)
				var pen: int = int(inc["penalty_cash"])
				funds = maxi(0, funds - pen)
				_incident_penalty = minf(22.0, _incident_penalty + (6.0 if String(inc["type"]) == "robbery" else 8.0))
				var fail_msg := "Assalto consumado (-R$ %d mil)" % int(pen / 1000) if String(inc["type"]) == "robbery" else "Incêndio causou danos (-R$ %d mil)" % int(pen / 1000)
				incident_resolved.emit(resolved_fail, "failed", fail_msg)
				recalculate()
		i -= 1

	if _active_incidents.size() < MAX_ACTIVE_INCIDENTS and (is_incident_unlocked("robbery") or is_incident_unlocked("fire")):
		_incident_cooldown -= sim_delta
		if _incident_cooldown <= 0.0:
			_spawn_random_incident(buildings.get_lots())
			_incident_cooldown = _rng.randf_range(32.0, 52.0)


func _spawn_random_incident(lots: Array[Dictionary]) -> void:
	var robbery_unlocked: bool = is_incident_unlocked("robbery")
	var fire_unlocked: bool = is_incident_unlocked("fire")
	if not robbery_unlocked and not fire_unlocked:
		return
	var candidates: Array[Dictionary] = []
	for idx in range(lots.size()):
		var lot: Dictionary = lots[idx]
		var z: String = String(lot.get("zone", "residential"))
		if z in ["residential", "commercial", "industrial", "factory"] and buildings.is_lot_operational(String(lot["node_name"])):
			if get_incident_for_lot(String(lot["node_name"])).is_empty():
				candidates.append({"idx": idx, "lot": lot})
	if candidates.is_empty():
		return

	var pick: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var target_lot: Dictionary = pick["lot"]
	var node_name: String = String(target_lot["node_name"])
	var c: Vector2 = target_lot["center"]
	var z_name: String = String(target_lot.get("zone", "residential"))
	var cov: Dictionary = get_coverage_at(c)

	var inc_type := "robbery" if (z_name == "commercial" or (z_name == "residential" and _rng.randf() < 0.55)) else "fire"
	if inc_type == "fire" and not fire_unlocked:
		inc_type = "robbery"
	elif inc_type == "robbery" and not robbery_unlocked:
		inc_type = "fire"
	var covered: bool = bool(cov["police"]) if inc_type == "robbery" else bool(cov["fire_station"])

	var inc := _build_incident_dict(inc_type, int(pick["idx"]), node_name, c, covered)
	_active_incidents.append(inc)
	incident_started.emit(inc.duplicate(true))
	emit_snapshot()


func _build_incident_dict(inc_type: String, lot_idx: int, node_name: String, center: Vector2, covered: bool) -> Dictionary:
	var id := _next_incident_id
	_next_incident_id += 1
	var is_fire := inc_type == "fire"
	return {
		"id": id,
		"type": inc_type,
		"title": "Incêndio!" if is_fire else "Assalto!",
		"lot_idx": lot_idx,
		"node_name": node_name,
		"center": center,
		"covered": covered,
		"timer": 30.0 if is_fire else 24.0,
		"max_timer": 30.0 if is_fire else 24.0,
		"auto_timer": 6.0 if is_fire else 5.0,
		"resolve_cost": 3000 if is_fire else 2000,
		"penalty_cash": 14000 if is_fire else 9000,
	}


func trigger_test_incident(inc_type: String = "") -> Dictionary:
	if buildings == null:
		return {}
	var lots: Array[Dictionary] = buildings.get_lots()
	if lots.is_empty():
		return {}
	var picked_idx := -1
	for i in range(lots.size()):
		var z: String = String(lots[i].get("zone", "residential"))
		if z in ["residential", "commercial", "industrial", "factory"] and buildings.is_lot_operational(String(lots[i]["node_name"])) and get_incident_for_lot(String(lots[i]["node_name"])).is_empty():
			picked_idx = i
			break
	if picked_idx < 0:
		return {}
	var lot: Dictionary = lots[picked_idx]
	var c: Vector2 = lot["center"]
	var t: String = inc_type if inc_type in ["fire", "robbery"] else "fire"
	if not is_incident_unlocked(t):
		return {}
	var cov: Dictionary = get_coverage_at(c)
	var covered: bool = bool(cov["fire_station"]) if t == "fire" else bool(cov["police"])
	var inc := _build_incident_dict(t, picked_idx, String(lot["node_name"]), c, covered)
	_active_incidents.append(inc)
	incident_started.emit(inc.duplicate(true))
	emit_snapshot()
	return inc.duplicate(true)


func get_active_incidents() -> Array[Dictionary]:
	return _active_incidents.duplicate(true)


func get_incident_for_lot(node_name: String) -> Dictionary:
	for inc in _active_incidents:
		if String(inc["node_name"]) == node_name:
			return inc.duplicate(true)
	return {}


func resolve_incident(incident_id: int, pay_dispatch: bool = true) -> Dictionary:
	for i in range(_active_incidents.size()):
		var inc: Dictionary = _active_incidents[i]
		if int(inc["id"]) == incident_id:
			var cost: int = int(inc["resolve_cost"]) if (pay_dispatch and not bool(inc["covered"])) else 0
			if cost > 0 and funds < cost:
				return {"ok": false, "reason": "Caixa insuficiente (precisa de R$ %d mil)." % int(cost / 1000)}
			if cost > 0:
				funds -= cost
			var resolved: Dictionary = inc.duplicate(true)
			_active_incidents.remove_at(i)
			var msg := "Incêndio controlado!" if String(inc["type"]) == "fire" else "Assalto encerrado!"
			incident_resolved.emit(resolved, "dispatched", msg)
			recalculate()
			return {"ok": true, "cost": cost, "message": msg}
	return {"ok": false, "reason": "Ocorrência já encerrada."}


func cancel_incident_for_lot(node_name: String) -> void:
	for i in range(_active_incidents.size() - 1, -1, -1):
		if String(_active_incidents[i]["node_name"]) == node_name:
			_active_incidents.remove_at(i)


func clear_incidents() -> void:
	_active_incidents.clear()
	_incident_penalty = 0.0
	_incident_cooldown = FIRST_INCIDENT_DELAY


func _mission_metrics() -> Dictionary:
	var metrics := {
		"population": population, "city_level": get_city_level(),
		"jobs": jobs, "happiness": happiness,
		"funds": funds, "net": monthly_income - monthly_upkeep,
		"education_pct": education_pct, "health_pct": health_pct,
		"safety_pct": safety_pct, "fire_cov_pct": fire_cov_pct,
		"roads": int(roads.road_count) if roads != null else 0,
		"owned_tiles": int(terrain.get_owned_tiles().size()) if terrain != null else 1,
		"regional_airport": 1 if large_projects != null and large_projects.is_operational() else 0
	}
	for zone in _service_counts.keys():
		metrics[String(zone)] = int(_service_counts[zone])
	return metrics


func get_goods_market() -> Array[Dictionary]:
	var board: Array[Dictionary] = []
	for good in INDUSTRIAL_GOODS.GOODS:
		var item: Dictionary = good.duplicate()
		var kind: String = String(item["id"])
		item["stock"] = int(_goods_stock.get(kind, 0))
		item["production"] = int(_goods_production.get(kind, 0))
		board.append(item)
	return board


func get_goods_recipe(zone: String, tier: int) -> Dictionary:
	return INDUSTRIAL_GOODS.recipe(zone, tier)


func can_afford_goods(recipe: Dictionary) -> bool:
	return INDUSTRIAL_GOODS.can_consume(_goods_stock, recipe)


func spend_goods(recipe: Dictionary) -> bool:
	if not can_afford_goods(recipe):
		return false
	for key in recipe.keys():
		var kind: String = String(key)
		_goods_stock[kind] = maxi(0, int(_goods_stock.get(kind, 0)) - int(recipe[key]))
	emit_snapshot()
	return true


func trade_good(kind: String, amount: int) -> Dictionary:
	var good: Dictionary = INDUSTRIAL_GOODS.lookup(kind)
	if good.is_empty() or amount == 0 or absi(amount) > 100:
		return {"ok": false, "reason": "Negociação inválida."}
	var current: int = int(_goods_stock.get(kind, 0))
	if amount > 0:
		if current + amount > INDUSTRIAL_GOODS.STORAGE_LIMIT:
			return {"ok": false, "reason": "Estoque cheio."}
		var cost: int = amount * int(good["buy"])
		if not can_afford(cost):
			return {"ok": false, "reason": "Caixa insuficiente."}
		funds -= cost
		_goods_stock[kind] = current + amount
	else:
		var quantity: int = -amount
		if quantity > current:
			return {"ok": false, "reason": "Estoque insuficiente."}
		_goods_stock[kind] = current - quantity
		funds += quantity * int(good["sell"])
	emit_snapshot()
	return {"ok": true, "stock": int(_goods_stock[kind]), "funds": funds}


func get_government_board() -> Array[Dictionary]:
	var board: Array[Dictionary] = []
	for raw in GOVERNMENT_POLICIES.DECISIONS:
		var decision: Dictionary = raw.duplicate(true)
		var id: String = String(decision["id"])
		decision["choice"] = String(_government_choices.get(id, ""))
		decision["unlocked"] = get_city_level() >= int(decision["level"])
		board.append(decision)
	return board


func choose_government_policy(decision_id: String, option_id: String) -> Dictionary:
	var policy: Dictionary = GOVERNMENT_POLICIES.find_decision(decision_id)
	if policy.is_empty():
		return {"ok": false, "reason": "Decisão inexistente."}
	if _government_choices.has(decision_id):
		return {"ok": false, "reason": "Esta decisão já foi tomada."}
	if get_city_level() < int(policy["level"]):
		return {"ok": false, "reason": "Desbloqueia no nível %d." % int(policy["level"])}
	var option: Dictionary = GOVERNMENT_POLICIES.find_option(policy, option_id)
	if option.is_empty():
		return {"ok": false, "reason": "Opção inválida."}
	var cost: int = int(option["cost"])
	if not can_afford(cost):
		return {"ok": false, "reason": "Caixa insuficiente: R$ %d." % cost}
	_government_choices[decision_id] = option_id
	funds -= cost
	recalculate()
	return {"ok": true, "cost": cost, "title": String(option["title"])}


func get_mission_board() -> Array[Dictionary]:
	return MISSION_CATALOG.evaluate(_mission_metrics(), _claimed_missions)


func get_future_plans() -> Array[Dictionary]:
	return MISSION_CATALOG.future_features(_mission_metrics(), _claimed_missions)


func claim_mission(mission_id: String) -> Dictionary:
	if _claimed_missions.has(mission_id):
		return {"ok": false, "reason": "Recompensa já resgatada."}
	for mission in get_mission_board():
		if String(mission["id"]) != mission_id:
			continue
		if String(mission["state"]) != "ready":
			return {"ok": false, "reason": "Missão ainda não concluída ou bloqueada."}
		# O ID e a recompensa são definidos no catálogo, nunca na interface.
		_claimed_missions.append(mission_id)
		var reward: int = int(mission["reward"])
		funds += reward
		emit_snapshot()
		mission_claimed.emit(mission.duplicate(true))
		return {"ok": true, "reward": reward, "title": String(mission["title"])}
	return {"ok": false, "reason": "Missão inexistente."}


func get_save_state() -> Dictionary:
	return {
		"funds": funds,
		"materials": materials,
		"month": month,
		"year": year,
		"tax_rate": tax_rate,
		"reached_milestones": _reached_milestones.duplicate(),
		"claimed_missions": _claimed_missions.duplicate(),
		"goods_stock": _goods_stock.duplicate(),
		"government_choices": _government_choices.duplicate(),
		"utility_network": utility_network.save_state() if utility_network != null else {},
	}


func apply_save_state(data: Dictionary) -> void:
	funds = int(data.get("funds", STARTING_FUNDS))
	materials = maxi(0, int(data.get("materials", STARTING_MATERIALS)))
	month = clampi(int(data.get("month", 1)), 1, 12)
	year = int(data.get("year", 2026))
	tax_rate = clampi(int(data.get("tax_rate", 9)), 5, 16)
	_reached_milestones.clear()
	var saved_ms = data.get("reached_milestones", [])
	if saved_ms is Array:
		for item in saved_ms:
			_reached_milestones.append(int(item))
	_government_choices = GOVERNMENT_POLICIES.sanitized_choices(data.get("government_choices", {}) if data.get("government_choices", {}) is Dictionary else {})
	var goods_saved = data.get("goods_stock", INDUSTRIAL_GOODS.START_STOCK)
	_goods_stock = INDUSTRIAL_GOODS.sanitized_stock(goods_saved if goods_saved is Dictionary else INDUSTRIAL_GOODS.START_STOCK)
	_claimed_missions.clear()
	var saved_claims = data.get("claimed_missions", [])
	if saved_claims is Array:
		for raw_id in saved_claims:
			var mission_id: String = String(raw_id)
			if MISSION_CATALOG.is_known_mission(mission_id) and not _claimed_missions.has(mission_id):
				_claimed_missions.append(mission_id)
	if utility_network != null:
		var networks = data.get("utility_network", {})
		utility_network.load_state(networks if networks is Dictionary else {})
	clear_incidents()
	recalculate()
	materials_changed.emit(materials, materials_cap)


func get_snapshot() -> Dictionary:
	var prices: Dictionary = get_mat_trade_prices()
	return {
		"funds": funds,
		"materials": materials,
		"materials_cap": materials_cap,
		"materials_prod": materials_prod,
		"materials_net": materials_net,
		"mat_buy_unit": int(prices["buy_unit"]),
		"mat_sell_unit": int(prices["sell_unit"]),
		"depot_count": depot_count,
		"city_hall_count": city_hall_count,
		"net": monthly_income - monthly_upkeep,
		"income": monthly_income,
		"upkeep": monthly_upkeep,
		"budget": _budget_breakdown.duplicate(true),
		"service_counts": _service_counts.duplicate(true),
		"airfield": large_projects.stats() if large_projects != null else {},
		"goods_stock": _goods_stock.duplicate(),
		"goods_production": _goods_production.duplicate(),
		"government_choices": _government_choices.duplicate(),
		"month": month,
		"year": year,
		"tax_rate": tax_rate,
		"tax_income_pct": tax_income_pct,
		"tax_demand_pct": tax_demand_pct,
		"tax_happiness_delta": tax_happiness_delta,
		"speed": speed,
		"population": population,
		"city_level": get_city_level(),
		"jobs": jobs,
		"power_supply": power_supply,
		"power_demand": power_demand,
		"power_contracted": power_contracted,
		"water_supply": water_supply,
		"water_demand": water_demand,
		"water_contracted": water_contracted,
		"sewer_supply": sewer_supply,
		"sewer_demand": sewer_demand,
		"sewer_contracted": sewer_contracted,
		"utility_coverage": utility_coverage.duplicate(),
		"happiness": happiness,
		"education_pct": education_pct,
		"health_pct": health_pct,
		"safety_pct": safety_pct,
		"fire_cov_pct": fire_cov_pct,
		"telecom_pct": telecom_pct,
		"transit_pct": transit_pct,
		"park_pct": park_pct,
		"incident_count": _active_incidents.size(),
		"demand_r": demand_r,
		"demand_c": demand_c,
		"demand_i": demand_i,
	}


func emit_snapshot() -> void:
	stats_changed.emit(get_snapshot())