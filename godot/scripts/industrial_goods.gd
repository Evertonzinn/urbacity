extends RefCounted
## Itens industriais separados do material generico legado.
## A compra sempre custa mais que a venda, inclusive com beneficios de cidade.
const GOODS := [
	{"id": "wood", "title": "Madeira", "buy": 500, "sell": 325},
	{"id": "concrete", "title": "Concreto", "buy": 850, "sell": 550},
	{"id": "steel", "title": "Aço", "buy": 1400, "sell": 900}
]
const START_STOCK := {"wood": 18, "concrete": 12, "steel": 6}
const STORAGE_LIMIT := 120
# Produção de bens especializados por instalação operacional (por mês e tier).
# Factory legada continua operando para compatibilidade com saves anteriores.
const FACILITIES := {
	"sawmill": {"good": "wood", "units": 9, "name": "Serraria", "min_level": 1},
	"concrete_plant": {"good": "concrete", "units": 7, "name": "Concreteira", "min_level": 2},
	"steelworks": {"good": "steel", "units": 5, "name": "Siderúrgica", "min_level": 3},
}

static func facility_output(zone: String, tier: int) -> Dictionary:
	var spec: Dictionary = FACILITIES.get(zone, {})
	if spec.is_empty() or tier <= 0:
		return {}
	return {String(spec["good"]): int(spec["units"]) * clampi(tier, 1, 3)}




static func lookup(kind: String) -> Dictionary:
	for good in GOODS:
		if String(good["id"]) == kind:
			return good
	return {}

static func sanitized_stock(raw: Dictionary) -> Dictionary:
	var result := {}
	for good in GOODS:
		var kind: String = String(good["id"])
		result[kind] = clampi(int(raw.get(kind, 0)), 0, STORAGE_LIMIT)
	return result

static func recipe(zone: String, next_tier: int) -> Dictionary:
	var tier: int = clampi(next_tier, 1, 3)
	if zone == "residential":
		return {"wood": 2 * tier, "concrete": maxi(0, tier - 1) * 2, "steel": maxi(0, tier - 2)}
	if zone == "commercial":
		return {"wood": 1, "concrete": 2 * tier, "steel": maxi(0, tier - 1) * 2}
	if zone == "industrial":
		return {"wood": 1, "concrete": 2 * tier, "steel": maxi(0, tier - 1) * 2}
	return {}

static func can_consume(stock: Dictionary, costs: Dictionary) -> bool:
	for kind in costs.keys():
		if int(stock.get(kind, 0)) < int(costs[kind]):
			return false
	return true
