extends SceneTree
## Redes reais e contratos: teste isolado, nunca grava save.
const CITY_SIM = preload("res://scripts/city_sim.gd")

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("UTILITY NETWORK: " + message)
	quit(1)


func _new_lot(houses: Node, position: Vector3, zone: String, style: int) -> String:
	if not houses.add_house(position, style, true, zone, 1, true):
		return ""
	var lots: Array[Dictionary] = houses.get_lots()
	return String(lots.back()["node_name"])


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Cena do jogo ausente")
		return
	var world: Node = scene.instantiate()
	root.add_child(world)
	await process_frame
	var sim: Node = world.get_node("CitySim")
	var houses: Node = world.get_node("Neighborhoods")
	var roads: Node = world.get_node("RoadNetwork")
	var network: Node = world.get_node("UtilityNetwork")
	var initial: Dictionary = sim.get_snapshot()
	var counts: Dictionary = initial["service_counts"]

	if int(counts["industrial"]) != 2 or int(counts["power_plant"]) != 0 or int(counts["water_plant"]) != 0:
		_fail("Cenário inicial inesperado")
		return
	if int(initial["power_supply"]) != CITY_SIM.CONTRACT_POWER_SUPPLY or int(initial["water_supply"]) != CITY_SIM.CONTRACT_WATER_SUPPLY or int(initial["sewer_supply"]) != CITY_SIM.CONTRACT_SEWER_SUPPLY:
		_fail("Concessões iniciais não forneceram a capacidade contratada")
		return
	if float(initial["utility_coverage"]["power"]) < 0.95 or float(initial["utility_coverage"]["water"]) < 0.95 or float(initial["utility_coverage"]["sewer"]) < 0.95:
		_fail("O bairro inicial não está ligado às redes legadas")
		return
	if int(initial["budget"]["up_power_contract"]) != CITY_SIM.CONTRACT_POWER_MONTHLY or int(initial["budget"]["up_water_contract"]) != CITY_SIM.CONTRACT_WATER_MONTHLY or int(initial["budget"]["up_sewer_contract"]) != CITY_SIM.CONTRACT_SEWER_MONTHLY:
		_fail("Contratos iniciais não estão no orçamento")
		return
	if not sim.get_build_unlock("sewage_plant")["ok"]:
		_fail("Tratamento de esgoto deveria estar liberado no nível 1")
		return
	if CITY_SIM.STARTING_FUNDS < 420000 or CITY_SIM.ECONOMY_INCOME_MULTIPLIER < 0.5:
		_fail("O balanceamento financeiro continua excessivamente restritivo")
		return
	if network.installed_profiles("water").size() != 3:
		_fail("Redes legadas ausentes")
		return
	if network.install("water", 0)["ok"]:
		_fail("Instalação duplicada foi aceita")
		return

	var water_name: String = _new_lot(houses, Vector3(32, 0, -42), "water_plant", 71)
	if water_name.is_empty():
		_fail("Não foi possível criar estação de água")
		return
	sim.recalculate()
	if not bool(sim.get_snapshot()["water_contracted"]):
		_fail("Obra cancelou contrato antecipadamente")
		return
	if not houses.finish_construction(water_name):
		_fail("Conclusão da estação de água falhou")
		return
	sim.recalculate()
	if bool(sim.get_snapshot()["water_contracted"]) or int(sim.get_snapshot()["water_supply"]) != CITY_SIM.WATER_PLANT_OUTPUT:
		_fail("Estação concluída não substituiu o fornecimento contratado")
		return

	var power_name: String = _new_lot(houses, Vector3(32, 0, 42), "power_plant", 72)
	if power_name.is_empty() or not houses.finish_construction(power_name):
		_fail("Usina de energia não pôde ser concluída")
		return
	sim.recalculate()
	if bool(sim.get_snapshot()["power_contracted"]):
		_fail("Usina conectada não encerrou contrato de energia")
		return

	var sewer_name: String = _new_lot(houses, Vector3(58, 0, -42), "sewage_plant", 73)
	if sewer_name.is_empty() or not houses.finish_construction(sewer_name):
		_fail("Tratamento de esgoto não pôde ser concluído")
		return
	sim.recalculate()
	var own: Dictionary = sim.get_snapshot()
	if bool(own["sewer_contracted"]) or int(own["sewer_supply"]) != CITY_SIM.SEWAGE_PLANT_OUTPUT:
		_fail("Tratamento próprio não substituiu contrato de esgoto")
		return
	if int(own["budget"]["up_power_contract"]) != 0 or int(own["budget"]["up_water_contract"]) != 0 or int(own["budget"]["up_sewer_contract"]) != 0:
		_fail("Contratos encerrados continuam cobrados")
		return

	var saved: Dictionary = sim.get_save_state()
	if not (saved.get("utility_network", null) is Dictionary):
		_fail("Save não guarda as redes")
		return
	if (saved["utility_network"]["power"] as Array).size() != 3:
		_fail("Save não contém três dutos iniciais")
		return
	# A ausência de dados representa save v2 legado, nunca cria dutos em ruas novas.
	network.load_state({})
	if network.installed_profiles("sewer").size() != 3:
		_fail("A migração automática do save legado perdeu as três redes iniciais")
		return
	sim.apply_save_state(saved)
	if int(sim.get_snapshot()["sewer_supply"]) != CITY_SIM.SEWAGE_PLANT_OUTPUT:
		_fail("Save/Load não preservou a topologia do saneamento")
		return

	var profiles: Array[Dictionary] = roads.get_profiles()
	if not network.is_installed("power", profiles[0]):
		_fail("Duto de energia original ausente")
		return
	if roads.demolish_segment(0).is_empty():
		_fail("Demolição da via não ocorreu")
		return
	network.sync_roads()
	if network.installed_profiles("power").size() != 2:
		_fail("Demolição não removeu dutos associados")
		return
	sim.recalculate()
	var disconnected: Dictionary = sim.get_snapshot()
	if not bool(disconnected["power_contracted"]) or int(disconnected["budget"]["up_power_contract"]) != CITY_SIM.CONTRACT_POWER_MONTHLY:
		_fail("Malha separada deve reativar o contrato da rede municipal isolada")
		return
	if int(disconnected["power_supply"]) != CITY_SIM.POWER_PLANT_OUTPUT + CITY_SIM.CONTRACT_POWER_SUPPLY:
		_fail("Componentes separados não preservaram as duas fontes independentes")
		return

	print("URBARYS UTILITY NETWORK PASS: concessões, tubulações, centrais, saneamento, save e demolição.")
	quit(0)
