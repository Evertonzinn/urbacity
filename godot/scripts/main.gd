extends Node3D
## M01: mundo nativo, independente da versão HTML.
## PC + Android compartilham a mesma simulação; arte é provisória.

const TERRAIN_SCRIPT = preload("res://scripts/terrain.gd")
const CAMERA_SCRIPT = preload("res://scripts/camera_controller.gd")
const ROADS_SCRIPT = preload("res://scripts/roads.gd")
const BUILDINGS_SCRIPT = preload("res://scripts/buildings.gd")
const VEGETATION_SCRIPT = preload("res://scripts/vegetation.gd")
const HUD_SCRIPT = preload("res://scripts/hud.gd")
const URBAN_PROPS_SCRIPT = preload("res://scripts/urban_props.gd")
const NEIGHBORHOOD_DETAILS_SCRIPT = preload("res://scripts/neighborhood_details.gd")

var terrain
var camera_rig
var roads
var houses
var vegetation
var urban_props
var neighborhood_details
var hud
var current_tool := "inspect"
var _pending_start := Vector3.ZERO
var _road_pending := false


func _ready() -> void:
	Engine.max_fps = 60
	_setup_sky_and_light()

	terrain = TERRAIN_SCRIPT.new()
	terrain.name = "WorldTerrain"
	add_child(terrain)

	roads = ROADS_SCRIPT.new()
	roads.name = "RoadNetwork"
	roads.terrain = terrain
	add_child(roads)
	roads.load_initial_roads()

	houses = BUILDINGS_SCRIPT.new()
	houses.name = "Neighborhoods"
	houses.terrain = terrain
	houses.roads = roads
	add_child(houses)
	houses.load_initial_neighborhood()

	neighborhood_details = NEIGHBORHOOD_DETAILS_SCRIPT.new()
	neighborhood_details.name = "NeighborhoodDetails"
	neighborhood_details.terrain = terrain
	neighborhood_details.buildings = houses
	add_child(neighborhood_details)

	vegetation = VEGETATION_SCRIPT.new()
	vegetation.name = "Forests"
	vegetation.terrain = terrain
	add_child(vegetation)

	urban_props = URBAN_PROPS_SCRIPT.new()
	urban_props.name = "UrbanProps"
	urban_props.terrain = terrain
	urban_props.roads = roads
	add_child(urban_props)

	_create_lake()
	_create_street_lights()

	camera_rig = CAMERA_SCRIPT.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.ground_tapped.connect(_on_ground_tapped)

	hud = HUD_SCRIPT.new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.tool_changed.connect(_on_tool_changed)
	hud.zoom_requested.connect(camera_rig.zoom)
	hud.rotate_requested.connect(camera_rig.orbit)
	_update_status()


func _setup_sky_and_light() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#78abc9")
	sky_mat.sky_horizon_color = Color("#d6dfd4")
	sky_mat.ground_horizon_color = Color("#b9bdab")
	sky_mat.ground_bottom_color = Color("#526b51")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce6ef")
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.name = "Atmosphere"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "AfternoonSun"
	sun.rotation_degrees = Vector3(-52.0, -42.0, 0.0)
	sun.light_color = Color("#ffe5b5")
	sun.light_energy = 1.3
	# A GT 730 com Nouveau é o mínimo suportado neste protótipo.
	# Sombras dinâmicas serão habilitadas apenas após benchmark.
	sun.shadow_enabled = false
	add_child(sun)


func _create_lake() -> void:
	var lake_mesh := PlaneMesh.new()
	lake_mesh.size = Vector2(49.0, 35.0)
	lake_mesh.subdivide_width = 4
	lake_mesh.subdivide_depth = 4
	var lake_mat := StandardMaterial3D.new()
	lake_mat.albedo_color = Color(0.11, 0.34, 0.46, 0.85)
	lake_mat.roughness = 0.18
	lake_mat.metallic = 0.08
	lake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var water := MeshInstance3D.new()
	water.name = "BlueLake"
	water.mesh = lake_mesh
	water.material_override = lake_mat
	water.position = Vector3(-76.0, -1.2, 57.0)
	add_child(water)


func _create_street_lights() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color("#404d56")
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("#f6d89c")
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.12
	pole_mesh.bottom_radius = 0.18
	pole_mesh.height = 5.5
	pole_mesh.radial_segments = 6
	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.35
	globe_mesh.height = 0.7
	globe_mesh.radial_segments = 7
	globe_mesh.rings = 4
	var group := Node3D.new()
	group.name = "StreetFurniture"
	add_child(group)
	for side in [-1.0, 1.0]:
		for i in range(11):
			var x: float = -64.0 + i * 13.0
			var z: float = side * 7.5
			var ground: float = terrain.mesh_height_at(x, z)
			var post := MeshInstance3D.new()
			post.mesh = pole_mesh
			post.material_override = pole_mat
			post.position = Vector3(x, ground + 2.8, z)
			group.add_child(post)
			var globe := MeshInstance3D.new()
			globe.mesh = globe_mesh
			globe.material_override = lamp_mat
			globe.position = Vector3(x, ground + 5.7, z)
			group.add_child(globe)


func _on_tool_changed(tool: String) -> void:
	current_tool = tool
	_road_pending = false
	_update_status()


func _on_ground_tapped(screen_position: Vector2) -> void:
	var hit: Dictionary = camera_rig.pick_ground(screen_position)
	if hit.is_empty():
		return
	var location: Vector3 = hit.get("position", Vector3.ZERO)
	if absf(location.x) >= 116.0 or absf(location.z) >= 116.0:
		return
	if current_tool == "house":
		if location.y < -1.0:
			hud.set_status("Não é possível construir na água.")
			return
		if roads.is_on_road(location, 6.0):
			hud.set_status("Lote muito perto da via ou da calcada.")
		elif houses.add_house(location, houses.house_count):
			neighborhood_details.rebuild()
			_update_status()
		else:
			hud.set_status("Lote invalido: fora do mapa ou sobre outra construcao.")
	elif current_tool == "road":
		if not _road_pending:
			_pending_start = location
			_road_pending = true
			hud.set_status("Rua: toque no ponto final.")
		else:
			if roads.intersects_lots(_pending_start, location, houses.get_lots()):
				_road_pending = false
				hud.set_status("Rua recusada: esta via atravessaria um lote construido.")
			elif roads.build_road(_pending_start, location):
				houses.realign_to_terrain()
				neighborhood_details.rebuild()
				urban_props.rebuild()
				_road_pending = false
				_update_status()
			else:
				hud.set_status("Rua recusada: curta, repetida ou cotas incompatíveis.")
	else:
		hud.set_status("Terreno: x %.0f | z %.0f | altitude %.1f m" % [location.x, location.z, location.y])


func _update_status() -> void:
	if hud == null:
		return
	var mode := "Explorar"
	if current_tool == "road":
		mode = "Construir rua • escolha início e fim"
	elif current_tool == "house":
		mode = "Construir casa • toque no terreno"
	hud.set_status("%s | %d casas | %d ruas" % [mode, houses.house_count, roads.road_count])
