extends SceneTree
## Homologacao de utilidades iniciais: concessoes pagas, obras e demolicao.
## Apenas instancia cena em memoria. Nao grava ou altera user://urbarys_save.json.
const CITY_SIM = preload("res://scripts/city_sim.gd")

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("UTILITIES: " + message)
	quit(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Cena principal indisponivel")
		return
	var world: Node = scene.instantiate()
	root.add_child(world)
	await process_frame

	var sim: Node = world.get_node("CitySim")
	var houses: Node = world.get_node("Neighborhoods")
	sim.recalculate()
	var start: Dictionary = sim.get_snapshot()
	var budget: Dictionary = start["budget"]
	var counts: Dictionary = start["service_counts"]

	if int(counts.get("industrial", 0)) != 2 or int(counts.get("power_plant", 0)) != 0 or int(counts.get("water_plant", 0)) != 0:
		_fail("Cidade inicial deveria ter industria leve, sem centrais proprias")
		return
	if int(start["power_supply"]) != CITY_SIM.CONTRACT_POWER_SUPPLY or int(start["water_supply"]) != CITY_SIM.CONTRACT_WATER_SUPPLY:
		_fail("A industria gerou recursos gratuitos ou contrato inicial esta incorreto")
		return
	if not bool(start["power_contracted"]) or not bool(start["water_contracted"]):
		_fail("Contratos iniciais nao estao ativos")
		return
	if int(budget.get("up_power_contract", 0)) != CITY_SIM.CONTRACT_POWER_MONTHLY or int(budget.get("up_water_contract", 0)) != CITY_SIM.CONTRACT_WATER_MONTHLY:
		_fail("Cobranca inicial dos contratos ausente no orcamento")
		return
	if int(start["power_supply"]) < int(start["power_demand"]) or int(start["water_supply"]) < int(start["water_demand"]):
		_fail("Contrato inicial nao suporta o bairro sem construir nada")
		return
	if not bool(sim.get_build_unlock("power_plant")["ok"]) or not bool(sim.get_build_unlock("water_plant")["ok"]):
		_fail("Energia e agua devem estar liberadas no Nivel 1")
		return
	var total_price: int = int(sim.get_zone_cost("power_plant")) + int(sim.get_zone_cost("water_plant"))
	if total_price >= int(sim.get("funds")):
		_fail("Capital inicial nao permite instalar ambas as centrais")
		return
	var initial_materials: int = int(sim.get("materials"))
	var total_materials: int = int(sim.get_material_cost("power_plant")) + int(sim.get_material_cost("water_plant"))
	if total_materials > initial_materials:
		_fail("Materiais iniciais insuficientes para ambas centrais")
		return

	if not houses.add_house(Vector3(91.0, 0.0, 91.0), 71, true, "water_plant", 1, true):
		_fail("Nao foi possivel iniciar construcao da estacao de agua")
		return
	var water_lots: Array[Dictionary] = houses.get_lots()
	var water_name: String = String(water_lots.back()["node_name"])
	sim.recalculate()
	if not bool(sim.get_snapshot()["water_contracted"]) or int(sim.get("water_supply")) != CITY_SIM.CONTRACT_WATER_SUPPLY:
		_fail("Obra de agua cancelou o contrato antes de concluir")
		return
	if not houses.finish_construction(water_name):
		_fail("Estacao de agua nao concluiu")
		return
	sim.recalculate()
	var with_water: Dictionary = sim.get_snapshot()
	if bool(with_water["water_contracted"]) or int(with_water["water_supply"]) != CITY_SIM.WATER_PLANT_OUTPUT:
		_fail("Agua propria nao substituiu corretamente o contrato")
		return
	if int(with_water["budget"]["up_water_contract"]) != 0 or not bool(with_water["power_contracted"]):
		_fail("Conclusao da estacao alterou o contrato errado")
		return

	if not houses.add_house(Vector3(91.0, 0.0, -91.0), 72, true, "power_plant", 1, true):
		_fail("Nao foi possivel iniciar construcao da usina")
		return
	var power_lots: Array[Dictionary] = houses.get_lots()
	var power_name: String = String(power_lots.back()["node_name"])
	sim.recalculate()
	if not bool(sim.get_snapshot()["power_contracted"]):
		_fail("Obra de energia encerrou o contrato antes da entrega")
		return
	if not houses.finish_construction(power_name):
		_fail("Usina nao concluiu")
		return
	sim.recalculate()
	var own: Dictionary = sim.get_snapshot()
	if bool(own["power_contracted"]) or bool(own["water_contracted"]):
		_fail("Contratos permaneceram ativos com producao propria")
		return
	if int(own["power_supply"]) != CITY_SIM.POWER_PLANT_OUTPUT or int(own["water_supply"]) != CITY_SIM.WATER_PLANT_OUTPUT:
		_fail("Centrais operacionais nao geraram as capacidades previstas")
		return
	if int(own["budget"]["up_power_contract"]) != 0 or int(own["budget"]["up_water_contract"]) != 0:
		_fail("Contratos continuam sendo cobrados apos cancelamento")
		return

	var before_demolition: Array[Dictionary] = houses.get_lots()
	var index_to_remove := -1
	for i in range(before_demolition.size()):
		if String(before_demolition[i]["node_name"]) == power_name:
			index_to_remove = i
			break
	if index_to_remove < 0 or houses.remove_lot(index_to_remove).is_empty():
		_fail("Nao foi possivel demolir a usina de teste")
		return
	sim.recalculate()
	var after_demolition: Dictionary = sim.get_snapshot()
	if not bool(after_demolition["power_contracted"]) or int(after_demolition["power_supply"]) != CITY_SIM.CONTRACT_POWER_SUPPLY:
		_fail("Demolicao deveria reativar o contrato de energia")
		return
	if bool(after_demolition["water_contracted"]) or int(after_demolition["water_supply"]) != CITY_SIM.WATER_PLANT_OUTPUT:
		_fail("Demolicao de energia alterou a rede de agua")
		return

	print("URBARYS UTILITIES PASS: contratos pagos, industria sem geracao, obras, centrais, cancelamento e demolicao.")
	quit(0)
