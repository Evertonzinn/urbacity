extends RefCounted
## Políticas governamentais: escolhas fixas e efeitos explícitos.
const DECISIONS := [
	{"id": "water_policy", "title": "Abastecimento e saneamento",
	 "description": "Defina a prioridade do orçamento hídrico da cidade.",
	 "level": 1,
	 "options": [
		{"id": "emergency", "title": "Reserva de emergência", "cost": 22000,
		 "income_pct": 0, "upkeep": 1900, "happiness": 4},
		{"id": "maintenance", "title": "Manutenção preventiva", "cost": 38000,
		 "income_pct": 0, "upkeep": 500, "happiness": 7},
		{"id": "economy", "title": "Contrato econômico", "cost": 9000,
		 "income_pct": 0, "upkeep": -1300, "happiness": -3}
	]},
	{"id": "industrial_policy", "title": "Desenvolvimento industrial",
	 "description": "Escolha o perfil econômico dos investimentos municipais.",
	 "level": 2,
	 "options": [
		{"id": "incentives", "title": "Incentivos a empresas", "cost": 32000,
		 "income_pct": 8, "upkeep": 3200, "happiness": -2},
		{"id": "sustainable", "title": "Indústria sustentável", "cost": 45000,
		 "income_pct": 4, "upkeep": 1800, "happiness": 5},
		{"id": "neutral", "title": "Controle de despesas", "cost": 12000,
		 "income_pct": 2, "upkeep": -600, "happiness": 0}
	]},
	{"id": "mobility_policy", "title": "Transporte e mobilidade",
	 "description": "Determine a política de transporte urbano.",
	 "level": 3,
	 "options": [
		{"id": "buses", "title": "Subsidiar ônibus", "cost": 35000,
		 "income_pct": 2, "upkeep": 2200, "happiness": 7},
		{"id": "streets", "title": "Manter corredores viários", "cost": 24000,
		 "income_pct": 4, "upkeep": 1100, "happiness": 3},
		{"id": "saving", "title": "Priorizar o equilíbrio fiscal", "cost": 6000,
		 "income_pct": 0, "upkeep": -900, "happiness": -2}
	]}
]

static func find_decision(id: String) -> Dictionary:
	for decision in DECISIONS:
		if String(decision["id"]) == id:
			return decision
	return {}

static func find_option(decision: Dictionary, option_id: String) -> Dictionary:
	for option in decision.get("options", []):
		if String(option["id"]) == option_id:
			return option
	return {}

static func sanitized_choices(raw: Dictionary) -> Dictionary:
	var choices := {}
	for key in raw.keys():
		var decision: Dictionary = find_decision(String(key))
		if decision.is_empty():
			continue
		if not find_option(decision, String(raw[key])).is_empty():
			choices[String(key)] = String(raw[key])
	return choices

static func modifiers(choices: Dictionary) -> Dictionary:
	var results := {"income_pct": 0, "upkeep": 0, "happiness": 0}
	for decision in DECISIONS:
		var id: String = String(decision["id"])
		if not choices.has(id):
			continue
		var option: Dictionary = find_option(decision, String(choices[id]))
		if option.is_empty():
			continue
		for key in results.keys():
			results[key] = int(results[key]) + int(option.get(key, 0))
	return results
