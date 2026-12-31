extends Node3D
## URBARYS: núcleo completo — atmosfera dinâmica, água GLSL, tráfego,
## Raio-X subsolo [U], simulação R/C/I, ghost preview 3D, snap de ruas, save [F5]/load [F9].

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
const CITY_SIM_SCRIPT = preload("res://scripts/city_sim.gd")

const SAVE_PATH := "user://urbarys_save.json"
const LAKE_POS := Vector3(-76.0, -1.2, 57.0)
const LAKE_SIZE := Vector2(54.0, 40.0)

const TIME_PRESETS := [
	{"name": "Manhã", "sun_rot": Vector3(-34.0, -125.0, 0.0), "sun_color": Color("#fff1d6"), "sun_energy": 1.45, "sky_top": Color("#4a8ec2"), "sky_horizon": Color("#dae7ef"), "ground_horizon": Color("#c6cec4"), "ambient_energy": 0.72, "fog_color": Color("#cfe0ea"), "fog_density": 0.0024, "night": 0.0},
	{"name": "Tarde", "sun_rot": Vector3(-48.0, -44.0, 0.0), "sun_color": Color("#ffe2b0"), "sun_energy": 1.60, "sky_top": Color("#3b7eb6"), "sky_horizon": Color("#d9e0d9"), "ground_horizon": Color("#bfc2b2"), "ambient_energy": 0.70, "fog_color": Color("#cbd6d8"), "fog_density": 0.0026, "night": 0.0},
	{"name": "Pôr do Sol", "sun_rot": Vector3(-13.0, -82.0, 0.0), "sun_color": Color("#ff9d57"), "sun_energy": 1.55, "sky_top": Color("#2d4770"), "sky_horizon": Color("#e59d70"), "ground_horizon": Color("#7c635b"), "ambient_energy": 0.56, "fog_color": Color("#c28e76"), "fog_density": 0.0033, "night": 0.55},
	{"name": "Noite", "sun_rot": Vector3(-42.0, 140.0, 0.0), "sun_color": Color("#8da9d8"), "sun_energy": 0.48, "sky_top": Color("#0c1428"), "sky_horizon": Color("#1f2e49"), "ground_horizon": Color("#141a24"), "ambient_energy": 0.34, "fog_color": Color("#182438"), "fog_density": 0.0038, "night": 1.0},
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
var sim
var hud

var current_tool := "inspect"
var _pending_start := Vector3.ZERO
var _road_pending := false
var _xray_active := false

var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _lamp_mat: StandardMaterial3D
var _lamp_pool_mmi: MultiMeshInstance3D
var _lamp_pool_mat: StandardMaterial3D
var _time_index := 1
var _high_quality := false

var _ghost_lot: MeshInstance3D
var _ghost_arrow: MeshInstance3D
var _ghost_road: MeshInstance3D
var _ghost_ok_mat: StandardMaterial3D
var _ghost_bad_mat: StandardMaterial3D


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
	add_child(underground)

	_create_lake()
	_create_street_lights()
	_create_ghosts()

	camera_rig = CAMERA_SCRIPT.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.ground_tapped.connect(_on_ground_tapped)

	hud = HUD_SCRIPT.new()
	hud.name = "GameHUD"
	add_child(hud)

	sim = CITY_SIM_SCRIPT.new()
	sim.name = "CitySim"
	sim.buildings = houses
	sim.roads = roads
	add_child(sim)
	sim.stats_changed.connect(_on_sim_updated)
	sim.milestone_reached.connect(_on_milestone_reached)

	hud.tool_changed.connect(_on_tool_changed)
	hud.zoom_requested.connect(camera_rig.zoom)
	hud.rotate_requested.connect(camera_rig.orbit)
	hud.time_requested.connect(_cycle_time)
	hud.quality_requested.connect(_toggle_quality)
	hud.xray_requested.connect(_toggle_xray)
	hud.speed_requested.connect(sim.set_speed)
	hud.save_requested.connect(_save_city)
	hud.load_requested.connect(_load_city)
	hud.upgrade_requested.connect(_on_upgrade_requested)
	hud.demolish_requested.connect(_on_demolish_requested)

	_apply_time_preset(_time_index)
	_apply_quality_preset(false)
	sim.recalculate()
	_update_status()


func _on_milestone_reached(title: String, reward: int) -> void:
	hud.set_status("Marco atingido: %s (+R$ %d mil)!" % [title, int(reward / 1000)])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and current_tool != "inspect":
		_update_ghost((event as InputEventMouseMotion).position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_T: _cycle_time()
			KEY_U: _toggle_xray()
			KEY_F3: _toggle_quality()
			KEY_F5: _save_city()
			KEY_F9: _load_city()
			KEY_SPACE: sim.toggle_pause()
			KEY_ESCAPE:
				_road_pending = false
				hud.select_tool("inspect")
			KEY_1: hud.select_tool("inspect")
			KEY_2: hud.select_tool("road")
			KEY_3: hud.select_tool("residential")
			KEY_4: hud.select_tool("commercial")
			KEY_5: hud.select_tool("industrial")
			KEY_6: hud.select_tool("bulldoze")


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


func _hide_ghosts() -> void:
	if _ghost_lot != null:
		_ghost_lot.visible = false
	if _ghost_road != null:
		_ghost_road.visible = false


func _update_ghost(screen_pos: Vector2) -> void:
	var hit: Dictionary = camera_rig.pick_ground(screen_pos)
	if hit.is_empty():
		_hide_ghosts()
		return
	var raw: Vector3 = hit.get("position", Vector3.ZERO)
	if current_tool in ["residential", "commercial", "industrial"]:
		_ghost_road.visible = false
		var ok: bool = raw.y >= -1.0 and not roads.is_on_road(raw, 6.0) and houses.can_place_house(raw)
		_ghost_lot.visible = true
		_ghost_lot.position = Vector3(raw.x, raw.y + 0.35, raw.z)
		_ghost_lot.rotation.y = houses.facade_heading_at(raw)
		_ghost_lot.material_override = _ghost_ok_mat if ok else _ghost_bad_mat
		_ghost_arrow.material_override = _ghost_lot.material_override
	elif current_tool == "bulldoze":
		_ghost_road.visible = false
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
		var snapped: Vector3 = roads.snap_point(raw)["position"]
		if not _road_pending:
			_ghost_road.visible = true
			_ghost_road.position = Vector3(snapped.x, snapped.y + 0.25, snapped.z)
			_ghost_road.scale = Vector3(1.0, 1.0, 3.0)
			_ghost_road.rotation = Vector3.ZERO
			_ghost_road.material_override = _ghost_ok_mat
		else:
			var seg: Vector3 = snapped - _pending_start
			var length: float = Vector2(seg.x, seg.z).length()
			var check: Dictionary = roads.can_build_road(_pending_start, snapped, houses.get_lots())
			var ok: bool = bool(check["ok"])
			_ghost_road.visible = true
			_ghost_road.position = (_pending_start + snapped) * 0.5 + Vector3.UP * 0.25
			_ghost_road.scale = Vector3(1.0, 1.0, maxf(length, 1.5))
			_ghost_road.rotation = Vector3(0.0, atan2(seg.x, seg.z), 0.0)
			_ghost_road.material_override = _ghost_ok_mat if ok else _ghost_bad_mat
			hud.set_status("Rua: %.0f m  |  %s" % [length, "Válida • clique para construir" if ok else String(check["reason"])])
	else:
		_hide_ghosts()


func _cycle_time() -> void:
	_time_index = (_time_index + 1) % TIME_PRESETS.size()
	_apply_time_preset(_time_index)
	sim.emit_snapshot()


func _toggle_quality() -> void:
	_high_quality = not _high_quality
	_apply_quality_preset(_high_quality)
	sim.emit_snapshot()


func _toggle_xray() -> void:
	_xray_active = not _xray_active
	underground.set_active(_xray_active)
	if houses != null:
		houses.visible = not _xray_active
	if neighborhood_details != null:
		neighborhood_details.visible = not _xray_active
	if vegetation != null:
		vegetation.visible = not _xray_active
	sim.emit_snapshot()
	_update_status()


func _on_sim_updated(snap: Dictionary) -> void:
	if hud != null:
		hud.update_simulation(snap, String(TIME_PRESETS[_time_index]["name"]), _high_quality, _xray_active)


func _on_tool_changed(tool: String) -> void:
	current_tool = tool
	_road_pending = false
	_hide_ghosts()
	if tool != "inspect" and hud != null:
		hud.hide_inspector()
	_update_status()


func _on_ground_tapped(screen_position: Vector2) -> void:
	var hit: Dictionary = camera_rig.pick_ground(screen_position)
	if hit.is_empty():
		return
	var raw: Vector3 = hit.get("position", Vector3.ZERO)
	if absf(raw.x) >= 116.0 or absf(raw.z) >= 116.0:
		return

	if current_tool in ["residential", "commercial", "industrial"]:
		var cost: int = sim.get_zone_cost(current_tool)
		if raw.y < -1.0:
			hud.set_status("Não é possível construir na água.")
		elif roads.is_on_road(raw, 6.0):
			hud.set_status("Lote muito perto da via ou da calçada.")
		elif not sim.can_afford(cost):
			hud.set_status("Caixa insuficiente (precisa de R$ %d mil)." % int(cost / 1000))
		elif houses.add_house(raw, houses.house_count, true, current_tool, 1):
			sim.spend(cost)
			neighborhood_details.rebuild()
			if _xray_active:
				underground.rebuild()
			_update_status()
		else:
			hud.set_status("Lote inválido: fora do mapa ou sobre outra construção.")
	elif current_tool == "road":
		var snapped: Vector3 = roads.snap_point(raw)["position"]
		if not _road_pending:
			_pending_start = snapped
			_road_pending = true
			hud.set_status("Rua iniciada — clique no ponto final (snap ativo).")
		else:
			var check: Dictionary = roads.can_build_road(_pending_start, snapped, houses.get_lots())
			if not bool(check["ok"]):
				_road_pending = false
				hud.set_status("Rua recusada: %s." % String(check["reason"]))
			elif not sim.can_afford(CITY_SIM_SCRIPT.ROAD_COST):
				_road_pending = false
				hud.set_status("Caixa insuficiente para nova via (R$ 5 mil).")
			elif roads.build_road(_pending_start, snapped):
				sim.spend(CITY_SIM_SCRIPT.ROAD_COST)
				houses.realign_to_terrain()
				neighborhood_details.rebuild()
				urban_props.rebuild()
				traffic.rebuild()
				if _xray_active:
					underground.rebuild()
				_road_pending = false
				_hide_ghosts()
				_update_status()
	elif current_tool == "bulldoze":
		_on_demolish_requested(houses.get_lot_at(raw, 7.5))
	else:
		var idx: int = houses.get_lot_at(raw, 7.5)
		if idx >= 0:
			var lot: Dictionary = houses.get_lots()[idx]
			var z: String = String(lot.get("zone", "residential"))
			var tier: int = int(lot.get("tier", 1))
			var z_label := "Residencial" if z == "residential" else ("Comercial" if z == "commercial" else "Infra / Serviços")
			hud.show_inspector(idx, "%s • Nível %d" % [z_label, tier],
				"Lote: %s\nEvolução: R$ %d mil\nCota: %.1f m" % [String(lot["node_name"]), 8 * tier, float(lot["level"])])
		else:
			hud.hide_inspector()
			hud.set_status("Terreno: x %.0f | z %.0f | altitude %.1f m" % [raw.x, raw.z, raw.y])


func _on_upgrade_requested(lot_index: int) -> void:
	var lots: Array[Dictionary] = houses.get_lots()
	if lot_index < 0 or lot_index >= lots.size():
		return
	var tier: int = int(lots[lot_index].get("tier", 1))
	var cost: int = 8000 * tier
	if tier >= 3:
		hud.set_status("Este lote já atingiu o nível máximo (3).")
	elif not sim.can_afford(cost):
		hud.set_status("Caixa insuficiente para evoluir (R$ %d mil)." % int(cost / 1000))
	elif houses.upgrade_lot(lot_index):
		sim.spend(cost)
		hud.hide_inspector()
		hud.set_status("Edifício evoluído para o Nível %d!" % (tier + 1))


func _on_demolish_requested(lot_index: int) -> void:
	var removed: Dictionary = houses.remove_lot(lot_index)
	if removed.is_empty():
		hud.set_status("Nenhum lote selecionado para demolir.")
		return
	var refund_val: int = int(sim.get_zone_cost(String(removed.get("zone", "residential"))) * 0.5)
	sim.refund(refund_val)
	neighborhood_details.rebuild()
	if _xray_active:
		underground.rebuild()
	hud.hide_inspector()
	hud.set_status("Lote demolido (+R$ %d mil de reembolso)." % int(refund_val / 1000))


func _save_city() -> void:
	var road_data: Array[Dictionary] = []
	for p in roads.get_profiles():
		var f: Vector3 = p["from"]
		var t: Vector3 = p["to"]
		road_data.append({"from": [f.x, f.y, f.z], "to": [t.x, t.y, t.z], "y0": float(p["y0"]), "y1": float(p["y1"])})
	var payload := {"version": 1, "roads": road_data, "lots": houses.serialize_lots(), "sim": sim.get_save_state()}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		hud.set_status("Erro ao gravar arquivo de salvamento.")
		return
	file.store_string(JSON.stringify(payload, "\t"))
	hud.set_status("Cidade salva com sucesso (%d lotes, %d vias)." % [houses.house_count, roads.road_count])


func _load_city() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		hud.set_status("Nenhum save encontrado ainda — pressione F5 primeiro.")
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		hud.set_status("Save inválido ou corrompido.")
		return
	roads.load_profiles(parsed.get("roads", []))
	houses.load_serialized_lots(parsed.get("lots", []))
	neighborhood_details.rebuild()
	urban_props.rebuild()
	traffic.rebuild()
	if _xray_active:
		underground.rebuild()
	sim.apply_save_state(parsed.get("sim", {}))
	hud.hide_inspector()
	hud.set_status("Cidade carregada (%d lotes, %d vias)." % [houses.house_count, roads.road_count])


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
	_env.fog_sky_affect = 0.25

	var world_env := WorldEnvironment.new()
	world_env.name = "Atmosphere"
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "AfternoonSun"
	_sun.shadow_enabled = false
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.5
	_sun.directional_shadow_max_distance = 170.0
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


func _build_lake_depth_map() -> ImageTexture:
	var res := 64
	var img := Image.create(res, res, false, Image.FORMAT_L8)
	for z_i in range(res):
		var wz: float = LAKE_POS.z + (float(z_i) / float(res - 1) - 0.5) * LAKE_SIZE.y
		for x_i in range(res):
			var wx: float = LAKE_POS.x + (float(x_i) / float(res - 1) - 0.5) * LAKE_SIZE.x
			var depth: float = clampf((LAKE_POS.y - terrain.mesh_height_at(wx, wz)) / 8.0, 0.0, 1.0)
			img.set_pixel(x_i, z_i, Color(depth, depth, depth))
	return ImageTexture.create_from_image(img)


func _create_lake() -> void:
	var lake_mesh := PlaneMesh.new()
	lake_mesh.size = LAKE_SIZE
	lake_mesh.subdivide_width = 16
	lake_mesh.subdivide_depth = 16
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
	var lake_mat := ShaderMaterial.new()
	lake_mat.shader = shader
	lake_mat.set_shader_parameter("depth_map", _build_lake_depth_map())
	var water := MeshInstance3D.new()
	water.name = "BlueLake"
	water.mesh = lake_mesh
	water.material_override = lake_mat
	water.position = LAKE_POS
	add_child(water)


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
	match current_tool:
		"road": msg = "Rua • clique no início e fim (snap automático, R$ 5 mil)"
		"residential": msg = "Residencial • clique no terreno (R$ 10 mil)"
		"commercial": msg = "Comercial • clique no terreno (R$ 14 mil)"
		"industrial": msg = "Infra / Serviços • gera energia e água (R$ 18 mil)"
		"bulldoze": msg = "Demolir • clique em um prédio (50% de reembolso)"
	if _xray_active:
		msg = "[RAIO-X SUBSOLO ATIVO]  " + msg
	hud.set_status(msg)