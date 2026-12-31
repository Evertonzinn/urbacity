extends SceneTree
## Execute: godot --headless --path godot --script res://scripts/smoke_test.gd

func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	if main_scene == null:
		push_error("M01: cena principal indisponível")
		quit(1)
		return
	var world := main_scene.instantiate()
	root.add_child(world)
	await process_frame
	var required_paths := [
		"WorldTerrain/Landscape",
		"WorldTerrain/LandscapeCollision",
		"RoadNetwork",
		"Neighborhoods",
		"Forests/TreeTrunks",
		"Forests/TreeCrowns",
		"CameraRig/CityCamera",
		"GameHUD"
	]
	for path in required_paths:
		if world.get_node_or_null(path) == null:
			push_error("M01: nó ausente: " + path)
			quit(1)
			return
	if world.get_node("RoadNetwork").road_count < 3:
		push_error("M01: vias iniciais ausentes")
		quit(1)
		return
	if world.get_node("Neighborhoods").house_count < 12:
		push_error("M01: edifícios iniciais ausentes")
		quit(1)
		return
	# Verifica TODOS os vértices renderizados, não só a primeira normal.
	var surface_nodes: Array[MeshInstance3D] = []
	var land: MeshInstance3D = world.get_node("WorldTerrain/Landscape")
	surface_nodes.append(land)
	for node in world.get_node("RoadNetwork").get_children():
		if node is MeshInstance3D:
			surface_nodes.append(node as MeshInstance3D)
	if surface_nodes.size() < 4:
		push_error("M02: malhas do terreno ou das vias ausentes")
		quit(1)
		return
	for mesh_instance in surface_nodes:
		var normals: PackedVector3Array = mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		if normals.is_empty():
			push_error("M02: malha sem normais: " + mesh_instance.name)
			quit(1)
			return
		for normal in normals:
			if normal.y <= 0.0:
				push_error("M02: face invertida em " + mesh_instance.name + " normal " + str(normal))
				quit(1)
				return
	# Plataforma viaria deve ficar abaixo do asfalto e nao copiar as ondulacoes.
	var roads_node: Node = world.get_node("RoadNetwork")
	var terrain_node: Node = world.get_node("WorldTerrain")
	var profiles: Array[Dictionary] = roads_node.get_profiles()
	if profiles.size() != 3:
		push_error("M03: esperado 3 vias iniciais, obtidas " + str(profiles.size()))
		quit(1)
		return
	for profile in profiles:
		var a: Vector3 = profile["from"]
		var b: Vector3 = profile["to"]
		var length: float = Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var slope: float = absf(float(profile["y1"]) - float(profile["y0"])) / length
		if slope > 0.05001:
			push_error("M03: rampa longitudinal acima de 5%")
			quit(1)
			return
		var center: Vector3 = a.lerp(b, 0.5)
		var road_y: float = lerpf(float(profile["y0"]), float(profile["y1"]), 0.5)
		var ground_y: float = terrain_node.graded_height_at(center.x, center.z)
		if absf(ground_y - (road_y - 0.08)) > 0.06:
			push_error("M03: faixa central nao foi nivelada pelo corte/aterro")
			quit(1)
			return
	var road_mesh: MeshInstance3D = roads_node.get_node("RoadSurface")
	var vertices: PackedVector3Array = road_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if vertices.size() < 6:
		push_error("M03: malha do pavimento vazia")
		quit(1)
		return
	for i in range(0, vertices.size(), 6):
		if i + 5 >= vertices.size():
			break
		if absf(vertices[i].y - vertices[i + 2].y) > 0.0001:
			push_error("M03: faixa transversal da via esta torcida")
			quit(1)
			return
		if absf(vertices[i + 1].y - vertices[i + 5].y) > 0.0001:
			push_error("M03: faixa transversal da via esta torcida")
			quit(1)
			return
	var asset_probe := "res://assets/quaternius/downtown/Exports/glTF (Godot)/Building_Small_1.gltf"
	if FileAccess.file_exists(asset_probe) and world.get_node("Neighborhoods").imported_house_count < 1:
		push_error("M02: glTF presente, mas não importado/instanciado. Verifique o log do Godot.")
		quit(1)
		return
	# Testa as quatro direções relativas à câmera em vários ângulos.
	# O movimento de mouse/touch permanece independente.
	var rig: Node = world.get_node("CameraRig")
	var axes: Array[Vector2] = [
		Vector2(0.0, -1.0), Vector2(0.0, 1.0),
		Vector2(-1.0, 0.0), Vector2(1.0, 0.0)
	]
	var names := ["W", "S", "A", "D"]
	for angle in [-0.76, 0.0, 1.2]:
		var angle_radians: float = float(angle)
		rig.set("yaw", angle_radians)
		var back := Vector3(sin(angle_radians), 0.0, cos(angle_radians))
		var right := Vector3(cos(angle_radians), 0.0, -sin(angle_radians))
		var expected: Array[Vector3] = [-back, back, -right, right]
		for i in range(4):
			rig.set("focus", Vector3.ZERO)
			rig.call("move_keyboard", axes[i], 0.08)
			var displacement: Vector3 = rig.get("focus")
			if displacement.dot(expected[i]) <= 0.01:
				push_error("M03: direção " + names[i] + " invertida com yaw " + str(angle))
				quit(1)
				return
	# M04: faixa de pedestres em todas as aproximacoes do traçado inicial.
	var crosswalks: int = int(roads_node.get("crosswalk_count"))
	if crosswalks < 8:
		push_error("M04: faixas incompletas; esperadas 8, obtidas " + str(crosswalks))
		quit(1)
		return
	var road_paint: MeshInstance3D = roads_node.get_node_or_null("RoadEdgePaint")
	if road_paint == null or road_paint.mesh == null:
		push_error("M04: sinalizacao viaria ausente")
		quit(1)
		return
	# M04: cada lote tem area plana independente do relevo.
	var neighborhood: Node = world.get_node("Neighborhoods")
	var lots: Array[Dictionary] = neighborhood.get_lots()
	if lots.size() != 12:
		push_error("M04: esperado 12 lotes iniciais, obtidos " + str(lots.size()))
		quit(1)
		return
	for lot in lots:
		var center: Vector2 = lot["center"]
		var pad_height: float = terrain_node.mesh_height_at(center.x, center.y)
		if absf(pad_height - float(lot["level"])) > 0.15:
			push_error("M04: lote sem plataforma nivelada em " + str(center))
			quit(1)
			return
		if neighborhood.can_place_house(Vector3(center.x, 0.0, center.y)):
			push_error("M04: sobreposicao de construcao nao foi bloqueada")
			quit(1)
			return
	var existing: Vector2 = lots[0]["center"]
	if not roads_node.intersects_lots(
			Vector3(existing.x - 8.0, 0.0, existing.y),
			Vector3(existing.x + 8.0, 0.0, existing.y),
			lots):
		push_error("M04: rua atravessando lote nao foi bloqueada")
		quit(1)
		return
	if not roads_node.is_on_road(Vector3(-12.0, 0.0, 0.0)):
		push_error("M04: detecao de plataforma viaria falhou")
		quit(1)
		return
	var details: Node = world.get_node_or_null("UrbanProps")
	if details == null or int(details.get("prop_count")) < 8:
		push_error("M04: mobiliario das esquinas ausente")
		quit(1)
		return
	# M05: acabamento visual em lote, sem objetos individuais por arbusto.
	var details_node: Node = world.get_node_or_null("NeighborhoodDetails")
	if details_node == null or int(details_node.get("lot_count")) != lots.size():
		push_error("M05: acabamentos nao correspondem aos lotes")
		quit(1)
		return
	for name in ["LotPaths", "LotBorders", "LotShrubs"]:
		var instance: MultiMeshInstance3D = details_node.get_node_or_null(name) as MultiMeshInstance3D
		if instance == null or instance.multimesh == null:
			push_error("M05: instancia urbana ausente: " + name)
			quit(1)
			return
		if instance.multimesh.instance_count < lots.size():
			push_error("M05: detalhes insuficientes: " + name)
			quit(1)
			return
	var forest: Node = world.get_node("Forests")
	for name in ["TreeTrunks", "TreeCrowns", "PineTrunks", "PineCrowns"]:
		if forest.get_node_or_null(name) == null:
			push_error("M05: variacao de arvores ausente: " + name)
			quit(1)
			return
	var homesteads: Node = world.get_node("Neighborhoods")
	for i in range(12):
		var house: Node3D = homesteads.get_node("House_%03d" % (i + 1))
		var planted_level: float = terrain_node.mesh_height_at(house.position.x, house.position.z)
		if absf(house.position.y - (planted_level + 0.08)) > 0.15:
			push_error("M05: casa fora do terreno: " + house.name)
			quit(1)
			return
	print("URBARYS M05 SMOKE PASS: sistemas anteriores, fachadas, lotes e vegetacao MultiMesh.")
	quit(0)
