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
	var asset_probe := "res://assets/quaternius/downtown/Exports/glTF (Godot)/Building_Small_1.gltf"
	if FileAccess.file_exists(asset_probe) and world.get_node("Neighborhoods").imported_house_count < 1:
		push_error("M02: glTF presente, mas não importado/instanciado. Verifique o log do Godot.")
		quit(1)
		return
	print("URBARYS M02 SMOKE PASS: M01 íntegro, normais das vias corretas, assets opcionais verificados.")
	quit(0)
