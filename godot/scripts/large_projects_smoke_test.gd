extends SceneTree
## Homologacao headless sem gravar em user://.
const CODEC = preload("res://scripts/city_save_codec.gd")
const PROJECTS = preload("res://scripts/large_projects.gd")

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("URBARYS LARGE PROJECTS: " + message)
	quit(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Cena principal indisponível")
		return
	var world: Node = scene.instantiate()
	root.add_child(world)
	await process_frame
	var terrain: Node = world.get_node("WorldTerrain")
	var roads: Node = world.get_node("RoadNetwork")
	var houses: Node = world.get_node("Neighborhoods")
	var sim: Node = world.get_node("CitySim")
	var projects: Node = world.get_node("LargeProjects")
	if int(terrain.GRID_COUNT) != 9 or not terrain.is_valid_tile(Vector2i(4, 4)):
		_fail("Extensão territorial 9×9 não carregada")
		return
	if not terrain.is_valid_tile(Vector2i(3, 3)) or not terrain.is_world_owned(0.0, 0.0):
		_fail("Centro e setores antigos foram alterados")
		return
	if int(terrain.tile_bounds(Vector2i(1, 1)).position.x) != 120:
		_fail("Geometria de setores legados mudou")
		return

	var legacy: Dictionary = CODEC.build_payload(terrain, roads, houses, sim)
	legacy.erase("megaprojects")
	if CODEC.parse_payload(JSON.stringify(legacy)).is_empty():
		_fail("Save v2 legado deixou de ser aceito")
		return
	if projects.has_airport():
		_fail("Aeroporto surgiu gratuitamente na cidade inicial")
		return
	var c := Vector2(0.0, 480.0)
	if bool(projects.validate_site(c, false).get("ok", false)):
		_fail("Aeroporto permitido sobre terrenos não adquiridos")
		return
	sim.set("population", 4500)
	sim.set("funds", 2200000)
	sim.set("materials", 250)
	sim.set("_goods_stock", {"wood": 30, "concrete": 60, "steel": 30})
	# O município já tem ligação terrestre até o setor, mas a pista
	# ainda exige todos os terrenos integralmente comprados.
	terrain.load_owned_tiles([
		[0, 0], [0, 1], [-1, 1], [1, 1],
		[-1, 2], [0, 2], [1, 2]
	])
	var check: Dictionary = projects.validate_site(c, true)
	if not bool(check.get("ok", false)):
		_fail("Terreno de aeroporto não construível: " + String(check.get("reason", "")))
		return
	var start_cash: int = int(sim.funds)
	var start_materials: int = int(sim.materials)
	var start_concrete: int = int(sim.get_goods_market()[1]["stock"])
	var airport_result: Dictionary = projects.begin_airport(c)
	if not bool(airport_result.get("ok", false)):
		_fail("Construção do aeroporto falhou")
		return
	if int(sim.funds) != start_cash - PROJECTS.AIRPORT_COST:
		_fail("Custo do aeroporto cobrado incorretamente")
		return
	if int(sim.materials) != start_materials - PROJECTS.AIRPORT_MATERIALS:
		_fail("Materiais da pista não foram debitados")
		return
	if int(sim.get_goods_market()[1]["stock"]) != start_concrete - 18:
		_fail("Concreto não foi debitado na obra da pista")
		return
	if not projects.is_airport_building() or projects.is_operational():
		_fail("Aeroporto não respeitou o tempo de obra")
		return
	if bool(projects.begin_airport(c).get("ok", false)):
		_fail("Aeroporto duplicado foi aceito")
		return
	var graded: float = terrain.height_at(c.x, c.y)
	if absf(graded - float(projects.get_save_state()["height"])) > 0.2:
		_fail("Terreno da pista não foi nivelado")
		return
	if not projects.road_conflicts(Vector3(-230, 0, 480), Vector3(230, 0, 480)):
		_fail("Uma via pode atravessar a pista")
		return
	if projects.road_conflicts(Vector3(-230, 0, 750), Vector3(230, 0, 750)):
		_fail("Via externa indevidamente bloqueada")
		return
	if projects.advance(45.0):
		_fail("A obra concluiu antes do prazo")
		return
	var halfway: Dictionary = CODEC.build_payload(terrain, roads, houses, sim, projects)
	var encoded: Dictionary = CODEC.parse_payload(JSON.stringify(halfway))
	if encoded.is_empty() or not (encoded.get("megaprojects", null) is Dictionary):
		_fail("Save v2 não preservou empreendimento opcional")
		return
	var saved: Dictionary = encoded["megaprojects"]
	if absf(float(saved.get("elapsed", 0.0)) - 45.0) > 0.001:
		_fail("Save não preservou o tempo da obra")
		return
	projects.load_state(saved)
	if not projects.is_airport_building():
		_fail("Load transformou obra inacabada em aeroporto concluído")
		return
	if not projects.advance(46.0):
		_fail("Obra não foi concluída após o tempo restante")
		return
	sim.recalculate()
	if projects.is_operational() or int(projects.stats()["income"]) != 0:
		_fail("Aeroporto isolado está gerando receita sem infraestrutura")
		return
	if int(projects.stats()["upkeep"]) != 23000:
		_fail("Manutenção aeroportuária não foi contabilizada")
		return
	sim.set("population", 6500)
	sim.set("funds", 700000)
	sim.set("materials", 200)
	sim.set("_goods_stock", {"wood": 30, "concrete": 60, "steel": 30})
	var cargo_result: Dictionary = projects.begin_cargo()
	if not bool(cargo_result.get("ok", false)):
		_fail("Terminal de cargas não iniciou: " + String(cargo_result.get("reason", "")))
		return
	if int(sim.funds) != 700000 - PROJECTS.CARGO_COST:
		_fail("Custo do terminal não debitado")
		return
	projects.advance(PROJECTS.CARGO_BUILD_SECONDS)
	if int(projects.stats()["upkeep"]) != 35000:
		_fail("Terminal concluído não acrescentou manutenção")
		return
	var completed: Dictionary = projects.get_save_state()
	projects.load_state(completed)
	if String(projects.get_save_state().get("cargo_state", "")) != "operational":
		_fail("Save/Load perdeu o terminal de cargas")
		return
	var cash_before_demolition: int = int(sim.funds)
	var demolished: Dictionary = projects.demolish_airport()
	if not bool(demolished.get("ok", false)):
		_fail("Empreendimento não pode ser removido após confirmação")
		return
	if projects.has_airport() or projects.road_conflicts(Vector3(-200, 0, 480), Vector3(200, 0, 480)):
		_fail("Demolição deixou uma reserva territorial fantasma")
		return
	if int(demolished["refund"]) >= PROJECTS.AIRPORT_COST or int(sim.funds) != cash_before_demolition + int(demolished["refund"]):
		_fail("Reembolso indevido ou duplicação de dinheiro na demolição")
		return
	if absf(terrain.height_at(c.x, c.y) - terrain._natural_height_at(c.x, c.y)) > 0.2:
		_fail("Nivelamento não foi revertido após demolir aeroporto")
		return

	print("URBARYS LARGE PROJECTS PASS: 9x9, posse, pista, custos, obras, cargas, redes, Save v2 e demolição.")
	quit(0)
