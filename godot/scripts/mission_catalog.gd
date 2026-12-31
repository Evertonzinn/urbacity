extends RefCounted
## Missões determinísticas. A verdade vem do estado operacional da cidade.
## Definições imutáveis; apenas IDs resgatados são persistidos no Save v2.

const MISSIONS := [
	{"id": "urban_foundation", "chapter": 1, "title": "Fundação urbana",
		"desc": "Estabeleça as primeiras ruas e moradias.", "reward": 3000, "requires": [],
		"goals": [{"key": "roads", "target": 3, "label": "Trechos de rua"},
			{"key": "residential", "target": 4, "label": "Residências concluídas"}]},
	{"id": "street_extension", "chapter": 1, "title": "Primeiro bairro conectado",
		"desc": "Amplie a malha viária em uma nova direção.", "reward": 5000,
		"requires": ["urban_foundation"],
		"goals": [{"key": "roads", "target": 4, "label": "Trechos de rua"}]},
	{"id": "population_growth", "chapter": 1, "title": "Novos moradores",
		"desc": "Planeje moradia suficiente para chegar a uma vila.", "reward": 6000,
		"requires": ["street_extension"],
		"goals": [{"key": "population", "target": 220, "label": "Habitantes"}]},
	{"id": "commercial_center", "chapter": 1, "title": "Comércio e empregos",
		"desc": "Faça a atividade econômica acompanhar os bairros.", "reward": 6000,
		"requires": ["population_growth"],
		"goals": [{"key": "commercial", "target": 3, "label": "Comércios concluídos"},
			{"key": "jobs", "target": 160, "label": "Empregos"}]},
	{"id": "materials_industry", "chapter": 2, "title": "Cadeia de suprimentos",
		"desc": "Construa uma fábrica e um depósito operacional.", "reward": 9000,
		"requires": ["commercial_center"],
		"goals": [{"key": "factory", "target": 1, "label": "Fábrica"},
			{"key": "materials_depot", "target": 1, "label": "Depósito"}]},
	{"id": "local_safety", "chapter": 2, "title": "Proteja os bairros",
		"desc": "Instale uma delegacia e atenda os moradores.", "reward": 10000,
		"requires": ["population_growth"],
		"goals": [{"key": "police", "target": 1, "label": "Delegacia"},
			{"key": "safety_pct", "target": 50, "label": "Cobertura policial (%)"}]},
	{"id": "basic_education", "chapter": 2, "title": "Educação para todos",
		"desc": "Garanta uma escola e cobertura educacional.", "reward": 10000,
		"requires": ["population_growth"],
		"goals": [{"key": "school", "target": 1, "label": "Escola"},
			{"key": "education_pct", "target": 40, "label": "Educação (%)"}]},
	{"id": "fire_protection", "chapter": 2, "title": "Defesa civil",
		"desc": "Cubra ao menos metade da cidade contra incêndios.", "reward": 12000,
		"requires": ["local_safety", "basic_education"],
		"goals": [{"key": "fire_station", "target": 1, "label": "Quartel de bombeiros"},
			{"key": "fire_cov_pct", "target": 50, "label": "Cobertura de incêndios (%)"}]},
	{"id": "public_health", "chapter": 2, "title": "Rede de saúde",
		"desc": "Instale a primeira unidade de saúde pública.", "reward": 12000,
		"requires": ["fire_protection"],
		"goals": [{"key": "health_center", "target": 1, "label": "Unidade de saúde"},
			{"key": "health_pct", "target": 50, "label": "Cobertura de saúde (%)"}]},
	{"id": "public_transport", "chapter": 3, "title": "Mobilidade coletiva",
		"desc": "Ligue os bairros por linhas de ônibus e ruas.", "reward": 14000,
		"requires": ["basic_education"],
		"goals": [{"key": "bus_stop", "target": 2, "label": "Paradas de ônibus"},
			{"key": "roads", "target": 6, "label": "Trechos de rua"}]},
	{"id": "regional_corridor", "chapter": 3, "title": "Plano de avenidas",
		"desc": "Expanda o território e prepare corredores de tráfego.", "reward": 12000,
		"requires": ["public_transport"],
		"goals": [{"key": "owned_tiles", "target": 2, "label": "Áreas adquiridas"},
			{"key": "roads", "target": 8, "label": "Trechos de rua"}]},
	{"id": "civic_center", "chapter": 3, "title": "Governo da cidade",
		"desc": "Instale a prefeitura quando a cidade crescer.", "reward": 16000,
		"requires": ["public_health"],
		"goals": [{"key": "city_hall", "target": 1, "label": "Prefeitura"},
			{"key": "population", "target": 1000, "label": "Habitantes"}]},
	{"id": "quality_of_life", "chapter": 4, "title": "Cidade para viver",
		"desc": "Eleve simultaneamente o bem-estar e os serviços.", "reward": 18000,
		"requires": ["civic_center"],
		"goals": [{"key": "happiness", "target": 75, "label": "Felicidade (%)"},
			{"key": "health_pct", "target": 65, "label": "Saúde (%)"},
			{"key": "safety_pct", "target": 65, "label": "Segurança (%)"},
			{"key": "fire_cov_pct", "target": 65, "label": "Bombeiros (%)"}]},
	{"id": "fiscal_stability", "chapter": 4, "title": "Finanças responsáveis",
		"desc": "Mantenha uma cidade com caixa e superávit.", "reward": 14000,
		"requires": ["materials_industry", "civic_center"],
		"goals": [{"key": "funds", "target": 250000, "label": "Caixa (R$)"},
			{"key": "net", "target": 15000, "label": "Superávit mensal (R$)"}]},
	{"id": "metro_preparation", "chapter": 4, "title": "Plano do metrô",
		"desc": "Prepare passageiros, infraestrutura e saúde para o futuro metrô.", "reward": 22000,
		"requires": ["regional_corridor", "quality_of_life"],
		"goals": [{"key": "city_level", "target": 6, "label": "Nível urbano"},
			{"key": "bus_stop", "target": 3, "label": "Paradas de ônibus"},
			{"key": "owned_tiles", "target": 3, "label": "Áreas adquiridas"},
			{"key": "health_pct", "target": 70, "label": "Saúde (%)"}]}
]

const FUTURE_FEATURES := [
	{"id": "avenues", "title": "Avenidas", "min_level": 4,
		"mission": "regional_corridor", "funds": 120000,
		"detail": "Requer nível 4, Plano de Avenidas e R$ 120 mil em caixa."},
	{"id": "metro", "title": "Metrô subterrâneo", "min_level": 6,
		"mission": "metro_preparation", "funds": 400000,
		"detail": "Requer nível 6, Plano do Metrô e R$ 400 mil em caixa."},
	{"id": "regional_airport", "title": "Aeroporto regional", "min_level": 7,
		"mission": "", "funds": 900000,
		"detail": "Construível em Vias: nível 7, 600 × 160 m em terrenos adquiridos, 90t, 18 concreto e 8 aço."},
	{"id": "international_airport", "title": "Aeroporto internacional", "min_level": 10,
		"mission": "metro_preparation", "funds": 3000000,
		"detail": "Projeto futuro: mapa maior, terminal de cargas, nível 10 e R$ 3 milhões."}
]


static func is_known_mission(mission_id: String) -> bool:
	for mission in MISSIONS:
		if String(mission["id"]) == mission_id:
			return true
	return false


static func evaluate(metrics: Dictionary, claimed: Array[String]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for definition in MISSIONS:
		var id: String = String(definition["id"])
		var all_deps := true
		var requires: Array = definition.get("requires", [])
		for prerequisite in requires:
			if not claimed.has(String(prerequisite)):
				all_deps = false
				break
		var all_goals := true
		var progress: Array[Dictionary] = []
		var goals: Array = definition["goals"]
		for target_raw in goals:
			var goal: Dictionary = target_raw
			var key: String = String(goal["key"])
			var target: int = int(goal["target"])
			var value: int = int(metrics.get(key, 0))
			if value < target:
				all_goals = false
			progress.append({
				"label": String(goal["label"]), "current": value,
				"target": target, "ok": value >= target
			})
		var state := "locked"
		if claimed.has(id):
			state = "claimed"
		elif all_deps:
			state = "ready" if all_goals else "active"
		result.append({
			"id": id, "chapter": int(definition["chapter"]),
			"title": String(definition["title"]), "desc": String(definition["desc"]),
			"reward": int(definition["reward"]), "requires": requires.duplicate(),
			"progress": progress, "state": state
		})
	return result


static func future_features(metrics: Dictionary, claimed: Array[String]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for feature in FUTURE_FEATURES:
		var mission_id: String = String(feature["mission"])
		var mission_done: bool = mission_id.is_empty() or claimed.has(mission_id)
		var level_met: bool = int(metrics.get("city_level", 1)) >= int(feature["min_level"])
		var cash_met: bool = int(metrics.get("funds", 0)) >= int(feature["funds"])
		result.append({
			"id": String(feature["id"]), "title": String(feature["title"]),
			"detail": String(feature["detail"]),
			"requirements_met": mission_done and level_met and cash_met,
			"implemented": String(feature["id"]) == "regional_airport",
			"mission_done": mission_done, "level_met": level_met, "cash_met": cash_met
		})
	return result
