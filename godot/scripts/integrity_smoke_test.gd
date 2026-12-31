extends SceneTree
## Execute: godot --headless --path godot --script res://scripts/integrity_smoke_test.gd
const MARKET = preload("res://scripts/material_market.gd")

func _initialize() -> void:
	call_deferred("_run")


func fail(message: String) -> void:
	push_error("INTEGRITY: " + message)
	quit(1)


func _run() -> void:
	for tier in range(0, 4):
		for hall in [0, 1]:
			var market: Dictionary = MARKET.prices(tier, hall, 250, 210)
			if int(market["sell_unit"]) >= int(market["buy_unit"]):
				fail("Arbitragem com deposito %d prefeitura %d" % [tier, hall])
				return

	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		fail("Cena indisponivel")
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	await process_frame
	var houses: Variant = world.get_node("Neighborhoods")
	var sim: Variant = world.get_node("CitySim")
	var original_production: int = int(sim.get("materials_prod"))
	var original_population: int = int(sim.get("population"))

	var vacant := Vector3(93.0, 0.0, 91.0)
	if not houses.add_house(vacant, 84, true, "factory", 1, true):
		fail("Nao foi possivel cadastrar fabrica de teste")
		return
	var factory_lots: Array[Dictionary] = houses.get_lots()
	var factory_name: String = String(factory_lots.back()["node_name"])
	if houses.is_lot_operational(factory_name):
		fail("Fabrica em obras exposta como operacional")
		return
	sim.recalculate()
	if int(sim.get("materials_prod")) != original_production:
		fail("Fabrica gera materiais antes da entrega")
		return
	if not houses.finish_construction(factory_name):
		fail("Fabrica nao pode ser concluida")
		return
	if not houses.is_lot_operational(factory_name):
		fail("Lookup nao liberou a fabrica concluida")
		return
	if houses.finish_construction(factory_name):
		fail("Conclusao duplicada foi aceita")
		return
	sim.recalculate()
	if int(sim.get("materials_prod")) <= original_production:
		fail("Fabrica concluida nao produz")
		return

	if not houses.upgrade_lot(0, true):
		fail("Reforma nao iniciou")
		return
	sim.recalculate()
	if int(sim.get("population")) != original_population:
		fail("Reforma ativou tier prematuramente")
		return
	var first_name: String = String(houses.get_lots()[0]["node_name"])
	if houses.is_lot_operational(first_name):
		fail("Lote em reforma ainda permite ocorrencias")
		return
	if not houses.finish_construction(first_name):
		fail("Reforma nao concluiu")
		return
	sim.recalculate()
	if int(sim.get("population")) <= original_population:
		fail("Reforma concluida nao gerou crescimento")
		return
	print("URBARYS INTEGRITY PASS: spread do mercado, nova obra, reforma e lookup de lotes.")
	quit(0)
