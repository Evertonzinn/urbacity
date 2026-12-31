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
