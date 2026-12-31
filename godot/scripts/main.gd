extends Node3D
## URBARYS: nucleo completo — mapa 7x7 (1.68 x 1.68 km) com areas compraveis [7],
## atmosfera dinamica, lagos GLSL, trafego, Raio-X subsolo [U], simulacao R/C/I,
## materiais (fabricas + compra/venda no deposito), servicos por raio, ocorrencias
## (incendios/assaltos), obras/reformas no MultiMesh com guindaste/timer,
## audio procedural [M], textos flutuantes, toast de marcos, orcamento/impostos [B],
## overlay de cobertura no mapa e save [F5]/load [F9].

const TERRAIN_SCRIPT = preload("res://scripts/terrain.gd")
const CAMERA_SCRIPT = preload("res://scripts/camera_controller.gd")
const ROADS_SCRIPT = preload("res://scripts/roads.gd")
const BUILDINGS_SCRIPT = preload("res://scripts/buildings.gd")
const VEGETATION_SCRIPT = preload("res://scripts/vegetation.gd")
const HUD_SCRIPT = preload("res://scripts/hud.gd")
const URBAN_PROPS_SCRIPT = preload("res://scripts/urban_props.gd")
const NEIGHBORHOOD_DETAILS_SCRIPT = preload("res://scripts/neighborhood_details.gd")
const TRAFFIC_SCRIPT = preload("res://scripts/traffic.gd")
const UNDERGROUND_SCRIPT = preload("res://scripts/underground.gd")
const UTILITY_NETWORK_SCRIPT = preload("res://scripts/utility_network.gd")
const CITY_SIM_SCRIPT = preload("res://scripts/city_sim.gd")
const AUDIO_SCRIPT = preload("res://scripts/audio_manager.gd")
const FLOATING_TEXT_SCRIPT = preload("res://scripts/floating_text.gd")
const CONSTRUCTION_SCRIPT = preload("res://scripts/construction_site.gd")

const SAVE_PATH := "user://urbarys_save.json"
const SAVE_CODEC = preload("res://scripts/city_save_codec.gd")
const TOAST_SCRIPT = preload("res://scripts/toast_overlay.gd")
const COVERAGE_SCRIPT = preload("res://scripts/coverage_overlay.gd")
const MISSION_PANEL_SCRIPT = preload("res://scripts/mission_panel.gd")
const GOVERNMENT_PANEL_SCRIPT = preload("res://scripts/government_panel.gd")
const INDUSTRIAL_MARKET_SCRIPT = preload("res://scripts/industrial_market_panel.gd")
const INDUSTRIAL_GOODS = preload("res://scripts/industrial_goods.gd")
const LARGE_PROJECTS_SCRIPT = preload("res://scripts/large_projects.gd")
const LAKE_POS := Vector3(-76.0, -1.2, 57.0)
const LAKE_SIZE := Vector2(54.0, 40.0)
const TOAST_HOLD_SECONDS := 4.4

const UTILITY_TOOLS := {"power_line": "power", "water_pipe": "water", "sewer_pipe": "sewer"}

const BUILD_TOOLS := [
	"residential",
	"commercial",
	"industrial",
	"factory",
	"sawmill",
	"concrete_plant",
	"steelworks",
	"materials_depot",
	"power_plant",
	"water_plant",
	"sewage_plant",
	"telecom_5g",
	"bus_stop",
	"police",
	"fire_station",
	"school",
	"health_center",
	"city_hall",
	"park",
]

const SERVICE_RING_COLORS := {
	"telecom_5g": Color("#38e8ff"),
	"bus_stop": Color("#3aa8e8"),
	"police": Color("#4e8cff"),
	"fire_station": Color("#ff5b4a"),
	"school": Color("#64d68c"),
	"health_center": Color("#df6b75"),
	"park": Color("#56cf6e"),
}

const TIME_PRESETS := [
	{"name": "Manhã", "sun_rot": Vector3(-34.0, -125.0, 0.0), "sun_color": Color("#fff1d6"), "sun_energy": 1.45, "sky_top": Color("#4a8ec2"), "sky_horizon": Color("#dae7ef"), "ground_horizon": Color("#c6cec4"), "ambient_energy": 0.72, "fog_color": Color("#cfe0ea"), "fog_density": 0.00014, "night": 0.0},
	{"name": "Tarde", "sun_rot": Vector3(-48.0, -44.0, 0.0), "sun_color": Color("#ffe2b0"), "sun_energy": 1.60, "sky_top": Color("#3b7eb6"), "sky_horizon": Color("#d9e0d9"), "ground_horizon": Color("#bfc2b2"), "ambient_energy": 0.70, "fog_color": Color("#cbd6d8"), "fog_density": 0.00015, "night": 0.0},
	{"name": "Pôr do Sol", "sun_rot": Vector3(-13.0, -82.0, 0.0), "sun_color": Color("#ff9d57"), "sun_energy": 1.55, "sky_top": Color("#2d4770"), "sky_horizon": Color("#e59d70"), "ground_horizon": Color("#7c635b"), "ambient_energy": 0.56, "fog_color": Color("#c28e76"), "fog_density": 0.00022, "night": 0.55},
	{"name": "Noite", "sun_rot": Vector3(-42.0, 140.0, 0.0), "sun_color": Color("#8da9d8"), "sun_energy": 0.48, "sky_top": Color("#0c1428"), "sky_horizon": Color("#1f2e49"), "ground_horizon": Color("#141a24"), "ambient_energy": 0.34, "fog_color": Color("#182438"), "fog_density": 0.00028, "night": 1.0},
]

var terrain
var camera_rig
var roads
var houses
var vegetation
var urban_props
var neighborhood_details
var traffic
var underground
var utility_network
var large_projects
var sim
var hud
var mission_ui
var government_ui
var goods_ui
var audio
var fx_text

var current_tool := "inspect"
var _pending_start := Vector3.ZERO
var _road_pending := false
var _airport_demolition_confirm_until_msec := 0
var _xray_active := false
var _coverage_overlay_mode := ""
var _selected_tile := Vector2i(999, 999)
var _inspected_lot_idx := -1
var _inspected_node_name := ""
var _sim_speed := 1.0
var _sim_paused := false
var _dashboard_last_road_count := -1
var _dashboard_last_lot_count := -1
var _audio_ready := false
var _audio_muted := false

var _active_sites: Array[Dictionary] = []

var _incident_root: Node3D
var _incident_markers: Dictionary = {}
var _incident_ui_timer := 0.0
var _incident_anim_time := 0.0
var _fire_outer_mat: StandardMaterial3D
var _fire_inner_mat: StandardMaterial3D
var _robbery_red_mat: StandardMaterial3D
var _robbery_blue_mat: StandardMaterial3D
var _fire_ring_mat: StandardMaterial3D
var _robbery_ring_mat: StandardMaterial3D
var _radius_ring_tex: ImageTexture

var _coverage_root: Node3D

var _toast_overlay

var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _lamp_mat: StandardMaterial3D
var _lamp_pool_mmi: MultiMeshInstance3D
var _lamp_pool_mat: StandardMaterial3D
var _time_index := 1
var _high_quality := false

var _airfield_ghost: MeshInstance3D
var _ghost_lot: MeshInstance3D
var _ghost_arrow: MeshInstance3D
var _ghost_road: MeshInstance3D
var _ghost_radius: MeshInstance3D
var _ghost_radius_mat: StandardMaterial3D
var _ghost_ok_mat: StandardMaterial3D
var _ghost_bad_mat: StandardMaterial3D


func _ready() -> void:
	Engine.max_fps = 60
	_setup_sky_and_light()

	audio = AUDIO_SCRIPT.new()
	audio.name = "AudioManager"
	add_child(audio)

	fx_text = FLOATING_TEXT_SCRIPT.new()
	fx_text.name = "FloatingTextFX"
	add_child(fx_text)

	terrain = TERRAIN_SCRIPT.new()
	terrain.name = "WorldTerrain"
	add_child(terrain)

	roads = ROADS_SCRIPT.new()
	roads.name = "RoadNetwork"
	roads.terrain = terrain
	add_child(roads)
	roads.load_initial_roads()

	utility_network = UTILITY_NETWORK_SCRIPT.new()
	utility_network.name = "UtilityNetwork"
	utility_network.roads = roads
	add_child(utility_network)
	utility_network.seed_initial()

	houses = BUILDINGS_SCRIPT.new()
	houses.name = "Neighborhoods"
	houses.terrain = terrain
	houses.roads = roads
	add_child(houses)
	houses.load_initial_neighborhood()

	large_projects = LARGE_PROJECTS_SCRIPT.new()
	large_projects.name = "LargeProjects"
	large_projects.terrain = terrain
	large_projects.roads = roads
	large_projects.houses = houses
	large_projects.utility_network = utility_network
	add_child(large_projects)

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

	traffic = TRAFFIC_SCRIPT.new()
	traffic.name = "CityTraffic"
	traffic.terrain = terrain
	traffic.roads = roads
	add_child(traffic)

	underground = UNDERGROUND_SCRIPT.new()
	underground.name = "UndergroundNetwork"
	underground.terrain = terrain
	underground.roads = roads
	underground.buildings = houses
	underground.utility_network = utility_network
	add_child(underground)

	_radius_ring_tex = _create_radius_ring_tex()
	_create_lake()
	_create_street_lights()
	_create_ghosts()
	_init_coverage_overlay()
	_init_incident_markers()
	_toast_overlay = TOAST_SCRIPT.new()
	add_child(_toast_overlay)

	camera_rig = CAMERA_SCRIPT.new()
	camera_rig.name = "CameraRig"
	camera_rig.terrain = terrain
	add_child(camera_rig)
	camera_rig.ground_tapped.connect(_on_ground_tapped)

	hud = HUD_SCRIPT.new()
	hud.name = "GameHUD"
	add_child(hud)

	mission_ui = MISSION_PANEL_SCRIPT.new()
	mission_ui.name = "MissionPanel"
	add_child(mission_ui)
	mission_ui.claim_requested.connect(_on_mission_claim_requested)

	government_ui = GOVERNMENT_PANEL_SCRIPT.new()
	government_ui.name = "GovernmentPanel"
	add_child(government_ui)
	government_ui.decision_requested.connect(_on_government_decision_requested)

	goods_ui = INDUSTRIAL_MARKET_SCRIPT.new()
	goods_ui.name = "IndustrialMarket"
	add_child(goods_ui)
	goods_ui.trade_requested.connect(_on_industrial_trade_requested)

	sim = CITY_SIM_SCRIPT.new()
	sim.name = "CitySim"
	sim.buildings = houses
	sim.roads = roads
	sim.terrain = terrain
	sim.utility_network = utility_network
	sim.large_projects = large_projects
	large_projects.sim = sim
	add_child(sim)
	large_projects.state_changed.connect(_on_large_project_changed)
	sim.stats_changed.connect(_on_sim_updated)
	sim.milestone_reached.connect(_on_milestone_reached)
	sim.mission_claimed.connect(_on_mission_claimed)
	sim.incident_started.connect(_on_incident_started)
	sim.incident_resolved.connect(_on_incident_resolved)
	sim.materials_changed.connect(_on_materials_changed)

	hud.tool_changed.connect(_on_tool_changed)
	hud.zoom_requested.connect(camera_rig.zoom)
	hud.rotate_requested.connect(camera_rig.orbit)
	hud.time_requested.connect(_cycle_time)
	hud.quality_requested.connect(_toggle_quality)
	hud.xray_requested.connect(_toggle_xray)
	hud.mute_requested.connect(_toggle_mute)
	hud.speed_requested.connect(_on_speed_requested)
	hud.save_requested.connect(_save_city)
	hud.load_requested.connect(_load_city)
	hud.upgrade_requested.connect(_on_upgrade_requested)
	hud.demolish_requested.connect(_on_demolish_requested)
	hud.buy_tile_requested.connect(_on_buy_tile_requested)
	hud.buy_materials_requested.connect(_on_buy_materials_requested)
	hud.sell_materials_requested.connect(_on_sell_materials_requested)
	hud.dispatch_incident_requested.connect(_on_dispatch_incident_requested)
	hud.tax_rate_changed.connect(_on_tax_rate_changed)
	hud.coverage_overlay_requested.connect(_on_coverage_overlay_requested)
	hud.missions_requested.connect(mission_ui.toggle_panel)
	hud.government_requested.connect(government_ui.toggle)
	hud.industrial_market_requested.connect(goods_ui.toggle)

	_apply_quality_preset(false)
	sim.recalculate()
	hud.update_incidents(sim.get_active_incidents())
	_update_status()
	_audio_ready = true


func _on_large_project_changed() -> void:
	if sim != null:
		sim.recalculate()


func _process(delta: float) -> void:
	_update_incident_markers(delta)
	if _sim_paused or _sim_speed <= 0.0:
		return
	var sim_delta: float = delta * _sim_speed
	_update_active_sites(sim_delta)
	if large_projects != null and large_projects.advance(sim_delta):
		_show_toast("GRANDE OBRA CONCLUÍDA", "Confira as conexões e o terminal de cargas.", Color("#f5d47a"))

	_incident_ui_timer += delta
	if _incident_ui_timer >= 0.5:
		_incident_ui_timer = 0.0
		var active_inc: Array[Dictionary] = sim.get_active_incidents()
		if not active_inc.is_empty():
			hud.update_incidents(active_inc)
			if not _inspected_node_name.is_empty() and not sim.get_incident_for_lot(_inspected_node_name).is_empty():
				_refresh_lot_inspector()


func _init_coverage_overlay() -> void:
	_coverage_root = COVERAGE_SCRIPT.new()
	_coverage_root.name = "CoverageOverlay"
	add_child(_coverage_root)
	_coverage_root.call("configure", terrain, _radius_ring_tex, SERVICE_RING_COLORS)


func _on_coverage_overlay_requested(mode: String) -> void:
	_coverage_overlay_mode = mode
	_rebuild_coverage_overlay()
	if _audio_ready:
		audio.play("toggle", 0.04, -3.5)
	if mode.is_empty():
		_update_status()
	elif mode == "all":
		hud.set_status("Overlay de cobertura: Todos os serviços.")
	else:
		hud.set_status("Overlay de cobertura: %s." % houses.get_zone_label(mode))


func _rebuild_coverage_overlay() -> void:
	if _coverage_root != null and sim != null:
		_coverage_root.call("rebuild", sim, _coverage_overlay_mode, _xray_active)


func _on_tax_rate_changed(rate: int) -> void:
	sim.set_tax_rate(rate)
	if _audio_ready:
		audio.play("click", 0.04, -5.0)
	hud.set_status("Alíquota de impostos ajustada para %d%%." % rate)


func _show_toast(title: String, subtitle: String, accent: Color = Color("#56f0a5")) -> void:
	if _toast_overlay != null:
		_toast_overlay.show_message(title, subtitle, accent)


func _on_speed_requested(speed_val: int) -> void:
	sim.set_speed(speed_val)
	if _audio_ready:
		audio.play("click", 0.04, -5.0)


func _toggle_mute() -> void:
	_audio_muted = audio.toggle_mute()
	sim.emit_snapshot()
	hud.set_status("Áudio mutado [M]." if _audio_muted else "Áudio ativado [M].")


func _on_industrial_trade_requested(kind: String, amount: int) -> void:
	var result: Dictionary = sim.trade_good(kind, amount)
	if not bool(result.get("ok", false)):
		hud.set_status(String(result.get("reason", "Negociação indisponível.")))
		audio.play("error", 0.02, -3.0)
	else:
		hud.set_status("Mercado de materiais: %s %d unidades." % [
			"compradas" if amount > 0 else "vendidas", absi(amount)])


func _on_government_decision_requested(decision_id: String, option_id: String) -> void:
	var result: Dictionary = sim.choose_government_policy(decision_id, option_id)
	if bool(result.get("ok", false)):
		_show_toast("DECISÃO GOVERNAMENTAL", String(result["title"]), Color("#e1c183"))
		hud.set_status("Política aprovada: %s (R$ %d)." % [String(result["title"]), int(result["cost"])])
	else:
		hud.set_status(String(result.get("reason", "Decisão indisponível.")))
		audio.play("error", 0.02, -3.0)


func _on_mission_claim_requested(mission_id: String) -> void:
	var result: Dictionary = sim.claim_mission(mission_id)
	if not bool(result.get("ok", false)):
		hud.set_status(String(result.get("reason", "Não foi possível resgatar a missão.")))
		if _audio_ready:
			audio.play("error", 0.02, -3.0)


func _on_mission_claimed(mission: Dictionary) -> void:
	var reward: int = int(mission.get("reward", 0))
	_show_toast("MISSÃO CONCLUÍDA", "%s • +R$ %d mil" % [String(mission["title"]), int(reward / 1000)], Color("#71df9d"))
	hud.set_status("Missão %s concluída: +R$ %d mil." % [String(mission["title"]), int(reward / 1000)])
	if _audio_ready:
		audio.play("milestone", 0.0)


func _on_milestone_reached(title: String, reward: int) -> void:
	var msg := "%s  •  +R$ %d mil" % [title, int(reward / 1000)]
	_show_toast("MARCO ATINGIDO", msg, Color("#56f0a5"))
	hud.set_status("Marco atingido: %s (+R$ %d mil)!" % [title, int(reward / 1000)])
	if _audio_ready:
		audio.play("milestone", 0.0)


func _on_materials_changed(_stock: int, _cap: int) -> void:
	if not _inspected_node_name.is_empty():
		var idx: int = _find_lot_index_by_name(_inspected_node_name)
		if idx >= 0:
			var lot: Dictionary = houses.get_lots()[idx]
			if String(lot.get("zone", "")) == "materials_depot":
				_refresh_lot_inspector()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and current_tool != "inspect":
		_update_ghost((event as InputEventMouseMotion).position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B:
				hud.toggle_budget_panel()
				if _audio_ready:
					audio.play("click", 0.04, -4.5)
			KEY_T: _cycle_time()
			KEY_U: _toggle_xray()
			KEY_M: _toggle_mute()
			KEY_F3: _toggle_quality()
			KEY_F5: _save_city()
			KEY_F9: _load_city()
			KEY_SPACE:
				sim.toggle_pause()
				if _audio_ready:
					audio.play("click", 0.04, -5.0)
			KEY_ESCAPE:
				_road_pending = false
				_selected_tile = Vector2i(999, 999)
				hud.hide_budget_panel()
				hud.select_tool("inspect")
			KEY_1: hud.select_tool("inspect")
			KEY_2: hud.select_tool("road")
			KEY_3: hud.select_tool("residential")
			KEY_4: hud.select_tool("commercial")
			KEY_5: hud.select_tool("industrial")
			KEY_6: hud.select_tool("bulldoze")
			KEY_7: hud.select_tool("expand")


func _find_lot_index_by_name(node_name: String) -> int:
	if node_name.is_empty() or houses == null:
		return -1
	var lots: Array[Dictionary] = houses.get_lots()
	for i in range(lots.size()):
		if String(lots[i].get("node_name", "")) == node_name:
			return i
	return -1


func _init_incident_markers() -> void:
	_incident_root = Node3D.new()
	_incident_root.name = "IncidentMarkers"
	add_child(_incident_root)

	_fire_outer_mat = StandardMaterial3D.new()
	_fire_outer_mat.albedo_color = Color("#ff5a26")
	_fire_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_fire_inner_mat = StandardMaterial3D.new()
	_fire_inner_mat.albedo_color = Color("#ffcb47")
	_fire_inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_robbery_red_mat = StandardMaterial3D.new()
	_robbery_red_mat.albedo_color = Color("#ff3b4a")
	_robbery_red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_robbery_blue_mat = StandardMaterial3D.new()
	_robbery_blue_mat.albedo_color = Color("#3b92ff")
	_robbery_blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_fire_ring_mat = StandardMaterial3D.new()
	_fire_ring_mat.albedo_texture = _radius_ring_tex
	_fire_ring_mat.albedo_color = Color(1.0, 0.36, 0.18, 0.85)
	_fire_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_robbery_ring_mat = StandardMaterial3D.new()
	_robbery_ring_mat.albedo_texture = _radius_ring_tex
	_robbery_ring_mat.albedo_color = Color(0.28, 0.56, 1.0, 0.85)
	_robbery_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_robbery_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_robbery_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED


func _on_incident_started(inc: Dictionary) -> void:
	_create_incident_marker(inc)
	hud.update_incidents(sim.get_active_incidents())
	var is_fire: bool = String(inc.get("type", "fire")) == "fire"
	var covered: bool = bool(inc.get("covered", false))
	var c: Vector2 = inc["center"]
	var y: float = terrain.mesh_height_at(c.x, c.y) + 12.0
	var accent: Color = Color("#ff5b4a") if is_fire else Color("#4e8cff")
	var sub: String = "Equipe local a caminho!" if covered else "Sem cobertura — despache ou construa %s!" % ("Bombeiros" if is_fire else "Polícia")
	_show_toast(String(inc.get("title", "OCORRÊNCIA")).to_upper(), sub, accent)
	fx_text.spawn(Vector3(c.x, y, c.y), String(inc.get("title", "Alerta!")), accent, 4.8, 1.6)
	hud.set_status("%s %s" % [String(inc.get("title", "Ocorrência")), sub])
	if _audio_ready:
		audio.play("error", 0.03, -2.5)
	if _inspected_node_name == String(inc.get("node_name", "")):
		_refresh_lot_inspector()


func _on_incident_resolved(inc: Dictionary, outcome: String, message: String) -> void:
	_remove_incident_marker(int(inc.get("id", -1)))
	hud.update_incidents(sim.get_active_incidents())
	var c: Vector2 = inc["center"]
	var y: float = terrain.mesh_height_at(c.x, c.y) + 11.0
	var ok_outcome: bool = outcome != "failed"
	var fx_col: Color = Color("#56f0a5") if ok_outcome else Color("#ff7b72")
	fx_text.spawn(Vector3(c.x, y, c.y), message, fx_col, 4.2, 1.45)
	hud.set_status(message)
	if outcome == "failed":
		_show_toast("OCORRÊNCIA NÃO ATENDIDA", message, Color("#ff7b72"))
		if _audio_ready:
			audio.play("error", 0.02, -2.0)
	elif _audio_ready:
		audio.play("complete", 0.04, -3.5)
	if _inspected_node_name == String(inc.get("node_name", "")):
		_refresh_lot_inspector()


func _create_incident_marker(inc: Dictionary) -> void:
	var inc_id: int = int(inc.get("id", -1))
	if inc_id < 0 or _incident_root == null:
		return
	_remove_incident_marker(inc_id)

	var node_name: String = String(inc.get("node_name", ""))
	var is_fire: bool = String(inc.get("type", "fire")) == "fire"
	var c: Vector2 = inc["center"]
	var base_y: float = terrain.mesh_height_at(c.x, c.y)
	var b_h := 8.0
	var lot_idx: int = _find_lot_index_by_name(node_name)
	if lot_idx >= 0:
		var lot: Dictionary = houses.get_lots()[lot_idx]
		b_h = houses.get_target_height(String(lot.get("zone", "residential")), int(lot.get("tier", 1)), int(lot.get("style", 0)))

	var marker := Node3D.new()
	marker.name = "Incident_%d" % inc_id
	marker.position = Vector3(c.x, base_y, c.y)
	_incident_root.add_child(marker)

	var ring_mesh := PlaneMesh.new()
	ring_mesh.size = Vector2(2.0, 2.0)
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.scale = Vector3(7.4, 1.0, 7.4)
	ring.position = Vector3(0.0, 0.35, 0.0)
	ring.material_override = _fire_ring_mat if is_fire else _robbery_ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(ring)

	var entry := {
		"node": marker,
		"node_name": node_name,
		"center": c,
		"type": String(inc.get("type", "fire")),
		"top_y": b_h + 2.8,
		"ring": ring,
	}

	if is_fire:
		var outer_mesh := CylinderMesh.new()
		outer_mesh.top_radius = 0.08
		outer_mesh.bottom_radius = 1.65
		outer_mesh.height = 4.2
		outer_mesh.radial_segments = 6

		var inner_mesh := CylinderMesh.new()
		inner_mesh.top_radius = 0.05
		inner_mesh.bottom_radius = 1.05
		inner_mesh.height = 2.9
		inner_mesh.radial_segments = 6

		var flame_a := MeshInstance3D.new()
		flame_a.mesh = outer_mesh
		flame_a.position = Vector3(0.0, b_h * 0.72 + 1.8, 0.0)
		flame_a.material_override = _fire_outer_mat
		flame_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(flame_a)

		var flame_b := MeshInstance3D.new()
		flame_b.mesh = inner_mesh
		flame_b.position = Vector3(0.0, b_h * 0.72 + 1.6, 0.0)
		flame_b.material_override = _fire_inner_mat
		flame_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(flame_b)

		var beacon := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(1.5, 1.5, 1.5)
		beacon.mesh = b_mesh
		beacon.position = Vector3(0.0, b_h + 4.2, 0.0)
		beacon.rotation = Vector3(PI * 0.25, 0.0, PI * 0.25)
		beacon.material_override = _fire_outer_mat
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(beacon)

		entry["flame_a"] = flame_a
		entry["flame_b"] = flame_b
		entry["beacon"] = beacon
	else:
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(1.9, 0.9, 1.2)
		var bar_l := MeshInstance3D.new()
		bar_l.mesh = bar_mesh
		bar_l.position = Vector3(-1.05, b_h + 3.2, 0.0)
		bar_l.material_override = _robbery_red_mat
		bar_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(bar_l)

		var bar_r := MeshInstance3D.new()
		bar_r.mesh = bar_mesh
		bar_r.position = Vector3(1.05, b_h + 3.2, 0.0)
		bar_r.material_override = _robbery_blue_mat
		bar_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(bar_r)

		entry["bar_l"] = bar_l
		entry["bar_r"] = bar_r

	_incident_markers[inc_id] = entry


func _remove_incident_marker(inc_id: int) -> void:
	if not _incident_markers.has(inc_id):
		return
	var entry: Dictionary = _incident_markers[inc_id]
	var node: Node = entry["node"] as Node
	if node != null and is_instance_valid(node):
		node.queue_free()
	_incident_markers.erase(inc_id)


func _remove_incident_markers_for_lot(node_name: String) -> void:
	var to_remove: Array[int] = []
	for key_raw in _incident_markers.keys():
		var inc_id: int = int(key_raw)
		var entry: Dictionary = _incident_markers[inc_id]
		if String(entry.get("node_name", "")) == node_name:
			to_remove.append(inc_id)
	for inc_id in to_remove:
		_remove_incident_marker(inc_id)


func _clear_all_incident_markers() -> void:
	for key_raw in _incident_markers.keys():
		var entry: Dictionary = _incident_markers[key_raw]
		var node: Node = entry["node"] as Node
		if node != null and is_instance_valid(node):
			node.queue_free()
	_incident_markers.clear()


func _realign_incident_markers() -> void:
	for key_raw in _incident_markers.keys():
		var entry: Dictionary = _incident_markers[key_raw]
		var node: Node3D = entry["node"] as Node3D
		if node != null and is_instance_valid(node):
			var c: Vector2 = entry["center"]
			node.position.y = terrain.mesh_height_at(c.x, c.y)


func _update_incident_markers(delta: float) -> void:
	if _incident_markers.is_empty():
		return
	_incident_anim_time += delta
	var flash_a: bool = fmod(_incident_anim_time, 0.56) < 0.28
	var pulse: float = 0.92 + sin(_incident_anim_time * 7.0) * 0.14

	for key_raw in _incident_markers.keys():
		var entry: Dictionary = _incident_markers[key_raw]
		var marker: Node3D = entry["node"] as Node3D
		if marker == null or not is_instance_valid(marker):
			continue
		var ring: MeshInstance3D = entry["ring"] as MeshInstance3D
		if ring != null:
			var rs: float = 7.2 + sin(_incident_anim_time * 5.0) * 0.75
			ring.scale = Vector3(rs, 1.0, rs)
		if String(entry["type"]) == "fire":
			var fa: MeshInstance3D = entry["flame_a"] as MeshInstance3D
			var fb: MeshInstance3D = entry["flame_b"] as MeshInstance3D
			var bc: MeshInstance3D = entry["beacon"] as MeshInstance3D
			if fa != null:
				fa.scale = Vector3(pulse, 0.90 + absf(sin(_incident_anim_time * 11.0)) * 0.35, pulse)
				fa.rotation.y += delta * 2.2
			if fb != null:
				fb.scale = Vector3(0.95 + cos(_incident_anim_time * 13.0) * 0.14, 0.85 + absf(cos(_incident_anim_time * 14.0)) * 0.38, 0.95 + cos(_incident_anim_time * 13.0) * 0.14)
				fb.rotation.y -= delta * 3.1
			if bc != null:
				bc.position.y = float(entry["top_y"]) + 1.4 + sin(_incident_anim_time * 4.5) * 0.55
				bc.rotation.y += delta * 2.4
		else:
			var bl: MeshInstance3D = entry["bar_l"] as MeshInstance3D
			var br: MeshInstance3D = entry["bar_r"] as MeshInstance3D
			if bl != null and br != null:
				bl.material_override = _robbery_red_mat if flash_a else _robbery_blue_mat
				br.material_override = _robbery_blue_mat if flash_a else _robbery_red_mat
				bl.position.y = float(entry["top_y"]) + 0.6 + sin(_incident_anim_time * 4.2) * 0.35
				br.position.y = bl.position.y


func _start_construction_site(
	lot: Dictionary,
	zone: String,
	tier: int,
	yaw: float,
	is_upgrade: bool = false,
	start_ratio: float = 0.0
) -> void:
	var center: Vector2 = lot["center"]
	var node_name: String = String(lot.get("node_name", ""))
	var style: int = int(lot.get("style", 0))
	var level: float = float(lot.get("level", terrain.mesh_height_at(center.x, center.y)))
	var lot_w: float = float(lot.get("width", 10.0))
	var lot_d: float = float(lot.get("depth", 11.0))

	var build_s: float = sim.get_build_duration(zone, tier, is_upgrade)
	var target_h: float = houses.get_target_height(zone, tier, style)
	var base_label: String = houses.get_zone_label(zone)
	var z_label: String = ("Reforma %s" % base_label) if is_upgrade else base_label

	var site = CONSTRUCTION_SCRIPT.new()
	site.name = "Site_%s" % node_name
	site.position = Vector3(center.x, level, center.y)
	site.rotation.y = yaw
	site.visible = not _xray_active
	add_child(site)
	site.setup(Vector2(lot_w, lot_d), target_h, build_s, z_label)

	# Mantem o predio escondido dentro do MultiMesh ate o estagio de acabamento.
	houses.set_lot_reveal(node_name, 0.0, start_ratio)

	var entry := {
		"site": site,
		"node_name": node_name,
		"center": center,
		"target_h": target_h,
		"label": z_label,
		"is_upgrade": is_upgrade,
		"tier": tier,
		"start_ratio": start_ratio,
	}
	site.stage_changed.connect(func(new_stage: int) -> void:
		if _audio_ready:
			audio.play("stage", 0.05, -2.5)
		var stage_txt := "Estrutura" if new_stage == 2 else "Acabamento"
		var cur_y: float = terrain.mesh_height_at(center.x, center.y)
		fx_text.spawn(Vector3(center.x, cur_y + target_h * 0.7 + 4.0, center.y), stage_txt, Color("#ffd86b"), 3.2, 1.15)
	)
	_active_sites.append(entry)


func _is_lot_under_construction(node_name: String) -> bool:
	for entry in _active_sites:
		if String(entry["node_name"]) == node_name:
			return true
	return false


func _cancel_site_for_lot(node_name: String) -> void:
	for i in range(_active_sites.size() - 1, -1, -1):
		var entry: Dictionary = _active_sites[i]
		if String(entry["node_name"]) == node_name:
			var site: Node = entry["site"] as Node
			if site != null and is_instance_valid(site):
				site.queue_free()
			_active_sites.remove_at(i)


func _clear_active_sites() -> void:
	for entry in _active_sites:
		var site: Node = entry["site"] as Node
		if site != null and is_instance_valid(site):
			site.queue_free()
	_active_sites.clear()


func _realign_active_sites() -> void:
	for entry in _active_sites:
		var site: Node3D = entry["site"] as Node3D
		if site != null and is_instance_valid(site):
			var c: Vector2 = entry["center"]
			site.position.y = terrain.mesh_height_at(c.x, c.y)


func _update_active_sites(sim_delta: float) -> void:
	var i: int = _active_sites.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_sites[i]
		var site = entry["site"]
		if site == null or not is_instance_valid(site):
			_active_sites.remove_at(i)
			i -= 1
			continue
		site.advance(sim_delta)
		var node_name: String = String(entry["node_name"])
		var start_ratio: float = float(entry["start_ratio"])
		var reveal: float = float(site.get_building_reveal())
		houses.set_lot_reveal(node_name, reveal, start_ratio)

		if site.finished:
			houses.set_lot_reveal(node_name, 1.0, start_ratio)
			houses.play_lot_pop_in(node_name)
			if houses.finish_construction(node_name):
				sim.recalculate()
				_rebuild_coverage_overlay()
			var c: Vector2 = entry["center"]
			var h: float = terrain.mesh_height_at(c.x, c.y) + float(entry["target_h"]) + 2.5
			var done_txt := "Nível %d!" % int(entry["tier"]) if bool(entry["is_upgrade"]) else "Concluído!"
			fx_text.spawn(Vector3(c.x, h, c.y), done_txt, Color("#56f0a5"), 4.2, 1.45)
			hud.set_status("%s concluído!" % String(entry["label"]))
			if _audio_ready:
				audio.play("complete", 0.0)
			site.queue_free()
			_active_sites.remove_at(i)
			if _inspected_node_name == node_name:
				_refresh_lot_inspector()
		i -= 1


func _create_radius_ring_tex() -> ImageTexture:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - half, float(y) - half).length() / half
			var fill_a: float = 0.14 if d <= 1.0 else 0.0
			var border_a: float = 0.78 * clampf(1.0 - absf(d - 0.965) / 0.030, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(maxf(fill_a, border_a), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _create_ghosts() -> void:
	_ghost_ok_mat = StandardMaterial3D.new()
	_ghost_ok_mat.albedo_color = Color(0.24, 0.90, 0.62, 0.45)
	_ghost_ok_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_ok_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_ok_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_ghost_bad_mat = StandardMaterial3D.new()
	_ghost_bad_mat.albedo_color = Color(0.95, 0.28, 0.24, 0.48)
	_ghost_bad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_bad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_bad_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var lot_box := BoxMesh.new()
	lot_box.size = Vector3(10.0, 0.6, 11.0)
	_ghost_lot = MeshInstance3D.new()
	_ghost_lot.mesh = lot_box
	_ghost_lot.visible = false
	add_child(_ghost_lot)

	var arrow_box := BoxMesh.new()
	arrow_box.size = Vector3(1.6, 0.7, 2.8)
	_ghost_arrow = MeshInstance3D.new()
	_ghost_arrow.mesh = arrow_box
	_ghost_arrow.position = Vector3(0.0, 0.25, 5.2)
	_ghost_lot.add_child(_ghost_arrow)

	var road_box := BoxMesh.new()
	road_box.size = Vector3(8.8, 0.35, 1.0)
	_ghost_road = MeshInstance3D.new()
	_ghost_road.mesh = road_box
	_ghost_road.visible = false
	add_child(_ghost_road)

	var air_box := BoxMesh.new()
	air_box.size = Vector3(LARGE_PROJECTS_SCRIPT.LENGTH, 0.35, LARGE_PROJECTS_SCRIPT.WIDTH)
	_airfield_ghost = MeshInstance3D.new()
	_airfield_ghost.name = "AirfieldBlueprint"
	_airfield_ghost.mesh = air_box
	_airfield_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_airfield_ghost.visible = false
	add_child(_airfield_ghost)

	_ghost_radius_mat = StandardMaterial3D.new()
	_ghost_radius_mat.albedo_texture = _radius_ring_tex
	_ghost_radius_mat.albedo_color = Color(0.24, 0.90, 0.62, 0.65)
	_ghost_radius_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_radius_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_radius_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var r_mesh := PlaneMesh.new()
	r_mesh.size = Vector2(2.0, 2.0)
	_ghost_radius = MeshInstance3D.new()
	_ghost_radius.mesh = r_mesh
	_ghost_radius.material_override = _ghost_radius_mat
	_ghost_radius.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_radius.visible = false
	add_child(_ghost_radius)


func _show_radius_preview(world_pos: Vector3, radius: float, col: Color) -> void:
	if _ghost_radius == null or radius <= 0.1:
		_hide_radius_preview()
		return
	_ghost_radius.visible = true
	_ghost_radius.position = Vector3(world_pos.x, world_pos.y + 0.48, world_pos.z)
	_ghost_radius.scale = Vector3(radius, 1.0, radius)
	_ghost_radius_mat.albedo_color = Color(col.r, col.g, col.b, 0.62)


func _hide_radius_preview() -> void:
	if _ghost_radius != null:
		_ghost_radius.visible = false


func _hide_ghosts() -> void:
	if _ghost_lot != null:
		_ghost_lot.visible = false
	if _ghost_road != null:
		_ghost_road.visible = false
	if _airfield_ghost != null:
		_airfield_ghost.visible = false
	_hide_radius_preview()


func _update_ghost(screen_pos: Vector2) -> void:
	var hit: Dictionary = camera_rig.pick_ground(screen_pos)
	if hit.is_empty():
		_hide_ghosts()
		return
	var raw: Vector3 = hit.get("position", Vector3.ZERO)
	var map_limit: float = float(terrain.HALF_SIZE) - 4.0
	if absf(raw.x) >= map_limit or absf(raw.z) >= map_limit:
		_hide_ghosts()
		return
	if current_tool == "regional_airport":
		_ghost_lot.visible = false
		_ghost_road.visible = false
		_hide_radius_preview()
		var center := Vector2(raw.x, raw.z)
		var quick_ok := not large_projects.has_airport() and sim.get_city_level() >= 7 and sim.can_afford(LARGE_PROJECTS_SCRIPT.AIRPORT_COST)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				quick_ok = quick_ok and terrain.is_world_owned(
						raw.x + sx * LARGE_PROJECTS_SCRIPT.LENGTH * 0.5,
						raw.z + sz * LARGE_PROJECTS_SCRIPT.WIDTH * 0.5)
		_airfield_ghost.visible = true
		_airfield_ghost.position = Vector3(raw.x, raw.y + 0.6, raw.z)
		_airfield_ghost.material_override = _ghost_ok_mat if quick_ok else _ghost_bad_mat
	elif current_tool == "cargo_terminal":
		_ghost_lot.visible = false
		_ghost_road.visible = false
		_airfield_ghost.visible = false
		_hide_radius_preview()
	elif current_tool in BUILD_TOOLS:
		_ghost_road.visible = false
		var network_ok := true
		if current_tool in ["power_plant", "water_plant", "sewage_plant"]:
			var kind := "power" if current_tool == "power_plant" else "water" if current_tool == "water_plant" else "sewer"
			network_ok = utility_network.nearest_installed_distance(kind, Vector2(raw.x, raw.z)) < UTILITY_NETWORK_SCRIPT.SERVICE_RADIUS
		elif current_tool in ["sawmill", "concrete_plant", "steelworks"]:
			network_ok = utility_network.nearest_installed_distance("power", Vector2(raw.x, raw.z)) < 45.0 and utility_network.nearest_installed_distance("water", Vector2(raw.x, raw.z)) < 45.0
		var ok: bool = raw.y >= -1.0 and terrain.is_world_owned(raw.x, raw.z) and not roads.is_on_road(raw, 6.0) and houses.can_place_house(raw) and network_ok and not large_projects.conflicts_lot(Vector2(raw.x, raw.z)) and bool(sim.get_build_unlock(current_tool)["ok"])
		var afford_ok: bool = sim.can_afford(sim.get_zone_cost(current_tool)) and sim.can_afford_materials(sim.get_material_cost(current_tool))
		_ghost_lot.visible = true
		_ghost_lot.position = Vector3(raw.x, raw.y + 0.35, raw.z)
		_ghost_lot.rotation.y = houses.facade_heading_at(raw)
		_ghost_lot.material_override = _ghost_ok_mat if (ok and afford_ok) else _ghost_bad_mat
		_ghost_arrow.material_override = _ghost_lot.material_override
		var radius: float = sim.get_service_radius(current_tool, 1)
		if radius > 0.0:
			var rc: Color = SERVICE_RING_COLORS.get(current_tool, Color("#56f0a5"))
			_show_radius_preview(raw, radius, rc if (ok and afford_ok) else Color("#ff5b4a"))
		else:
			_hide_radius_preview()
	elif current_tool == "bulldoze":
		_ghost_road.visible = false
		_hide_radius_preview()
		var idx: int = houses.get_lot_at(raw, 7.5)
		if idx >= 0:
			var lot: Dictionary = houses.get_lots()[idx]
			var c: Vector2 = lot["center"]
			_ghost_lot.visible = true
			_ghost_lot.position = Vector3(c.x, terrain.mesh_height_at(c.x, c.y) + 2.5, c.y)
			_ghost_lot.rotation.y = 0.0
			_ghost_lot.material_override = _ghost_bad_mat
			_ghost_arrow.material_override = _ghost_bad_mat
		else:
			_ghost_lot.visible = false
	elif current_tool == "road":
		_ghost_lot.visible = false
		_hide_radius_preview()
		var snapped: Vector3 = roads.snap_point(raw)["position"]
		if not _road_pending:
			_ghost_road.visible = true
			_ghost_road.position = Vector3(snapped.x, snapped.y + 0.25, snapped.z)
			_ghost_road.scale = Vector3(1.0, 1.0, 3.0)
			_ghost_road.rotation = Vector3.ZERO
			_ghost_road.material_override = _ghost_ok_mat if terrain.is_world_owned(snapped.x, snapped.z) else _ghost_bad_mat
		else:
			var seg: Vector3 = snapped - _pending_start
			var length: float = Vector2(seg.x, seg.z).length()
			var check: Dictionary = roads.can_build_road(_pending_start, snapped, houses.get_lots())
			if large_projects.road_conflicts(_pending_start, snapped):
				check = {"ok": false, "reason": "Não construa vias sobre a área aeroportuária."}
			var ok: bool = bool(check["ok"])
			_ghost_road.visible = true
			_ghost_road.position = (_pending_start + snapped) * 0.5 + Vector3.UP * 0.25
			_ghost_road.scale = Vector3(1.0, 1.0, maxf(length, 1.5))
			_ghost_road.rotation = Vector3(0.0, atan2(seg.x, seg.z), 0.0)
			_ghost_road.material_override = _ghost_ok_mat if ok else _ghost_bad_mat
			hud.set_status("Rua: %.0f m  |  %s" % [length, "Válida • clique para construir" if ok else String(check["reason"])])
	elif current_tool == "expand":
		_hide_ghosts()
		var tile: Vector2i = terrain.tile_from_world(raw.x, raw.z)
		terrain.set_hovered_tile(tile)
		var info: Dictionary = terrain.get_tile_info(tile)
		if bool(info["owned"]):
			hud.set_status("%s • Já pertence à cidade" % String(info["name"]))
		elif bool(info["can_buy"]):
			hud.set_status("%s • R$ %d mil • clique para inspecionar/comprar" % [String(info["name"]), int(info["cost"]) / 1000])
		else:
			hud.set_status("%s • Bloqueada (compre uma área vizinha primeiro)" % String(info["name"]))
	else:
		_hide_ghosts()


func _cycle_time() -> void:
	_time_index = (_time_index + 1) % TIME_PRESETS.size()
	_apply_time_preset(_time_index)
	sim.emit_snapshot()
	if _audio_ready:
		audio.play("toggle", 0.04, -3.0)


func _toggle_quality() -> void:
	_high_quality = not _high_quality
	_apply_quality_preset(_high_quality)
	sim.emit_snapshot()
	if _audio_ready:
		audio.play("toggle", 0.04, -3.0)


func _toggle_xray() -> void:
	_xray_active = not _xray_active
	underground.set_active(_xray_active)
	if terrain != null:
		terrain.set_xray_mode(_xray_active)
	if houses != null:
		houses.visible = not _xray_active
	if neighborhood_details != null:
		neighborhood_details.visible = not _xray_active
	if vegetation != null:
		vegetation.visible = not _xray_active
	if _incident_root != null:
		_incident_root.visible = not _xray_active
	if _coverage_root != null:
		_coverage_root.visible = not _xray_active and not _coverage_overlay_mode.is_empty()
	if large_projects != null:
		large_projects.visible = not _xray_active
	for entry in _active_sites:
		var site: Node3D = entry["site"] as Node3D
		if site != null and is_instance_valid(site):
			site.visible = not _xray_active
	sim.emit_snapshot()
	_update_status()
	if _audio_ready:
		audio.play("toggle", 0.04, -2.0)


func _on_sim_updated(snap: Dictionary) -> void:
	if snap.has("speed"):
		var sv: int = int(snap["speed"])
		_sim_paused = (sv == 0)
		if sv > 0:
			_sim_speed = float(sv)
	if hud != null:
		hud.update_simulation(snap, String(TIME_PRESETS[_time_index]["name"]), _high_quality, _xray_active, _audio_muted)
	if mission_ui != null and sim != null:
		var board: Array[Dictionary] = sim.get_mission_board()
		mission_ui.update_board(board, sim.get_future_plans())
		if hud != null:
			hud.update_mission_preview(board)
	if hud != null and roads != null and houses != null:
		var road_count: int = int(roads.road_count)
		var lot_count: int = int(houses.house_count)
		if road_count != _dashboard_last_road_count or lot_count != _dashboard_last_lot_count:
			_dashboard_last_road_count = road_count
			_dashboard_last_lot_count = lot_count
			hud.update_city_minimap(roads.get_profiles(), houses.get_lots())
	if government_ui != null and sim != null:
		government_ui.update_board(sim.get_government_board())
	if goods_ui != null and sim != null:
		goods_ui.update_market(sim.get_goods_market())


func _on_tool_changed(tool: String) -> void:
	current_tool = tool
	_road_pending = false
	_airport_demolition_confirm_until_msec = 0
	_inspected_lot_idx = -1
	_inspected_node_name = ""
	_hide_ghosts()
	if tool != "expand":
		_selected_tile = Vector2i(999, 999)
	if terrain != null:
		terrain.set_expand_mode(tool == "expand")
	if hud != null:
		hud.hide_inspector()
	if _audio_ready:
		audio.play("click", 0.05, -4.0)
	_update_status()


func _on_ground_tapped(screen_position: Vector2) -> void:
	var hit: Dictionary = camera_rig.pick_ground(screen_position)
	if hit.is_empty():
		return
	var raw: Vector3 = hit.get("position", Vector3.ZERO)
	var map_limit: float = float(terrain.HALF_SIZE) - 4.0
	if absf(raw.x) >= map_limit or absf(raw.z) >= map_limit:
		return

	if current_tool == "regional_airport":
		var airport_result: Dictionary = large_projects.begin_airport(Vector2(raw.x, raw.z))
		hud.set_status(String(airport_result.get("reason", "Não foi possível iniciar a obra.")))
		if bool(airport_result.get("ok", false)):
			vegetation.clear_segment(
					Vector3(raw.x - LARGE_PROJECTS_SCRIPT.LENGTH * 0.5, 0.0, raw.z),
					Vector3(raw.x + LARGE_PROJECTS_SCRIPT.LENGTH * 0.5, 0.0, raw.z),
					LARGE_PROJECTS_SCRIPT.WIDTH * 0.5 + 5.0)
			_show_toast("AEROPORTO REGIONAL", "Projeto contratado: pista, pátio e terminal.", Color("#f5d47a"))
			audio.play("build")
			_hide_ghosts()
		else:
			audio.play("error", 0.02, -3.0)
		return
	if current_tool == "cargo_terminal":
		if not large_projects.contains(Vector2(raw.x, raw.z)):
			hud.set_status("Clique no aeroporto regional para construir o terminal de cargas.")
			return
		var cargo_result: Dictionary = large_projects.begin_cargo()
		hud.set_status(String(cargo_result.get("reason", "Terminal de cargas indisponível.")))
		if bool(cargo_result.get("ok", false)):
			_show_toast("TERMINAL DE CARGAS", "Segunda etapa contratada.", Color("#f1bb78"))
			audio.play("build")
		else:
			audio.play("error", 0.02, -3.0)
		return

	if current_tool in BUILD_TOOLS:
		var cost: int = sim.get_zone_cost(current_tool)
		var mat_cost: int = sim.get_material_cost(current_tool)
		var goods_recipe: Dictionary = sim.get_goods_recipe(current_tool, 1)
		var unlock: Dictionary = sim.get_build_unlock(current_tool)
		if not bool(unlock["ok"]):
			hud.set_status(String(unlock["reason"]))
			audio.play("error", 0.02, -3.0)
		elif raw.y < -1.0:
			hud.set_status("Não é possível construir na água.")
			audio.play("error", 0.02, -3.0)
		elif not terrain.is_world_owned(raw.x, raw.z):
			hud.set_status("Área ainda não comprada — pressione [7] para expandir.")
			audio.play("error", 0.02, -3.0)
		elif current_tool in ["power_plant", "water_plant", "sewage_plant"] and utility_network.nearest_installed_distance(
				"power" if current_tool == "power_plant" else "water" if current_tool == "water_plant" else "sewer",
				Vector2(raw.x, raw.z)) >= UTILITY_NETWORK_SCRIPT.SERVICE_RADIUS:
			hud.set_status("Instale a rede correspondente em uma rua próxima antes da central.")
			audio.play("error", 0.02, -3.0)
		elif current_tool in ["sawmill", "concrete_plant", "steelworks"] and (
				utility_network.nearest_installed_distance("power", Vector2(raw.x, raw.z)) >= 45.0 or
				utility_network.nearest_installed_distance("water", Vector2(raw.x, raw.z)) >= 45.0):
			hud.set_status("Esta indústria precisa de redes elétrica e de água próximas.")
			audio.play("error", 0.02, -3.0)
		elif roads.is_on_road(raw, 6.0):
			hud.set_status("Lote muito perto da via ou da calçada.")
			audio.play("error", 0.02, -3.0)
		elif large_projects.conflicts_lot(Vector2(raw.x, raw.z)):
			hud.set_status("A construção não pode ocupar o corredor aeroportuário.")
			audio.play("error", 0.02, -3.0)
		elif not sim.can_afford(cost):
			hud.set_status("Caixa insuficiente (precisa de R$ %d mil)." % int(cost / 1000))
			audio.play("error", 0.02, -3.0)
		elif not sim.can_afford_materials(mat_cost):
			hud.set_status("Materiais insuficientes (precisa de %dt — use uma Fábrica ou Depósito)." % mat_cost)
			audio.play("error", 0.02, -3.0)
		elif not sim.can_afford_goods(goods_recipe):
			hud.set_status("Faltam materiais específicos. Abra Mercado [I] para comprar madeira, concreto ou aço.")
			audio.play("error", 0.02, -3.0)
		else:
			var yaw: float = houses.facade_heading_at(raw)
			if houses.add_house(raw, houses.house_count, true, current_tool, 1, true):
				sim.spend(cost)
				if mat_cost > 0:
					sim.spend_materials(mat_cost)
				sim.spend_goods(goods_recipe)
				vegetation.clear_area(Vector2(raw.x, raw.z), 9.0)
				neighborhood_details.rebuild()
				_rebuild_coverage_overlay()
				var lots_after: Array[Dictionary] = houses.get_lots()
				if not lots_after.is_empty():
					var new_lot: Dictionary = lots_after[lots_after.size() - 1]
					_start_construction_site(new_lot, current_tool, 1, yaw, false, 0.0)
				var fx_msg := "-R$ %dk • -%dt" % [int(cost / 1000), mat_cost] if mat_cost > 0 else "-R$ %dk" % int(cost / 1000)
				fx_text.spawn(Vector3(raw.x, raw.y + 4.5, raw.z), fx_msg, Color("#ff8d78"))
				audio.play("build")
				if _xray_active:
					underground.rebuild()
				_update_status()
			else:
				hud.set_status("Lote inválido: fora do mapa ou sobre outra construção.")
				audio.play("error", 0.02, -3.0)
	elif UTILITY_TOOLS.has(current_tool):
		_install_utility_at(raw)
	elif current_tool == "road":
		var snapped: Vector3 = roads.snap_point(raw)["position"]
		if not _road_pending:
			if not terrain.is_world_owned(snapped.x, snapped.z):
				hud.set_status("Área ainda não comprada — pressione [7] para expandir.")
				audio.play("error", 0.02, -3.0)
				return
			_pending_start = snapped
			_road_pending = true
			audio.play("click", 0.04, -3.0)
			hud.set_status("Rua iniciada — clique no ponto final (snap ativo).")
		else:
			var check: Dictionary = roads.can_build_road(_pending_start, snapped, houses.get_lots())
			if large_projects.road_conflicts(_pending_start, snapped):
				check = {"ok": false, "reason": "Corredor reservado ao aeroporto"}
			if not bool(check["ok"]):
				_road_pending = false
				hud.set_status("Rua recusada: %s." % String(check["reason"]))
				audio.play("error", 0.02, -3.0)
			elif not sim.can_afford(CITY_SIM_SCRIPT.ROAD_COST):
				_road_pending = false
				hud.set_status("Caixa insuficiente para nova via (R$ %d mil)." % int(CITY_SIM_SCRIPT.ROAD_COST / 1000))
				audio.play("error", 0.02, -3.0)
			elif roads.build_road(_pending_start, snapped):
				sim.spend(CITY_SIM_SCRIPT.ROAD_COST)
				vegetation.clear_segment(_pending_start, snapped, 9.0)
				houses.realign_to_terrain()
				_realign_active_sites()
				_realign_incident_markers()
				_rebuild_coverage_overlay()
				neighborhood_details.rebuild()
				urban_props.rebuild()
				traffic.rebuild()
				utility_network.sync_roads()
				sim.recalculate()
				var mid: Vector3 = (_pending_start + snapped) * 0.5
				fx_text.spawn(Vector3(mid.x, mid.y + 3.8, mid.z), "-R$ %d mil" % int(CITY_SIM_SCRIPT.ROAD_COST / 1000), Color("#ff9c78"))
				audio.play("road")
				if _xray_active:
					underground.rebuild()
				_road_pending = false
				_hide_ghosts()
				_update_status()
	elif current_tool == "bulldoze":
		if large_projects.contains(Vector2(raw.x, raw.z)):
			var now: int = Time.get_ticks_msec()
			if now > _airport_demolition_confirm_until_msec:
				_airport_demolition_confirm_until_msec = now + 5000
				hud.set_status("Confirmar demolição do aeroporto? Clique novamente sobre a pista em até 5 segundos. Reembolso parcial.")
				return
			_airport_demolition_confirm_until_msec = 0
			var demolish_result: Dictionary = large_projects.demolish_airport()
			if bool(demolish_result.get("ok", false)):
				_show_toast("AEROPORTO DEMOLIDO", "R$ %d de reembolso parcial" % int(demolish_result["refund"]), Color("#e1b879"))
				audio.play("demolish")
				hud.set_status(String(demolish_result["reason"]))
			return
		_airport_demolition_confirm_until_msec = 0
		var lot_index: int = houses.get_lot_at(raw, 7.5)
		if lot_index >= 0:
			_on_demolish_requested(lot_index)
		else:
			_on_road_demolish_requested(raw)
	elif current_tool == "expand":
		var tile: Vector2i = terrain.tile_from_world(raw.x, raw.z)
		_selected_tile = tile
		audio.play("click", 0.04, -4.0)
		_refresh_tile_inspector()
	else:
		if large_projects.contains(Vector2(raw.x, raw.z)):
			hud.show_tile_inspector("Aeroporto Regional",
					large_projects.get_description(), "Empreendimento", false)
			return
		var idx: int = houses.get_lot_at(raw, 7.5)
		if idx >= 0:
			var lot: Dictionary = houses.get_lots()[idx]
			_inspected_lot_idx = idx
			_inspected_node_name = String(lot["node_name"])
			audio.play("click", 0.04, -4.0)
			_refresh_lot_inspector()
		else:
			_inspected_lot_idx = -1
			_inspected_node_name = ""
			_hide_radius_preview()
			hud.hide_inspector()
			hud.set_status("Terreno: x %.0f | z %.0f | altitude %.1f m" % [raw.x, raw.z, raw.y])


func _refresh_lot_inspector() -> void:
	if _inspected_node_name.is_empty():
		return
	var idx: int = _find_lot_index_by_name(_inspected_node_name)
	if idx < 0:
		_inspected_lot_idx = -1
		_inspected_node_name = ""
		_hide_radius_preview()
		hud.hide_inspector()
		return

	_inspected_lot_idx = idx
	var lot: Dictionary = houses.get_lots()[idx]
	var z: String = String(lot.get("zone", "residential"))
	var tier: int = clampi(int(lot.get("tier", 1)), 1, 3)
	var c: Vector2 = lot["center"]
	var under_work: bool = _is_lot_under_construction(_inspected_node_name)
	var z_label: String = houses.get_zone_label(z)
	var tier_label: String = sim.get_tier_label(z, tier)
	var status_extra := " (Em obra)" if under_work else ""

	var lines: Array[String] = []
	lines.append("Lote: %s  •  Nível %d/3" % [_inspected_node_name, tier])
	lines.append("Cota do terreno: %.1f m" % float(lot.get("level", 0.0)))

	match z:
		"factory":
			lines.append("Produção: +%dt de materiais/mês" % (22 * tier))
		"sawmill", "concrete_plant", "steelworks":
			var spec: Dictionary = INDUSTRIAL_GOODS.FACILITIES.get(z, {})
			if not spec.is_empty():
				lines.append("Produção: +%d un. de %s/mês" % [
					int(spec["units"]) * tier, String(spec["good"])])
			lines.append("Exige redes de energia e água. Sem abastecimento suficiente, a produção é suspensa.")
		"materials_depot":
			lines.append("Armazenagem: +%dt • Estoque: %d/%dt" % [200 * tier, sim.materials, sim.materials_cap])
			if under_work:
				lines.append("Conclua a obra para abrir o mercado.")
		"power_plant":
			lines.append("Geração própria: +%d MW de energia" % (380 * tier))
		"water_plant":
			lines.append("Tratamento próprio: +%d unidades de água" % (360 * tier))
		"sewage_plant":
			lines.append("Esgoto tratado: +%d unidades" % (320 * tier))
		"telecom_5g":
			lines.append("Efeito: +30% receita comercial no raio")
		"bus_stop":
			lines.append("Efeito: +12% renda e humor no raio")
		"police":
			lines.append("Efeito: contém assaltos no raio")
		"fire_station":
			lines.append("Efeito: apaga incêndios no raio")
		"school":
			lines.append("Efeito: educação no raio + bônus global")
		"city_hall":
			lines.append("Bônus global: +%d%% renda • +%dt estoque" % [tier * 15, tier * 100])
		"park":
			lines.append("Efeito: lazer, humor e valorização")
		"residential", "commercial", "industrial":
			if z == "industrial":
				lines.append("Produz +%dt de materiais/mês; consome energia e água" % (6 * tier))
			var cov: Dictionary = sim.get_coverage_at(c)
			var tags: Array[String] = []
			if bool(cov["telecom_5g"]): tags.append("5G")
			if bool(cov["bus_stop"]): tags.append("Ônibus")
			if bool(cov["police"]): tags.append("Polícia")
			if bool(cov["fire_station"]): tags.append("Bombeiros")
			if bool(cov["school"]): tags.append("Escola")
			if bool(cov["park"]): tags.append("Parque")
			lines.append("Cobertura: %s" % (", ".join(tags) if not tags.is_empty() else "Nenhuma ainda"))

	var radius: float = sim.get_service_radius(z, tier)
	if radius > 0.0:
		lines.append("Raio de serviço: %.0f m" % radius)
		_show_radius_preview(Vector3(c.x, terrain.mesh_height_at(c.x, c.y), c.y), radius, SERVICE_RING_COLORS.get(z, Color("#56f0a5")))
	else:
		_hide_radius_preview()

	var up_cost: int = sim.get_upgrade_cost(z, tier)
	var up_mat: int = sim.get_upgrade_material_cost(z, tier)
	var up_btn_txt := "Nível máximo"
	var can_up := false
	if tier >= 3:
		lines.append("Evolução: Nível máximo atingido")
	elif under_work:
		lines.append("Evolução: Aguarde o fim da obra")
		up_btn_txt = "Em obra..."
	else:
		var mat_part := " + %dt" % up_mat if up_mat > 0 else ""
		lines.append("Evolução: R$ %d mil%s" % [int(up_cost / 1000), mat_part])
		up_btn_txt = "Evoluir (R$ %dk%s)" % [int(up_cost / 1000), mat_part]
		can_up = sim.can_afford(up_cost) and sim.can_afford_materials(up_mat)

	hud.show_inspector(idx, "%s • %s%s" % [z_label, tier_label, status_extra], "\n".join(lines), up_btn_txt, can_up)

	if z == "materials_depot" and not under_work:
		var prices: Dictionary = sim.get_mat_trade_prices()
		hud.show_market_controls(int(prices["buy_unit"]), int(prices["sell_unit"]), sim.materials, sim.materials_cap, sim.funds)
	else:
		hud.hide_market_controls()

	var inc: Dictionary = sim.get_incident_for_lot(_inspected_node_name)
	if not inc.is_empty():
		var covered: bool = bool(inc.get("covered", false))
		var inc_id: int = int(inc.get("id", -1))
		var d_cost: int = int(inc.get("resolve_cost", 2000))
		if covered:
			var rem_a: int = maxi(1, int(ceilf(float(inc.get("auto_timer", 4.0)))))
			hud.show_incident_action(inc_id, "%s — equipe local a caminho (%ds)" % [String(inc["title"]), rem_a], "Aguardando...", false, false)
		else:
			var rem: int = maxi(0, int(ceilf(float(inc.get("timer", 20.0)))))
			hud.show_incident_action(inc_id, "%s — SEM cobertura (%ds)" % [String(inc["title"]), rem], "Despachar (R$ %dk)" % int(d_cost / 1000), true, sim.can_afford(d_cost))
	else:
		hud.hide_incident_action()


func _on_buy_materials_requested(qty: int) -> void:
	var res: Dictionary = sim.buy_materials(qty)
	if not bool(res["ok"]):
		hud.set_status(String(res["reason"]))
		audio.play("error", 0.02, -3.0)
		return
	var bought: int = int(res["qty"])
	var cost: int = int(res["cost"])
	var msg := "Comprado +%dt de materiais (-R$ %.1f mil)." % [bought, float(cost) / 1000.0]
	hud.set_status(msg)
	_spawn_fx_on_inspected("+%dt mat" % bought, Color("#56f0a5"))
	if _audio_ready:
		audio.play("click", 0.04, -3.0)
	_refresh_lot_inspector()


func _on_sell_materials_requested(qty: int) -> void:
	var res: Dictionary = sim.sell_materials(qty)
	if not bool(res["ok"]):
		hud.set_status(String(res["reason"]))
		audio.play("error", 0.02, -3.0)
		return
	var sold: int = int(res["qty"])
	var gain: int = int(res["gain"])
	var msg := "Vendido -%dt de materiais (+R$ %.1f mil)." % [sold, float(gain) / 1000.0]
	hud.set_status(msg)
	_spawn_fx_on_inspected("+R$ %.1f mil" % (float(gain) / 1000.0), Color("#ffd86b"))
	if _audio_ready:
		audio.play("complete", 0.04, -4.0)
	_refresh_lot_inspector()


func _on_dispatch_incident_requested(incident_id: int) -> void:
	var res: Dictionary = sim.resolve_incident(incident_id, true)
	if not bool(res["ok"]):
		hud.set_status(String(res["reason"]))
		audio.play("error", 0.02, -3.0)
		return
	hud.set_status(String(res.get("message", "Equipe despachada!")))
	_refresh_lot_inspector()


func _spawn_fx_on_inspected(text: String, col: Color) -> void:
	if _inspected_node_name.is_empty():
		return
	var idx: int = _find_lot_index_by_name(_inspected_node_name)
	if idx < 0:
		return
	var lot: Dictionary = houses.get_lots()[idx]
	var c: Vector2 = lot["center"]
	var h: float = terrain.mesh_height_at(c.x, c.y) + houses.get_target_height(String(lot.get("zone", "residential")), int(lot.get("tier", 1)), int(lot.get("style", 0))) + 2.0
	fx_text.spawn(Vector3(c.x, h, c.y), text, col, 3.8, 1.35)


func _refresh_tile_inspector() -> void:
	if not terrain.is_valid_tile(_selected_tile):
		return
	var info: Dictionary = terrain.get_tile_info(_selected_tile)
	var cost: int = int(info["cost"])
	var cost_k: int = int(cost / 1000)
	if bool(info["owned"]):
		hud.show_tile_inspector(String(info["name"]), "Área: 240 × 240 m\nStatus: Pertence à cidade", "Já comprada", false)
	elif not bool(info["can_buy"]):
		hud.show_tile_inspector(String(info["name"]), "Área: 240 × 240 m\nStatus: Bloqueada\nCompre uma área vizinha antes.", "Bloqueada", false)
	else:
		var afford: bool = sim.can_afford(cost)
		var st_txt := "Disponível para compra" if afford else "Caixa insuficiente"
		hud.show_tile_inspector(String(info["name"]), "Área: 240 × 240 m\nValor: R$ %d mil\nStatus: %s" % [cost_k, st_txt], "Comprar (R$ %d mil)" % cost_k, afford)


func _on_buy_tile_requested() -> void:
	if not terrain.is_valid_tile(_selected_tile):
		return
	var info: Dictionary = terrain.get_tile_info(_selected_tile)
	var cost: int = int(info["cost"])
	if not bool(info["can_buy"]):
		hud.set_status("Esta área não pode ser comprada agora.")
		audio.play("error", 0.02, -3.0)
	elif not sim.can_afford(cost):
		hud.set_status("Caixa insuficiente (precisa de R$ %d mil)." % int(cost / 1000))
		audio.play("error", 0.02, -3.0)
	elif terrain.purchase_tile(_selected_tile):
		sim.spend(cost)
		var c: Vector2 = info["center"]
		var h: float = maxf(terrain.mesh_height_at(c.x, c.y), terrain.get_water_level()) + 7.0
		fx_text.spawn(Vector3(c.x, h, c.y), "Nova Área!", Color("#4df5a8"), 7.0, 1.8)
		_show_toast("TERRITÓRIO EXPANDIDO", "%s  •  -R$ %d mil" % [String(info["name"]), int(cost / 1000)], Color("#4df5a8"))
		audio.play("buy_tile", 0.0)
		_refresh_tile_inspector()
		hud.set_status("Nova área adquirida: %s! (-R$ %d mil)" % [String(info["name"]), int(cost / 1000)])


func _on_upgrade_requested(lot_index: int) -> void:
	var lots: Array[Dictionary] = houses.get_lots()
	if lot_index < 0 or lot_index >= lots.size():
		return
	var lot: Dictionary = lots[lot_index]
	var node_name: String = String(lot["node_name"])
	if _is_lot_under_construction(node_name):
		hud.set_status("Aguarde a obra terminar para evoluir este lote.")
		audio.play("error", 0.02, -3.0)
		return
	var zone: String = String(lot.get("zone", "residential"))
	var tier: int = int(lot.get("tier", 1))
	var style: int = int(lot.get("style", 0))
	if tier >= 3:
		hud.set_status("Este lote já atingiu o nível máximo (3).")
		audio.play("error", 0.02, -3.0)
		return
	var unlock: Dictionary = sim.get_upgrade_unlock(zone, tier + 1)
	if not bool(unlock["ok"]):
		hud.set_status(String(unlock["reason"]))
		audio.play("error", 0.02, -3.0)
		return
	var cost: int = sim.get_upgrade_cost(zone, tier)
	var mat_cost: int = sim.get_upgrade_material_cost(zone, tier)
	var goods_recipe: Dictionary = sim.get_goods_recipe(zone, tier + 1)
	if not sim.can_afford(cost):
		hud.set_status("Caixa insuficiente para evoluir (R$ %d mil)." % int(cost / 1000))
		audio.play("error", 0.02, -3.0)
		return
	if not sim.can_afford_materials(mat_cost):
		hud.set_status("Materiais insuficientes para evoluir (precisa de %dt)." % mat_cost)
		audio.play("error", 0.02, -3.0)
		return
	if not sim.can_afford_goods(goods_recipe):
		hud.set_status("Evolução requer madeira, concreto ou aço. Abra Mercado [I].")
		audio.play("error", 0.02, -3.0)
		return

	var prev_h: float = houses.get_target_height(zone, tier, style)
	var next_tier: int = tier + 1
	var new_h: float = houses.get_target_height(zone, next_tier, style)
	var start_ratio: float = clampf(prev_h / maxf(new_h, 0.1), 0.35, 0.85)
	var center: Vector2 = lot["center"]
	var yaw: float = houses.facade_heading_at(Vector3(center.x, 0.0, center.y))

	if houses.upgrade_lot(lot_index, true):
		# Reformas nao podem manter ocorrencias ativas sobre um canteiro.
		sim.cancel_incident_for_lot(node_name)
		_remove_incident_markers_for_lot(node_name)
		hud.update_incidents(sim.get_active_incidents())
		sim.spend(cost)
		if mat_cost > 0:
			sim.spend_materials(mat_cost)
		sim.spend_goods(goods_recipe)
		_rebuild_coverage_overlay()
		var updated_lots: Array[Dictionary] = houses.get_lots()
		if lot_index < updated_lots.size():
			_start_construction_site(updated_lots[lot_index], zone, next_tier, yaw, true, start_ratio)
		var h: float = terrain.mesh_height_at(center.x, center.y) + prev_h + 2.5
		var mat_txt := " • -%dt" % mat_cost if mat_cost > 0 else ""
		fx_text.spawn(Vector3(center.x, h, center.y), "Reforma Nível %d (-R$ %dk%s)" % [next_tier, int(cost / 1000), mat_txt], Color("#ffd86b"), 4.0, 1.5)
		audio.play("upgrade", 0.0)
		hud.set_status("Reforma iniciada para o Nível %d!" % next_tier)
		if _inspected_node_name == node_name:
			_refresh_lot_inspector()


func _on_demolish_requested(lot_index: int) -> void:
	var removed: Dictionary = houses.remove_lot(lot_index)
	if removed.is_empty():
		hud.set_status("Nenhum lote selecionado para demolir.")
		audio.play("error", 0.02, -3.0)
		return
	var node_name: String = String(removed.get("node_name", ""))
	if not node_name.is_empty():
		_cancel_site_for_lot(node_name)
		sim.cancel_incident_for_lot(node_name)
		_remove_incident_markers_for_lot(node_name)
		hud.update_incidents(sim.get_active_incidents())
	if _inspected_node_name == node_name or _inspected_lot_idx == lot_index:
		_inspected_lot_idx = -1
		_inspected_node_name = ""
		_hide_radius_preview()

	var zone: String = String(removed.get("zone", "residential"))
	var refund_val: int = int(sim.get_zone_cost(zone) * 0.5)
	var mat_refund: int = int(floor(float(sim.get_material_cost(zone)) * 0.5))
	sim.refund(refund_val)
	if mat_refund > 0:
		sim.add_materials(mat_refund)
	if removed.has("center"):
		var c: Vector2 = removed["center"]
		var h: float = terrain.mesh_height_at(c.x, c.y) + 5.0
		var fx_txt := "+R$ %dk • +%dt" % [int(refund_val / 1000), mat_refund] if mat_refund > 0 else "+R$ %d mil" % int(refund_val / 1000)
		fx_text.spawn(Vector3(c.x, h, c.y), fx_txt, Color("#ffd86b"), 4.2, 1.45)
	audio.play("demolish")
	neighborhood_details.rebuild()
	_rebuild_coverage_overlay()
	if _xray_active:
		underground.rebuild()
	hud.hide_inspector()
	var mat_msg := " e +%dt de materiais" % mat_refund if mat_refund > 0 else ""
	hud.set_status("Lote demolido (+R$ %d mil%s de reembolso)." % [int(refund_val / 1000), mat_msg])


func _install_utility_at(location: Vector3) -> void:
	var kind: String = String(UTILITY_TOOLS.get(current_tool, ""))
	if kind.is_empty():
		return
	var road_index: int = roads.find_segment_at(location, 6.5)
	if road_index < 0:
		hud.set_status("Selecione um trecho de rua para instalar a rede.")
		audio.play("error", 0.02, -3.0)
		return
	var profiles: Array[Dictionary] = roads.get_profiles()
	var profile: Dictionary = profiles[road_index]
	if utility_network.is_installed(kind, profile):
		hud.set_status("Esta infraestrutura já existe neste trecho.")
		return
	var cost: int = utility_network.segment_cost(kind, profile)
	if not sim.can_afford(cost):
		hud.set_status("Instalação custa R$ %d. Caixa insuficiente." % cost)
		audio.play("error", 0.02, -3.0)
		return
	var installed: Dictionary = utility_network.install(kind, road_index)
	if not bool(installed.get("ok", false)):
		hud.set_status(String(installed.get("reason", "Falha ao instalar a rede.")))
		return
	sim.spend(cost)
	sim.recalculate()
	if _xray_active:
		underground.rebuild()
	audio.play("build")
	_update_status()
	hud.set_status("Rede %s instalada por R$ %d. [U] mostra os dutos." % [kind, cost])


func _on_road_demolish_requested(location: Vector3) -> void:
	var segment_index: int = roads.find_segment_at(location)
	if segment_index < 0:
		hud.set_status("Não existe um trecho de rua neste local.")
		audio.play("error", 0.02, -3.0)
		return
	# Despesa de remocao: demolir nao gera caixa nem materiais.
	var removal_cost: int = sim.get_road_demolition_cost()
	if not sim.can_afford(removal_cost):
		hud.set_status("Demolir via custa R$ %d mil. Caixa insuficiente." % int(removal_cost / 1000))
		audio.play("error", 0.02, -3.0)
		return
	var removed: Dictionary = roads.demolish_segment(segment_index)
	if removed.is_empty():
		return
	sim.spend(removal_cost)
	houses.realign_to_terrain()
	_realign_active_sites()
	_realign_incident_markers()
	neighborhood_details.rebuild()
	urban_props.rebuild()
	traffic.rebuild()
	utility_network.sync_roads()
	sim.recalculate()
	_rebuild_coverage_overlay()
	if _xray_active:
		underground.rebuild()
	var start: Vector3 = removed["from"]
	var end: Vector3 = removed["to"]
	var middle: Vector3 = (start + end) * 0.5
	fx_text.spawn(middle + Vector3.UP * 4.0, "-R$ %d mil" % int(removal_cost / 1000), Color("#ff9c78"))
	audio.play("demolish")
	_update_status()
	hud.set_status("Trecho de via removido. Custo: R$ %d mil." % int(removal_cost / 1000))


func _save_city() -> void:
	# Save v2 nao representa progresso de obras. Nao permitir que F5
	# converta predios inacabados em concluidos apos F9 (Save v3 futuro).
	if not _active_sites.is_empty():
		hud.set_status("Conclua as obras antes de salvar. Save v3 de obras sera implementado separadamente.")
		audio.play("error", 0.02, -3.0)
		return
	var payload: Dictionary = SAVE_CODEC.build_payload(terrain, roads, houses, sim, large_projects)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		hud.set_status("Erro ao gravar arquivo de salvamento.")
		audio.play("error", 0.02, -3.0)
		return
	file.store_string(JSON.stringify(payload, "\t"))
	audio.play("complete", 0.0, -3.0)
	_show_toast("CIDADE SALVA", "%d lotes • %d vias • %d áreas" % [houses.house_count, roads.road_count, terrain.get_owned_tiles().size()], Color("#56f0a5"))
	hud.set_status("Cidade salva com sucesso (%d lotes, %d vias, %d áreas)." % [houses.house_count, roads.road_count, terrain.get_owned_tiles().size()])


func _load_city() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		hud.set_status("Nenhum save encontrado ainda — pressione F5 primeiro.")
		audio.play("error", 0.02, -3.0)
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		hud.set_status("Erro ao ler arquivo de salvamento.")
		audio.play("error", 0.02, -3.0)
		return
	var parsed: Dictionary = SAVE_CODEC.parse_payload(file.get_as_text())
	if parsed.is_empty():
		hud.set_status("Save inválido ou corrompido.")
		audio.play("error", 0.02, -3.0)
		return
	_road_pending = false
	_selected_tile = Vector2i(999, 999)
	_inspected_lot_idx = -1
	_inspected_node_name = ""
	_hide_ghosts()
	_clear_active_sites()
	_clear_all_incident_markers()
	fx_text.clear_all()
	terrain.load_owned_tiles(parsed.get("owned_tiles", [[0, 0]]))
	roads.load_profiles(parsed.get("roads", []))
	houses.load_serialized_lots(parsed.get("lots", []))
	var saved_large = parsed.get("megaprojects", {})
	large_projects.load_state(saved_large if saved_large is Dictionary else {})
	if large_projects.has_airport():
		var air_c: Vector2 = large_projects.get_anchor()
		vegetation.clear_segment(
				Vector3(air_c.x - LARGE_PROJECTS_SCRIPT.LENGTH * 0.5, 0.0, air_c.y),
				Vector3(air_c.x + LARGE_PROJECTS_SCRIPT.LENGTH * 0.5, 0.0, air_c.y),
				LARGE_PROJECTS_SCRIPT.WIDTH * 0.5 + 5.0)
	for p in roads.get_profiles():
		vegetation.clear_segment(p["from"], p["to"], 9.0)
	for lot in houses.get_lots():
		vegetation.clear_area(lot["center"], 9.0)
	neighborhood_details.rebuild()
	urban_props.rebuild()
	traffic.rebuild()
	utility_network.sync_roads()
	_dashboard_last_road_count = -1
	_dashboard_last_lot_count = -1
	sim.apply_save_state(parsed.get("sim", {}))
	if _xray_active:
		underground.rebuild()
	_rebuild_coverage_overlay()
	hud.update_incidents(sim.get_active_incidents())
	hud.hide_inspector()
	audio.play("complete", 0.0, -3.0)
	_show_toast("CIDADE CARREGADA", "%d lotes • %d vias • %d áreas" % [houses.house_count, roads.road_count, terrain.get_owned_tiles().size()], Color("#56f0a5"))
	hud.set_status("Cidade carregada (%d lotes, %d vias, %d áreas)." % [houses.house_count, roads.road_count, terrain.get_owned_tiles().size()])


func _setup_sky_and_light() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.ground_bottom_color = Color("#344432")
	_sky_mat.sun_angle_max = 26.0
	_sky_mat.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.70
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.07
	_env.adjustment_saturation = 1.12
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.12

	var world_env := WorldEnvironment.new()
	world_env.name = "Atmosphere"
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "AfternoonSun"
	_sun.shadow_enabled = false
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.5
	_sun.directional_shadow_max_distance = 420.0
	add_child(_sun)


func _apply_time_preset(idx: int) -> void:
	var p: Dictionary = TIME_PRESETS[idx]
	_sun.rotation_degrees = p["sun_rot"]
	_sun.light_color = p["sun_color"]
	_sun.light_energy = float(p["sun_energy"])
	_sky_mat.sky_top_color = p["sky_top"]
	_sky_mat.sky_horizon_color = p["sky_horizon"]
	_sky_mat.ground_horizon_color = p["ground_horizon"]
	_env.ambient_light_energy = float(p["ambient_energy"])
	_env.fog_light_color = p["fog_color"]
	_env.fog_density = float(p["fog_density"])

	var night: float = float(p["night"])
	if _lamp_mat != null:
		var night_lamp := Color(2.4, 1.9, 1.05) if _high_quality else Color("#ffdf9a")
		_lamp_mat.albedo_color = Color("#b8c2c7").lerp(night_lamp, maxf(0.15, night))
	if _lamp_pool_mmi != null and _lamp_pool_mat != null:
		_lamp_pool_mmi.visible = night > 0.05
		_lamp_pool_mat.albedo_color = Color(1.0, 0.78, 0.42, night * 0.42)
	if houses != null:
		houses.set_night_factor(night)
	if traffic != null:
		traffic.set_night_factor(night)


func _apply_quality_preset(high: bool) -> void:
	_sun.shadow_enabled = high
	_env.glow_enabled = high
	if high:
		_env.glow_intensity = 0.32
		_env.glow_bloom = 0.08
		_env.glow_hdr_threshold = 1.0
	_apply_time_preset(_time_index)


func _build_lake_depth_map(center: Vector3, size: Vector2) -> ImageTexture:
	var res := 64
	var img := Image.create(res, res, false, Image.FORMAT_L8)
	for z_i in range(res):
		var wz: float = center.z + (float(z_i) / float(res - 1) - 0.5) * size.y
		for x_i in range(res):
			var wx: float = center.x + (float(x_i) / float(res - 1) - 0.5) * size.x
			var depth: float = clampf((center.y - terrain.height_at(wx, wz)) / 8.0, 0.0, 1.0)
			img.set_pixel(x_i, z_i, Color(depth, depth, depth))
	return ImageTexture.create_from_image(img)


func _spawn_lake(label: String, pos: Vector3, size: Vector2, base_shader: Shader) -> void:
	var lake_mesh := PlaneMesh.new()
	lake_mesh.size = size
	lake_mesh.subdivide_width = 16
	lake_mesh.subdivide_depth = 16
	var lake_mat := ShaderMaterial.new()
	lake_mat.shader = base_shader
	lake_mat.set_shader_parameter("depth_map", _build_lake_depth_map(pos, size))
	var water := MeshInstance3D.new()
	water.name = label
	water.mesh = lake_mesh
	water.material_override = lake_mat
	water.position = pos
	add_child(water)


func _create_lake() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec3 shallow_color : source_color = vec3(0.11, 0.45, 0.50);
uniform vec3 deep_color : source_color = vec3(0.04, 0.16, 0.28);
uniform vec3 sky_reflect_color : source_color = vec3(0.62, 0.78, 0.90);
varying vec3 v_world_pos;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.45 + TIME * 1.3) * cos(VERTEX.z * 0.38 - TIME * 0.9) * 0.035;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float depth_m = texture(depth_map, UV).r * 8.0;
	vec2 p = v_world_pos.xz;
	float wa = sin(p.x * 1.4 + p.y * 0.9 + TIME * 1.5);
	float wb = cos(p.x * 0.8 - p.y * 1.6 + TIME * 1.15);
	float wc = sin(p.x * 3.1 + p.y * 2.4 - TIME * 2.2) * 0.4;
	NORMAL = normalize(NORMAL + vec3((wa + wc) * 0.045, 0.0, (wb - wc) * 0.045));
	vec3 water_col = mix(shallow_color, deep_color, smoothstep(0.15, 3.6, depth_m));
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
	water_col = mix(water_col, sky_reflect_color, clamp(fresnel * 0.65, 0.0, 0.68));
	float foam = (1.0 - smoothstep(0.05, 0.68, depth_m)) * smoothstep(0.42, 0.88, sin(depth_m * 14.0 - TIME * 2.3 + wa * 1.8) * 0.5 + 0.5) * 0.72;
	water_col = mix(water_col, vec3(0.86, 0.92, 0.94), foam);
	ALBEDO = water_col;
	ROUGHNESS = mix(0.09, 0.45, foam);
	METALLIC = 0.06; SPECULAR = 0.75;
	ALPHA = smoothstep(0.0, 0.22, depth_m) * mix(0.76, 0.96, smoothstep(0.3, 3.0, depth_m));
}
"""
	_spawn_lake("BlueLake", LAKE_POS, LAKE_SIZE, shader)
	for extra in TERRAIN_SCRIPT.EXTRA_LAKES:
		_spawn_lake(String(extra["name"]), extra["pos"], extra["size"], shader)


func _create_radial_glow_tex() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - half, float(y) - half).length() / half
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, pow(clampf(1.0 - d, 0.0, 1.0), 2.2)))
	return ImageTexture.create_from_image(img)


func _create_street_lights() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color("#343e47")
	pole_mat.roughness = 0.48
	pole_mat.metallic = 0.55
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color("#ffdf9a")
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 5.6
	pole_mesh.radial_segments = 6
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.12, 0.12, 1.35)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.38, 0.10, 0.62)
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(9.0, 9.0)
	_lamp_pool_mat = StandardMaterial3D.new()
	_lamp_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lamp_pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lamp_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_lamp_pool_mat.albedo_texture = _create_radial_glow_tex()
	_lamp_pool_mat.albedo_color = Color(1.0, 0.78, 0.42, 0.0)
	var total := 22
	var mm_pole := MultiMesh.new()
	mm_pole.transform_format = MultiMesh.TRANSFORM_3D
	mm_pole.mesh = pole_mesh
	mm_pole.instance_count = total
	var mm_arm := MultiMesh.new()
	mm_arm.transform_format = MultiMesh.TRANSFORM_3D
	mm_arm.mesh = arm_mesh
	mm_arm.instance_count = total
	var mm_head := MultiMesh.new()
	mm_head.transform_format = MultiMesh.TRANSFORM_3D
	mm_head.mesh = head_mesh
	mm_head.instance_count = total
	var mm_pool := MultiMesh.new()
	mm_pool.transform_format = MultiMesh.TRANSFORM_3D
	mm_pool.mesh = pool_mesh
	mm_pool.instance_count = total
	var idx := 0
	for side in [-1.0, 1.0]:
		for i in range(11):
			var x: float = -64.0 + i * 13.0
			var z: float = side * 6.0
			var ground: float = terrain.mesh_height_at(x, z)
			mm_pole.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(x, ground + 2.8, z)))
			mm_arm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(x, ground + 5.55, z - side * 0.62)))
			mm_head.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(x, ground + 5.45, z - side * 1.15)))
			mm_pool.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(x, ground + 0.13, z - side * 1.9)))
			idx += 1
	var group := Node3D.new()
	group.name = "StreetFurniture"
	add_child(group)
	var mmi_pole := MultiMeshInstance3D.new()
	mmi_pole.multimesh = mm_pole
	mmi_pole.material_override = pole_mat
	group.add_child(mmi_pole)
	var mmi_arm := MultiMeshInstance3D.new()
	mmi_arm.multimesh = mm_arm
	mmi_arm.material_override = pole_mat
	group.add_child(mmi_arm)
	var mmi_head := MultiMeshInstance3D.new()
	mmi_head.multimesh = mm_head
	mmi_head.material_override = _lamp_mat
	group.add_child(mmi_head)
	_lamp_pool_mmi = MultiMeshInstance3D.new()
	_lamp_pool_mmi.multimesh = mm_pool
	_lamp_pool_mmi.material_override = _lamp_pool_mat
	_lamp_pool_mmi.visible = false
	group.add_child(_lamp_pool_mmi)


func _update_status() -> void:
	if hud == null:
		return
	var msg := "Explorar • clique em um lote para inspecionar"
	if current_tool in BUILD_TOOLS and sim != null and houses != null:
		var z_label: String = houses.get_zone_label(current_tool)
		var cost_k: int = int(sim.get_zone_cost(current_tool) / 1000)
		var mat_c: int = int(sim.get_material_cost(current_tool))
		var unlock: Dictionary = sim.get_build_unlock(current_tool)
		if not bool(unlock["ok"]):
			msg = String(unlock["reason"])
		else:
			msg = "%s • clique no terreno (R$ %d mil • %dt)" % [z_label, cost_k, mat_c]
	else:
		match current_tool:
			"road": msg = "Rua • clique no início e fim (snap automático, R$ %d mil • 0t)" % int(CITY_SIM_SCRIPT.ROAD_COST / 1000)
			"bulldoze": msg = "Demolir • clique em prédio ou trecho de via (via: R$ %d mil)" % int(sim.get_road_demolition_cost() / 1000)
			"expand": msg = "Áreas • clique em um quadrante verde vizinho para comprar"
			"regional_airport": msg = "Aeroporto regional [Nv7] • 600×160 m • R$ 900 mil • compre todos os setores antes de clicar."
			"cargo_terminal": msg = "Terminal de cargas [Nv8] • clique sobre seu aeroporto concluído."
	if UTILITY_TOOLS.has(current_tool):
		msg = "Rede %s • clique numa rua para instalar por metro (visualize com [U])" % String(UTILITY_TOOLS[current_tool])
	if _xray_active:
		msg = "[RAIO-X SUBSOLO ATIVO]  " + msg
	hud.set_status(msg)