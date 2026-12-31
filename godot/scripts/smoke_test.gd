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
	print("URBARYS M01 SMOKE PASS: terreno, colisão, vias, casas, floresta, câmera e HUD.")
	quit(0)
