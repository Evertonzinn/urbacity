extends SceneTree
## Verifica apenas o HUD. Não toca no save e não altera dados do mapa.
func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("URBARYS UI: " + reason)
	quit(1)

func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Cena principal indisponível")
		return
	var world: Node = scene.instantiate()
	root.add_child(world)
	await process_frame
	var hud: Node = world.get_node("GameHUD")
	var roads: Node = world.get_node("RoadNetwork")
	var houses: Node = world.get_node("Neighborhoods")
	var sim: Node = world.get_node("CitySim")
	var before_roads: int = int(roads.road_count)
	var before_lots: int = int(houses.house_count)
	var before_funds: int = int(sim.funds)
	var camera: Node3D = world.get_node("CameraRig")
	var camera_before: Transform3D = camera.transform

	if not hud.has_node("HUDRoot/HudHeader"):
		_fail("Barra superior não encontrada")
		return
	if not hud.has_node("HUDRoot/BottomDockAnchor"):
		_fail("Dock inferior não encontrado")
		return
	if not hud.has_node("HUDRoot/CityCommandDashboard"):
		_fail("Painel de comando não foi adicionado")
		return
	var dashboard: Node = hud.get_node("HUDRoot/CityCommandDashboard")
	if not dashboard.has_node("CityDashboard") or not dashboard.has_node("CityMinimap") or not dashboard.has_node("CollapseCityPanel"):
		_fail("Painel lateral, minimapa ou controle de recolhimento ausentes")
		return
	if dashboard.is_sidebar_collapsed():
		_fail("Painel deve iniciar expandido em telas amplas")
		return
	dashboard.toggle_sidebar()
	if not dashboard.is_sidebar_collapsed() or dashboard.get_node("CityDashboard").visible:
		_fail("Recolher lateral nao oculta o painel")
		return
	dashboard.toggle_sidebar()
	if dashboard.is_sidebar_collapsed():
		_fail("Expandir lateral nao restaurou seu estado")
		return
	var summary: Dictionary = dashboard.get("_stats")
	for key in ["population", "jobs", "happiness", "income", "upkeep", "net"]:
		var value_label: Label = summary[key]
		if value_label.autowrap_mode != TextServer.AUTOWRAP_OFF or value_label.custom_minimum_size.x < 100.0:
			_fail("Indicador " + key + " ainda quebra os valores verticalmente")
			return
	hud.update_simulation(sim.get_snapshot(), "Tarde", false, false)
	hud.update_mission_preview(sim.get_mission_board())
	hud.update_city_minimap(roads.get_profiles(), houses.get_lots())

	# Cada entrada real de navegação deve abrir seu painel preexistente.
	hud.missions_requested.emit()
	var mission_root: Node = world.get_node("MissionPanel").get_child(0)
	if not (mission_root.get_child(1) as Control).visible:
		_fail("Botão Missões não abre o Diário")
		return
	hud.missions_requested.emit()
	hud.government_requested.emit()
	var government_root: Node = world.get_node("GovernmentPanel").get_child(0)
	if not (government_root.get_child(1) as Control).visible:
		_fail("Botão Governo não abre o gabinete")
		return
	hud.government_requested.emit()
	hud.industrial_market_requested.emit()
	var market_root: Node = world.get_node("IndustrialMarket").get_child(0)
	if not (market_root.get_child(1) as Control).visible:
		_fail("Botão Mercado não abre o comércio")
		return
	hud.industrial_market_requested.emit()
	if before_roads != int(roads.road_count) or before_lots != int(houses.house_count) or before_funds != int(sim.funds):
		_fail("A interação visual alterou economia, ruas ou edifícios")
		return
	if camera.transform != camera_before:
		_fail("A interface alterou a transformação da câmera")
		return
	print("URBARYS UI LAYOUT PASS: painel recolhivel, numeros sem quebra, navegacao, minimapa e 3D preservado.")
	quit(0)
