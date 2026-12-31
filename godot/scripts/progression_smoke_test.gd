extends SceneTree
const CITY_SIM_SCRIPT = preload("res://scripts/city_sim.gd")
## Escopo: custo, desbloqueios, demolição viária e atendimento de saúde.
## Execução: Godot headless --script res://scripts/progression_smoke_test.gd

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("PROGRESSION: " + message)
	quit(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Cena principal não encontrada")
		return
	var world: Node = scene.instantiate()
	root.add_child(world)
	await process_frame

	var roads: Node = world.get_node("RoadNetwork")
	var houses: Node = world.get_node("Neighborhoods")
	var sim: Node = world.get_node("CitySim")
	if int(roads.get("road_count")) != 3:
		_fail("Mapa inicial deveria conter 3 vias")
		return
	if int(CITY_SIM_SCRIPT.ROAD_COST) < 10000:
		_fail("Custo de via não foi recalibrado")
		return
	if float(CITY_SIM_SCRIPT.MONTH_SECONDS) < 10.0:
		_fail("Tempo de simulação mensal excessivamente acelerado")
		return
	if int(sim.get("monthly_income")) >= 80000:
		_fail("Receita passiva inicial continua alta demais")
		return
	sim.set("population", 0)
	if not bool(sim.get_build_unlock("power_plant")["ok"]):
		_fail("Energia é infraestrutura básica: usina bloqueada no nível 1")
		return
	if sim.is_incident_unlocked("fire") or sim.is_incident_unlocked("robbery"):
		_fail("Cidade nível 1 não deve sofrer ocorrências sem serviços de resposta")
		return
	sim._update_incidents(180.0)
	if not sim.get_active_incidents().is_empty():
		_fail("Ocorrências aleatórias surgiram no nível 1")
		return
	if not sim.trigger_test_incident("fire").is_empty() or not sim.trigger_test_incident("robbery").is_empty():
		_fail("Geração direta de incidentes ignorou restrição do nível 1")
		return
	if bool(sim.get_build_unlock("school")["ok"]):
		_fail("Escola liberada prematuramente")
		return
	sim.set("population", 200)
	if not sim.is_incident_unlocked("robbery") or sim.is_incident_unlocked("fire"):
		_fail("Nível 2 só deve permitir assaltos, não incêndios")
		return
	if not sim.trigger_test_incident("fire").is_empty():
		_fail("Incêndio gerado antes do desbloqueio dos bombeiros")
		return
	var robbery: Dictionary = sim.trigger_test_incident("robbery")
	if robbery.is_empty() or String(robbery["type"]) != "robbery":
		_fail("Assalto não foi permitido no nível 2")
		return
	sim.clear_incidents()
	for trial in range(4):
		sim._update_incidents(120.0)
		for active in sim.get_active_incidents():
			if String(active["type"]) == "fire":
				_fail("Gerador aleatório criou incêndio com bombeiros bloqueados")
				return
		sim.clear_incidents()
	if not bool(sim.get_build_unlock("school")["ok"]):
		_fail("Escola não desbloqueou no nível 2")
		return
	if bool(sim.get_build_unlock("fire_station")["ok"]):
		_fail("Bombeiros devem exigir nível 3")
		return
	sim.set("population", 500)
	if not sim.is_incident_unlocked("fire"):
		_fail("Incêndios deveriam ser possíveis a partir do nível 3")
		return
	var fire: Dictionary = sim.trigger_test_incident("fire")
	if fire.is_empty() or String(fire["type"]) != "fire":
		_fail("Incêndio não foi permitido no nível 3")
		return
	sim.clear_incidents()
	if not bool(sim.get_build_unlock("health_center")["ok"]):
		_fail("Saúde deveria desbloquear no nível 3")
		return
	if bool(sim.get_upgrade_unlock("residential", 3)["ok"]):
		_fail("Tier 3 deve exigir nível urbano 5")
		return

	sim.recalculate()
	var before_health: int = int(sim.get("health_pct"))
	if not houses.add_house(Vector3(91.0, 0.0, 91.0), 41, true, "health_center", 1, false):
		_fail("Não foi possível cadastrar unidade de saúde")
		return
	sim.recalculate()
	if int(sim.get("health_pct")) <= before_health:
		_fail("Saúde não altera cobertura após construção")
		return

	var candidate: int = roads.find_segment_at(Vector3(-60.0, 0.0, 0.0))
	if candidate < 0:
		_fail("Trecho de via não encontrado para demolição")
		return
	var before_count: int = int(roads.get("road_count"))
	var removed: Dictionary = roads.demolish_segment(candidate)
	if removed.is_empty() or int(roads.get("road_count")) != before_count - 1:
		_fail("Remoção de trecho não atualiza quantidade de ruas")
		return
	if roads.find_segment_at(Vector3(-60.0, 0.0, 0.0)) >= 0:
		_fail("Segmento demolido ainda está selecionável")
		return
	if int(sim.get_road_demolition_cost()) <= 0:
		_fail("Demolição não pode ser gratuita")
		return
	print("URBARYS PROGRESSION PASS: energia Nv1, incidentes Nv2/Nv3, custos, saúde e demolição de rua.")
	quit(0)
