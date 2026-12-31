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
	var road_mesh: MeshInstance3D = world.get_node("RoadNetwork/RoadSurface")
	var normals: PackedVector3Array = road_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	if normals.is_empty() or normals[0].y <= 0.0:
		push_error("M02: normais da via não apontam para cima")
		quit(1)
		return
	var asset_probe := "res://assets/quaternius/downtown/Exports/glTF (Godot)/Building_Small_1.gltf"
	if FileAccess.file_exists(asset_probe) and world.get_node("Neighborhoods").imported_house_count < 1:
		push_error("M02: glTF presente, mas não importado/instanciado. Verifique o log do Godot.")
		quit(1)
		return
	print("URBARYS M02 SMOKE PASS: M01 íntegro, normais das vias corretas, assets opcionais verificados.")
	quit(0)
