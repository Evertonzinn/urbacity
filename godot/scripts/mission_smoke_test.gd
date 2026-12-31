extends SceneTree
## Teste de missões: invariantes, dependências e persistência.
## Não usa nem modifica saves locais.
const CATALOG = preload("res://scripts/mission_catalog.gd")
const SAVE_CODEC = preload("res://scripts/city_save_codec.gd")

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("MISSIONS: " + message)
	quit(1)


func _lookup(board: Array[Dictionary], target_id: String) -> Dictionary:
	for entry in board:
		if String(entry["id"]) == target_id:
			return entry
	return {}


func _run() -> void:
	var fixture := {
		"roads": 8, "residential": 6, "commercial": 4, "industrial": 2,
		"population": 450, "jobs": 250, "factory": 1, "materials_depot": 1,
		"owned_tiles": 3, "city_level": 3, "funds": 400000,
		"education_pct": 80, "health_pct": 80, "safety_pct": 80,
		"fire_cov_pct": 80, "happiness": 90, "bus_stop": 3, "net": 18000
	}
	var none: Array[String] = []
	var board: Array[Dictionary] = CATALOG.evaluate(fixture, none)
	if board.size() != 15:
		_fail("Catálogo deve conter 15 missões")
		return
	if String(_lookup(board, "urban_foundation").get("state")) != "ready":
		_fail("Primeira missão deveria estar pronta")
		return
	if String(_lookup(board, "street_extension").get("state")) != "locked":
		_fail("Missão dependente foi liberada sem conclusão")
		return
	var claimed: Array[String] = ["urban_foundation"]
	board = CATALOG.evaluate(fixture, claimed)
	if String(_lookup(board, "street_extension").get("state")) != "ready":
		_fail("Dependência concluída não desbloqueou missão")
		return
	if String(_lookup(board, "urban_foundation").get("state")) != "claimed":
		_fail("Concluída não permanece marcada")
		return
	if CATALOG.is_known_mission("recompensa_falsa"):
		_fail("Catálogo aceitou missão desconhecida")
		return
	var future: Array[Dictionary] = CATALOG.future_features(fixture, claimed)
	if future.size() != 4 or bool(future[0]["implemented"]) or bool(future[1]["implemented"]) or not bool(future[2]["implemented"]) or bool(future[3]["implemented"]):
		_fail("Apenas o aeroporto regional deve ser construível nesta etapa")
		return
	if bool(future[0]["requirements_met"]) or bool(future[1]["requirements_met"]):
		_fail("Pré-requisito futuro ignorou missões concluídas")
		return
	var approved_claims: Array[String] = ["regional_corridor", "metro_preparation"]
	fixture["city_level"] = 6
	future = CATALOG.future_features(fixture, approved_claims)
	if not bool(future[0]["requirements_met"]) or not bool(future[1]["requirements_met"]):
		_fail("Requisitos futuros não reconhecidos ao completar progresso")
		return
	if bool(future[0]["implemented"]) or bool(future[1]["implemented"]):
		_fail("Avenidas/metrô foram apresentados como implementados")
		return

	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("Cena principal indisponível")
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	await process_frame
	var sim: Node = world.get_node("CitySim")
	var first: Dictionary = _lookup(sim.get_mission_board(), "urban_foundation")
	if first.is_empty() or String(first["state"]) != "ready":
		_fail("Fundação urbana deve estar pronta no bairro inicial")
		return
	var previous_funds: int = int(sim.get("funds"))
	var result: Dictionary = sim.claim_mission("urban_foundation")
	if not bool(result.get("ok", false)):
		_fail("Resgate inicial falhou")
		return
	if int(sim.get("funds")) != previous_funds + 3000:
		_fail("Recompensa de missão foi calculada incorretamente")
		return
	var duplicate: Dictionary = sim.claim_mission("urban_foundation")
	if bool(duplicate.get("ok", false)) or int(sim.get("funds")) != previous_funds + 3000:
		_fail("Resgate duplicado gerou dinheiro")
		return
	if bool(sim.claim_mission("metro_preparation").get("ok", false)):
		_fail("Missão bloqueada permitiu resgate")
		return
	var saved: Dictionary = sim.get_save_state()
	if not (saved.get("claimed_missions", null) is Array):
		_fail("Save v2 não contém IDs das missões")
		return
	var payload: Dictionary = SAVE_CODEC.build_payload(world.get_node("WorldTerrain"),
			world.get_node("RoadNetwork"), world.get_node("Neighborhoods"), sim)
	var decoded: Dictionary = SAVE_CODEC.parse_payload(JSON.stringify(payload))
	if decoded.is_empty() or not (decoded["sim"] is Dictionary):
		_fail("Roundtrip completo do Save v2 falhou")
		return
	sim.apply_save_state(decoded["sim"])
	if String(_lookup(sim.get_mission_board(), "urban_foundation")["state"]) != "claimed":
		_fail("Missão resgatada foi perdida após carregar")
		return
	if bool(sim.claim_mission("urban_foundation").get("ok", false)):
		_fail("Save/Load permitiu resgatar novamente")
		return
	if int(sim.get("funds")) != previous_funds + 3000:
		_fail("Save/Load alterou o dinheiro da missão")
		return
	print("URBARYS MISSIONS PASS: 15 objetivos, dependências, recompensas únicas, save e futuros bloqueios.")
	quit(0)
