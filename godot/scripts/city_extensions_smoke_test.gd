extends SceneTree
## Verifica políticas, materiais, arbitragem e Save v2 em memória.
const GOODS = preload("res://scripts/industrial_goods.gd")
const POLICIES = preload("res://scripts/government_policies.gd")
const CATALOG = preload("res://scripts/mission_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("CITY EXTENSIONS: " + reason)
	quit(1)

func _run() -> void:
	for material in GOODS.GOODS:
		if int(material["sell"]) >= int(material["buy"]):
			_fail("Revenda de material superior ao preço de compra")
			return
	var recipe: Dictionary = GOODS.recipe("residential", 1)
	if not GOODS.can_consume(GOODS.START_STOCK, recipe):
		_fail("Moradia inicial bloqueada por material especializado")
		return
	if not POLICIES.sanitized_choices({"water_policy": "fake", "unknown": "emergency"}).is_empty():
		_fail("Política inválida aceita")
		return
	if CATALOG.FUTURE_FEATURES.size() != 4:
		_fail("Planejamentos futuros deveriam incluir aeroportos")
		return
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("Cena principal indisponível")
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	await process_frame
	var sim: Node = world.get_node("CitySim")
	var goods: Array[Dictionary] = sim.get_goods_market()
	if goods.size() != 3:
		_fail("Três materiais não foram registrados")
		return
	var before_funds: int = int(sim.get("funds"))
	var buy: Dictionary = sim.trade_good("wood", 5)
	if not bool(buy["ok"]):
		_fail("Não foi possível comprar madeira")
		return
	if int(sim.get("funds")) != before_funds - 2500:
		_fail("Compra de madeira cobrou preço incorreto")
		return
	var sell: Dictionary = sim.trade_good("wood", -5)
	if not bool(sell["ok"]) or int(sim.get("funds")) >= before_funds:
		_fail("Arbitragem financeira no comércio especializado")
		return
	if not sim.can_afford_goods(recipe):
		_fail("Receita inicial não pode ser construída")
		return
	var start: int = int(sim.get_goods_market()[0]["stock"])
	if not sim.spend_goods(recipe):
		_fail("Materiais de obra não foram consumidos")
		return
	if int(sim.get_goods_market()[0]["stock"]) != start - int(recipe["wood"]):
		_fail("Consumo de madeira não baixou estoque")
		return
	var cash: int = int(sim.get("funds"))
	var result: Dictionary = sim.choose_government_policy("water_policy", "maintenance")
	if not bool(result.get("ok", false)):
		_fail("Decisão de governo nível 1 não pôde ser aprovada")
		return
	if int(sim.get("funds")) != cash - 38000:
		_fail("Decisão não cobrou preço fixo")
		return
	if bool(sim.choose_government_policy("water_policy", "emergency").get("ok", false)):
		_fail("Uma política permitiu escolha duplicada")
		return
	if bool(sim.choose_government_policy("mobility_policy", "buses").get("ok", false)):
		_fail("Política de nível 3 liberada prematuramente")
		return
	var saved: Dictionary = sim.get_save_state()
	if not (saved.get("government_choices", null) is Dictionary) or not (saved.get("goods_stock", null) is Dictionary):
		_fail("O Save v2 perdeu dados opcionais")
		return
	sim.apply_save_state(saved)
	if bool(sim.choose_government_policy("water_policy", "emergency").get("ok", false)):
		_fail("Recarregar cidade permitiu segunda decisão")
		return
	if int(sim.get_goods_market()[0]["stock"]) != start - int(recipe["wood"]):
		_fail("Save/Load perdeu estoque industrial")
		return
	print("URBARYS CITY EXTENSIONS PASS: materiais, comércio, consumo em obras, governo, saves e planos aeroportuários.")
	quit(0)
