extends SceneTree
## Industria especializada: testes em memoria, sem gravar user://.
const GOODS = preload("res://scripts/industrial_goods.gd")
const CITY_SIM = preload("res://scripts/city_sim.gd")

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("URBARYS INDUSTRY: " + message)
	quit(1)


func _run() -> void:
	for zone in ["sawmill", "concrete_plant", "steelworks"]:
		var spec: Dictionary = GOODS.FACILITIES.get(zone, {})
		if spec.is_empty():
			_fail("Tipo de fabrica ausente: " + zone)
			return
		var good: String = String(spec["good"])
		var output: Dictionary = GOODS.facility_output(zone, 1)
		var upgraded: Dictionary = GOODS.facility_output(zone, 3)
		if int(output.get(good, 0)) != int(spec["units"]) or int(upgraded.get(good, 0)) != int(spec["units"]) * 3:
			_fail("Fabricacao por nivel inconsistente: " + zone)
			return
		if not GOODS.facility_output(zone, 0).is_empty():
			_fail("Industria inoperante produziu bens: " + zone)
			return
		if int(CITY_SIM.ZONE_COSTS.get(zone, 0)) <= 0:
			_fail("Investimento em industria ausente: " + zone)
			return

	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Cena principal indisponivel")
		return
	var world: Node = scene.instantiate()
	root.add_child(world)
	await process_frame
	var houses: Node = world.get_node("Neighborhoods")
	var sim: Node = world.get_node("CitySim")
	var network: Node = world.get_node("UtilityNetwork")
	if not bool(sim.get_build_unlock("sawmill")["ok"]):
		_fail("Serraria deve ser construivel no nivel 1")
		return
	if bool(sim.get_build_unlock("concrete_plant")["ok"]) or bool(sim.get_build_unlock("steelworks")["ok"]):
		_fail("Industria avancada liberada prematuramente")
		return
	sim.set("population", 200)
	if not bool(sim.get_build_unlock("concrete_plant")["ok"]) or bool(sim.get_build_unlock("steelworks")["ok"]):
		_fail("Desbloqueio da concreteira no nivel 2 incorreto")
		return
	sim.set("population", 500)
	if not bool(sim.get_build_unlock("steelworks")["ok"]):
		_fail("Desbloqueio da siderurgica no nivel 3 incorreto")
		return
	sim.set("population", 12000)
	if sim.get_city_level() != 10:
		_fail("Progressao urbana nao atingiu o nivel 10")
		return
	sim.recalculate()

	var start: int = int(sim.get_goods_market()[0]["production"])
	if not houses.add_house(Vector3(93.0, 0.0, 91.0), 92, true, "sawmill", 1, true):
		_fail("Nao foi possivel iniciar obra da serraria")
		return
	var lot: Dictionary = houses.get_lots().back()
	var name: String = String(lot["node_name"])
	sim.recalculate()
	if int(sim.get_goods_market()[0]["production"]) != start:
		_fail("Serraria em obra gerou madeira antes de concluir")
		return
	if not houses.finish_construction(name):
		_fail("Conclusao de obra da serraria falhou")
		return
	sim.recalculate()
	if int(sim.get_snapshot()["service_counts"].get("sawmill", 0)) != 1:
		_fail("Serraria operacional nao entrou nos contadores")
		return
	# Producao especializada sem malha correspondente permanece suspensa.
	if network.nearest_installed_distance("power", Vector2(93, 91)) >= 45.0 and int(sim.get_goods_market()[0]["production"]) != start:
		_fail("Serraria desconectada produziu madeira")
		return
	sim.utility_network = null
	sim.recalculate()
	if int(sim.get_goods_market()[0]["production"]) != start + 9:
		_fail("Producao de madeira nao iniciou na simulacao de oferta plena")
		return
	var stock_before: int = int(sim.get_goods_market()[0]["stock"])
	sim._advance_month()
	var stock_after: int = int(sim.get_goods_market()[0]["stock"])
	if stock_after != mini(GOODS.STORAGE_LIMIT, stock_before + start + 9):
		_fail("Producao mensal nao foi creditada uma unica vez")
		return
	sim.utility_network = network
	sim.recalculate()
	var saved_lots: Array[Dictionary] = houses.serialize_lots()
	var saved_sim: Dictionary = sim.get_save_state()
	houses.load_serialized_lots(saved_lots)
	sim.apply_save_state(saved_sim)
	if int(sim.get_snapshot()["service_counts"].get("sawmill", 0)) != 1:
		_fail("Save/Load nao preservou a construcao especializada")
		return
	if int(sim.get_goods_market()[0]["stock"]) != stock_after:
		_fail("Save/Load nao preservou o estoque industrial")
		return
	print("URBARYS SPECIALIZED INDUSTRY PASS: serraria, concreteira, siderurgica, obra, comercio e Save v2.")
	quit(0)
