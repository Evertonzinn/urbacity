extends Node
## Simulação urbana leve e determinística (R/C/I, energia, água, impostos, marcos e save).

signal stats_changed(snapshot: Dictionary)
signal milestone_reached(title: String, reward: int)

enum Speed { PAUSE = 0, NORMAL = 1, FAST = 2, ULTRA = 3 }

const MONTH_SECONDS := 6.0
const ROAD_COST := 5000
const ZONE_COSTS := {
	"residential": 10000,
	"commercial": 14000,
	"industrial": 18000,
}
const BASE_POWER_SUPPLY := 420
const BASE_WATER_SUPPLY := 420
const MILESTONES := [
	{"pop": 250, "title": "Vila Estruturada", "reward": 40000},
	{"pop": 500, "title": "Bairro em Expansão", "reward": 75000},
	{"pop": 1000, "title": "Centro Urbano", "reward": 140000},
	{"pop": 2000, "title": "Metrópole Regional", "reward": 250000},
]

var buildings
var roads

var funds := 280000
var month := 1
var year := 2026
var tax_rate := 9
var speed := Speed.NORMAL

var population := 0
var jobs := 0
var power_supply := BASE_POWER_SUPPLY
var power_demand := 0
var water_supply := BASE_WATER_SUPPLY
var water_demand := 0
var happiness := 82
var demand_r := 0.65
var demand_c := 0.50
var demand_i := 0.45
var monthly_income := 0
var monthly_upkeep := 0

var _month_timer := 0.0
var _reached_milestones: Array[int] = []


func _ready() -> void:
	recalculate()


func _process(delta: float) -> void:
	if speed == Speed.PAUSE:
		return
	var mult := 1.0
	if speed == Speed.FAST:
		mult = 2.0
	elif speed == Speed.ULTRA:
		mult = 4.0
	_month_timer += delta * mult
	if _month_timer >= MONTH_SECONDS:
		_month_timer -= MONTH_SECONDS
		_advance_month()


func set_speed(new_speed: int) -> void:
	speed = clampi(new_speed, Speed.PAUSE, Speed.ULTRA)
	emit_snapshot()


func toggle_pause() -> void:
	set_speed(Speed.NORMAL if speed == Speed.PAUSE else Speed.PAUSE)


func set_tax_rate(rate: int) -> void:
	tax_rate = clampi(rate, 5, 16)
	recalculate()


func get_zone_cost(zone: String) -> int:
	return int(ZONE_COSTS.get(zone, 10000))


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


func recalculate() -> void:
	if buildings == null:
		return
	var lots: Array[Dictionary] = buildings.get_lots()
	var res_cap := 0
	var com_jobs := 0
	var ind_jobs := 0
	var p_sup := BASE_POWER_SUPPLY
	var w_sup := BASE_WATER_SUPPLY
	var p_dem := 0
	var w_dem := 0

	for lot in lots:
		var lvl: int = int(lot.get("level", 1))
		var z: String = String(lot.get("zone", "residential"))
		match z:
			"residential":
				res_cap += 24 * lvl
				p_dem += 14 * lvl
				w_dem += 16 * lvl
			"commercial":
				com_jobs += 18 * lvl
				p_dem += 22 * lvl
				w_dem += 14 * lvl
			"industrial":
				ind_jobs += 20 * lvl
				p_sup += 180 * lvl
				w_sup += 180 * lvl
				p_dem += 10 * lvl
				w_dem += 10 * lvl

	var power_ok: float = 1.0 if p_sup >= p_dem else clampf(float(p_sup) / maxf(float(p_dem), 1.0), 0.25, 1.0)
	var water_ok: float = 1.0 if w_sup >= w_dem else clampf(float(w_sup) / maxf(float(w_dem), 1.0), 0.25, 1.0)
	var tax_penalty: float = clampf(float(tax_rate - 9) * 3.5, -10.0, 28.0)

	happiness = clampi(int(roundf((power_ok * 45.0 + water_ok * 45.0 + 10.0) - tax_penalty)), 12, 100)
	population = int(roundf(float(res_cap) * clampf(float(happiness) / 78.0, 0.45, 1.15)))
	jobs = com_jobs + ind_jobs
	power_supply = p_sup
	power_demand = p_dem
	water_supply = w_sup
	water_demand = w_dem

	# Demanda R/C/I equilibrada pela razão habitantes × empregos e impostos
	var tax_factor: float = clampf(1.0 - float(tax_rate - 9) * 0.06, 0.45, 1.35)
	demand_r = clampf(((float(jobs) * 1.15 - float(population) * 0.65) / maxf(float(population + 120), 120.0) + 0.55) * tax_factor, 0.08, 1.0)
	demand_c = clampf(((float(population) * 0.55 - float(com_jobs)) / maxf(float(population + 100), 100.0) + 0.45) * tax_factor, 0.08, 1.0)
	var util_pressure: float = 0.55 if (p_sup < p_dem + 120 or w_sup < w_dem + 120) else 0.12
	demand_i = clampf((0.35 + util_pressure) * tax_factor, 0.10, 1.0)

	var road_cnt: int = int(roads.road_count) if roads != null else 0
	var tax_mult: float = float(tax_rate) / 9.0
	monthly_income = int(roundf((float(population) * 42.0 + float(com_jobs) * 65.0 + float(ind_jobs) * 52.0) * tax_mult))
	monthly_upkeep = road_cnt * 420 + lots.size() * 260
	emit_snapshot()


func _advance_month() -> void:
	recalculate()
	funds += (monthly_income - monthly_upkeep)
	month += 1
	if month > 12:
		month = 1
		year += 1

	# Marcos de crescimento
	for i in range(MILESTONES.size()):
		if _reached_milestones.has(i):
			continue
		var m: Dictionary = MILESTONES[i]
		if population >= int(m["pop"]):
			_reached_milestones.append(i)
			funds += int(m["reward"])
			milestone_reached.emit(String(m["title"]), int(m["reward"]))

	emit_snapshot()


func get_save_state() -> Dictionary:
	return {
		"funds": funds,
		"month": month,
		"year": year,
		"tax_rate": tax_rate,
		"reached_milestones": _reached_milestones.duplicate(),
	}


func apply_save_state(data: Dictionary) -> void:
	funds = int(data.get("funds", 280000))
	month = clampi(int(data.get("month", 1)), 1, 12)
	year = int(data.get("year", 2026))
	tax_rate = clampi(int(data.get("tax_rate", 9)), 5, 16)
	_reached_milestones.clear()
	var saved_ms = data.get("reached_milestones", [])
	if saved_ms is Array:
		for item in saved_ms:
			_reached_milestones.append(int(item))
	recalculate()


func get_snapshot() -> Dictionary:
	return {
		"funds": funds,
		"net": monthly_income - monthly_upkeep,
		"income": monthly_income,
		"upkeep": monthly_upkeep,
		"month": month,
		"year": year,
		"tax_rate": tax_rate,
		"speed": speed,
		"population": population,
		"jobs": jobs,
		"power_supply": power_supply,
		"power_demand": power_demand,
		"water_supply": water_supply,
		"water_demand": water_demand,
		"happiness": happiness,
		"demand_r": demand_r,
		"demand_c": demand_c,
		"demand_i": demand_i,
	}


func emit_snapshot() -> void:
	stats_changed.emit(get_snapshot())