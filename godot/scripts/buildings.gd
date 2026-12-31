extends Node3D
## Biblioteca modular Quaternius Downtown MegaKit + predios de servicos em MultiMesh global:
## poucos draw calls (GT 730), zonas R/C/I + servicos/materiais, evolucao tier 1->3
## ("level" = cota do terreno), construcao/reforma visivel direto no MultiMesh,
## sombra AO falsa, animacao pop-in e janelas noturnas.

const ASSET_FOLDER := "res://assets/quaternius/downtown/Exports/glTF (Godot)/"
const PREFAB_FILES := [
	"Building_Small_1.gltf",
	"Building_Medium_2_001.gltf",
	"Building_Large_2.gltf",
]
const MODULAR_FILES := {
	"wall_store": "Metal_FirstFloor_Wall.gltf",
	"wall_store_win": "Metal_FirstFloor_Window.gltf",
	"wall_trim_win": "Trim_FirstFloor_Window_Columns.gltf",
	"win_brick": "Brick_Inset_Window.gltf",
	"win_brick_curved": "Brick_Window_CurvedDouble.gltf",
	"win_brick_redwhite": "Brick_RedWhite_DoubleWindow.gltf",
	"win_metal_full": "Metal_FullWindow.gltf",
	"win_metal": "Metal_Window.gltf",
	"cornice_brick": "Cornice_Brick_Center.gltf",
	"cornice_metal": "Cornice_Metal_Center.gltf",
	"cornice_trim": "Cornice_Trim_Center.gltf",
	"roof_4": "Roof_4x4.gltf",
	"roof_slate": "Roof_Slate_Center.gltf",
	"door_1": "Door_1.gltf",
	"door_2": "Door_2.gltf",
	"ac": "Prop_ACUnit.gltf",
}

const VALID_ZONES := [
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

const ZONE_LABELS := {
	"residential": "Residencial",
	"commercial": "Comercial",
	"industrial": "Indústria Leve",
	"factory": "Fábrica de Materiais",
	"sawmill": "Serraria",
	"concrete_plant": "Concreteira",
	"steelworks": "Siderúrgica",
	"materials_depot": "Depósito de Materiais",
	"power_plant": "Central de Energia",
	"water_plant": "Estação de Água",
	"sewage_plant": "Tratamento de Esgoto",
	"telecom_5g": "Torre Internet 5G",
	"bus_stop": "Parada de Ônibus",
	"police": "Delegacia de Polícia",
	"fire_station": "Corpo de Bombeiros",
	"school": "Escola",
	"health_center": "Unidade de Saúde",
	"city_hall": "Sede do Governo",
	"park": "Parque / Praça",
}

const LOT_WIDTH := 10.0
const LOT_DEPTH := 11.0
const HIDDEN_SCALE := Vector3(0.001, 0.001, 0.001)
const HIDDEN_Y_OFFSET := -240.0

const FOUNDATION_COLOR := Color("#7f827c")
const PARAPET_COLOR := Color("#8e7969")
const CORNER_COLORS: Array[Color] = [
	Color("#8e5445"),
	Color("#6d625a"),
	Color("#4b535c"),
	Color("#9a806b"),
]

var terrain
var roads
var house_count := 0
var imported_house_count := 0
var loaded_module_keys: Array[String] = []

var _lots: Array[Dictionary] = []
var _lot_name_status: Dictionary = {} # lookup O(1) para ocorrencias; atualizado em mutacoes
var _next_lot_id := 1
var _prefab_templates: Array[Dictionary] = []
var _modular_templates: Dictionary = {}
var _part_meshes: Dictionary = {}
var _glass_materials: Array[StandardMaterial3D] = []
var _glass_cache: Dictionary = {}
var _night_factor := 0.0

var _batch_root: Node3D
var _visual_cache: Dictionary = {}
var _lot_slots: Dictionary = {}
var _lot_visual_state: Dictionary = {}
var _active_tweens: Dictionary = {}

var _box_mat: StandardMaterial3D
var _box_mesh: BoxMesh
var _shadow_mat: StandardMaterial3D
var _shadow_mesh: PlaneMesh
var _tank_mat: StandardMaterial3D
var _tank_mesh: CylinderMesh
var _beacon_mat: StandardMaterial3D
var _beacon_mesh: BoxMesh


func _ready() -> void:
	_box_mat = StandardMaterial3D.new()
	_box_mat.vertex_color_use_as_albedo = true
	_box_mat.roughness = 0.87
	_box_mat.metallic = 0.0

	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE

	# Cilindro unitario colorido (tanques, chamines, torres, troncos, copas, fontes e colunas)
	_tank_mat = StandardMaterial3D.new()
	_tank_mat.vertex_color_use_as_albedo = true
	_tank_mat.roughness = 0.58
	_tank_mat.metallic = 0.16

	_tank_mesh = CylinderMesh.new()
	_tank_mesh.top_radius = 0.5
	_tank_mesh.bottom_radius = 0.5
	_tank_mesh.height = 1.0
	_tank_mesh.radial_segments = 12

	# Luzes / faixas emissivas sem sombra (giroflex, 5G, placas e letreiros)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.vertex_color_use_as_albedo = true
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_beacon_mesh = BoxMesh.new()
	_beacon_mesh.size = Vector3.ONE

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.albedo_texture = _create_contact_shadow_tex()
	_shadow_mat.albedo_color = Color(0.05, 0.07, 0.09, 0.44)

	_shadow_mesh = PlaneMesh.new()
	_shadow_mesh.size = Vector2(1.0, 1.0)

	_batch_root = Node3D.new()
	_batch_root.name = "BatchedCityMeshes"
	add_child(_batch_root)

	_load_assets()


func _create_contact_shadow_tex() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var nx: float = absf(float(x) - half) / half
			var ny: float = absf(float(y) - half) / half
			var d: float = maxf(nx, ny) * 0.72 + Vector2(nx, ny).length() * 0.28
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, clampf(1.0 - smoothstep(0.45, 1.0, d), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _resolve_material(mat: Material) -> Material:
	if not (mat is StandardMaterial3D):
		return mat
	var sm: StandardMaterial3D = mat as StandardMaterial3D
	var mat_name: String = sm.resource_name.to_lower()
	var is_glass: bool = mat_name.contains("glass") or mat_name.contains("window") or (sm.metallic > 0.35 and sm.roughness < 0.35)
	if not is_glass:
		return mat
	var id: int = sm.get_instance_id()
	if not _glass_cache.has(id):
		var dup: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
		dup.emission_enabled = true
		dup.emission = Color("#ffcf7f")
		dup.emission_energy_multiplier = _night_factor * 1.45
		_glass_cache[id] = dup
		_glass_materials.append(dup)
	return _glass_cache[id]


func _collect_meshes(node: Node, local_xf: Transform3D, out: Array[Dictionary]) -> void:
	var xf: Transform3D = local_xf
	if node is Node3D:
		xf = local_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append({"node": node as MeshInstance3D, "xf": xf})
	for child in node.get_children():
		_collect_meshes(child, xf, out)


func _extract_template(scene: PackedScene, template_id: String) -> Dictionary:
	var root_node: Node = scene.instantiate()
	if not (root_node is Node3D):
		root_node.free()
		return {}
	var raw_meshes: Array[Dictionary] = []
	_collect_meshes(root_node, Transform3D.IDENTITY, raw_meshes)
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var found := false
	var parts: Array[Dictionary] = []

	for p_idx in range(raw_meshes.size()):
		var entry: Dictionary = raw_meshes[p_idx]
		var mi: MeshInstance3D = entry["node"]
		var xf: Transform3D = entry["xf"]
		var mesh: Mesh = mi.mesh
		var b: AABB = mi.get_aabb()
		for i in range(8):
			var c: Vector3 = xf * (b.position + Vector3(
				b.size.x * float(i & 1),
				b.size.y * float((i >> 1) & 1),
				b.size.z * float((i >> 2) & 1)
			))
			min_v = min_v.min(c)
			max_v = max_v.max(c)
			found = true

		# MultiMeshInstance3D nao suporta surface override por indice:
		# duplica o recurso Mesh 1x apenas se houver troca (ex.: material de vidro).
		var needs_dup := false
		var resolved_mats: Array[Material] = []
		for s in range(mesh.get_surface_count()):
			var orig_mat: Material = mesh.surface_get_material(s)
			var active_mat: Material = mi.get_active_material(s)
			var res_mat: Material = _resolve_material(active_mat)
			resolved_mats.append(res_mat)
			if res_mat != orig_mat:
				needs_dup = true

		var final_mesh: Mesh = mesh
		if needs_dup:
			final_mesh = mesh.duplicate() as Mesh
			for s in range(resolved_mats.size()):
				if resolved_mats[s] != null:
					final_mesh.surface_set_material(s, resolved_mats[s])

		var batch_key := "%s:%d" % [template_id, p_idx]
		_part_meshes[batch_key] = final_mesh
		parts.append({"batch_key": batch_key, "xf": xf})

	root_node.free()
	if parts.is_empty():
		return {}
	var aabb := AABB(min_v, max_v - min_v) if found else AABB(Vector3.ZERO, Vector3.ZERO)
	return {"parts": parts, "aabb": aabb}


func _load_assets() -> void:
	loaded_module_keys.clear()
	_prefab_templates.clear()
	_modular_templates.clear()
	_part_meshes.clear()

	for p_i in range(PREFAB_FILES.size()):
		var filename: String = PREFAB_FILES[p_i]
		var path: String = ASSET_FOLDER + filename
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is PackedScene:
				var tpl: Dictionary = _extract_template(res as PackedScene, "prefab_%d" % p_i)
				if not tpl.is_empty():
					_prefab_templates.append(tpl)

	for key_raw in MODULAR_FILES.keys():
		var key: String = String(key_raw)
		var path: String = ASSET_FOLDER + String(MODULAR_FILES[key])
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is PackedScene:
				var tpl: Dictionary = _extract_template(res as PackedScene, "mod_" + key)
				if not tpl.is_empty():
					_modular_templates[key] = tpl
					loaded_module_keys.append(key)


func set_night_factor(night: float) -> void:
	_night_factor = clampf(night, 0.0, 1.0)
	for sm in _glass_materials:
		sm.emission_energy_multiplier = _night_factor * 1.45


func get_zone_label(zone: String) -> String:
	return String(ZONE_LABELS.get(zone, "Edifício"))


func get_target_height(zone: String, tier: int = 1, style: int = 0) -> float:
	var t: int = clampi(tier, 1, 3)
	match zone:
		"bus_stop": return 3.6 + float(t - 1) * 0.4
		"park": return 4.8 + float(t - 1) * 1.2
		"materials_depot": return 6.2 + float(t - 1) * 1.8
		"factory": return 7.4 + float(t - 1) * 2.2
		"sawmill": return 6.0 + float(t - 1) * 1.2
		"concrete_plant": return 10.0 + float(t - 1) * 2.0
		"steelworks": return 14.0 + float(t - 1) * 2.5
		"power_plant": return 11.2 + float(t - 1) * 2.8
		"water_plant": return 7.5 + float(t - 1) * 2.2
		"sewage_plant": return 6.8 + float(t - 1) * 2.1
		"telecom_5g": return 16.5 + float(t - 1) * 3.8
		"police": return 6.8 + float(t - 1) * 2.2
		"fire_station": return 8.8 + float(t - 1) * 2.0
		"school": return 6.5 + float(t - 1) * 3.2
		"health_center": return 6.0 + float(t - 1) * 3.6
		"city_hall": return 12.8 + float(t - 1) * 3.4
		"commercial":
			var floors_c: int = clampi(2 + t * 2 + (style % 2), 3, 9)
			return float(floors_c + 1) * 2.7 + 1.2
		"industrial":
			var floors_i: int = clampi(1 + t, 1, 3)
			return float(floors_i + 1) * 2.7 + 2.8
		_:
			var floors_r: int = clampi(1 + t + (style % 2), 2, 7)
			return float(floors_r + 1) * 2.7 + 1.2


func can_place_house(location: Vector3) -> bool:
	if terrain != null:
		if not terrain.is_in_bounds(location.x, location.z, 12.0):
			return false
		if not terrain.is_world_owned(location.x, location.z):
			return false
	elif absf(location.x) > 107.0 or absf(location.z) > 107.0:
		return false
	for lot in _lots:
		var center: Vector2 = lot["center"]
		if absf(location.x - center.x) < LOT_WIDTH + 2.0 and absf(location.z - center.y) < LOT_DEPTH + 2.0:
			return false
	return true


func get_lots() -> Array[Dictionary]:
	return _lots.duplicate(true)


func is_lot_operational(node_name: String) -> bool:
	# Evita varredura e copia profunda por frame.
	return bool(_lot_name_status.get(node_name, false))


func finish_construction(node_name: String) -> bool:
	for lot in _lots:
		if String(lot["node_name"]) == node_name:
			if not bool(lot.get("under_construction", false)):
				return false
			lot["under_construction"] = false
			lot["operational_tier"] = int(lot.get("tier", 1))
			_lot_name_status[node_name] = true
			return true
	return false


func get_lot_at(location: Vector3, radius: float = 7.0) -> int:
	var p := Vector2(location.x, location.z)
	var best_idx := -1
	var best_d := radius
	for i in range(_lots.size()):
		var d: float = p.distance_to(_lots[i]["center"])
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx


func facade_heading_at(location: Vector3) -> float:
	return _facade_heading(location)


func _pick_key(candidates: Array[String], fallback: String) -> String:
	for k in candidates:
		if _modular_templates.has(k):
			return k
	return fallback


func _new_visual_data() -> Dictionary:
	var parts: Array[Dictionary] = []
	var boxes: Array[Dictionary] = []
	var tanks: Array[Dictionary] = []
	var beacons: Array[Dictionary] = []
	var shadows: Array[Transform3D] = []
	return {"parts": parts, "boxes": boxes, "tanks": tanks, "beacons": beacons, "shadows": shadows}


func _emit_template_parts(data: Dictionary, tpl: Dictionary, xf: Transform3D) -> void:
	var dst: Array[Dictionary] = data["parts"]
	var tpl_parts: Array[Dictionary] = tpl["parts"]
	for p in tpl_parts:
		var part_xf: Transform3D = p["xf"]
		dst.append({"batch_key": String(p["batch_key"]), "xf": xf * part_xf})


func _emit_box(data: Dictionary, parent_xf: Transform3D, size: Vector3, pos: Vector3, col: Color) -> void:
	var dst: Array[Dictionary] = data["boxes"]
	dst.append({"xf": parent_xf * Transform3D(Basis.IDENTITY.scaled(size), pos), "color": col})


func _emit_cyl(data: Dictionary, parent_xf: Transform3D, radius: float, height: float, pos: Vector3, col: Color) -> void:
	var dst: Array[Dictionary] = data["tanks"]
	var diam: float = radius * 2.0
	dst.append({"xf": parent_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(diam, height, diam)), pos), "color": col})


func _emit_beacon(data: Dictionary, parent_xf: Transform3D, size: Vector3, pos: Vector3, col: Color) -> void:
	var dst: Array[Dictionary] = data["beacons"]
	dst.append({"xf": parent_xf * Transform3D(Basis.IDENTITY.scaled(size), pos), "color": col})


func _emit_shadow(data: Dictionary, w: float, d: float) -> void:
	var dst: Array[Transform3D] = data["shadows"]
	dst.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w, 1.0, d)), Vector3(0.0, 0.04, 0.0)))


func _emit_tree(data: Dictionary, parent_xf: Transform3D, pos: Vector3, scale_f: float = 1.0) -> void:
	var trunk_h: float = 1.6 * scale_f
	_emit_cyl(data, parent_xf, 0.18 * scale_f, trunk_h, pos + Vector3(0.0, trunk_h * 0.5, 0.0), Color("#6a4a33"))
	_emit_cyl(data, parent_xf, 1.05 * scale_f, 1.15 * scale_f, pos + Vector3(0.0, trunk_h + 0.35 * scale_f, 0.0), Color("#2d7a3e"))
	_emit_cyl(data, parent_xf, 0.72 * scale_f, 0.95 * scale_f, pos + Vector3(0.0, trunk_h + 1.15 * scale_f, 0.0), Color("#3f944a"))


func _emit_module(data: Dictionary, parent_xf: Transform3D, key: String, pos: Vector3, yaw: float, scale_vec: Vector3 = Vector3.ONE) -> void:
	if not _modular_templates.has(key):
		return
	var mod_xf := Transform3D(Basis(Vector3.UP, yaw).scaled_local(scale_vec), pos)
	_emit_template_parts(data, _modular_templates[key], parent_xf * mod_xf)


## Distribui modulos de qualquer largura ao longo de um vao de 8.0m sem frestas.
func _tile_facade(data: Dictionary, parent_xf: Transform3D, key: String, n_dir: Vector3, r_dir: Vector3, face_dist: float, y: float, yaw: float, target_h: float = 0.0) -> void:
	if not _modular_templates.has(key):
		return
	var tpl: Dictionary = _modular_templates[key]
	var b: AABB = tpl["aabb"]
	var w: float = maxf(b.size.x, 0.5)
	var span := 8.0
	var count: int = maxi(1, int(roundf(span / w)))
	var cell_w: float = span / float(count)
	var sx: float = cell_w / w
	var sy: float = 1.0
	if target_h > 0.0 and b.size.y > 0.25 and absf(b.size.y - target_h) > 0.25:
		sy = target_h / b.size.y
	var center_offset_x: float = (b.position.x + b.size.x * 0.5) * sx
	var max_z: float = b.position.z + b.size.z
	for i in range(count):
		var slot_x: float = -span * 0.5 + (float(i) + 0.5) * cell_w
		var pos: Vector3 = n_dir * (face_dist - max_z) + r_dir * (slot_x - center_offset_x) + Vector3.UP * (y - b.position.y * sy)
		_emit_module(data, parent_xf, key, pos, yaw, Vector3(sx, sy, 1.0))


func _build_residential_variety(data: Dictionary, style: int, tier: int) -> bool:
	# Três tipologias para o primeiro nível; os níveis 2/3 migram
	# para sobrados/apartamentos pelo sistema modular existente.
	if tier != 1:
		return false
	var family: int = posmod(style, 6)
	if family > 2:
		return false
	var xf := Transform3D.IDENTITY
	var body := Color("#e4c8aa") if family == 0 else Color("#c3d8d1") if family == 1 else Color("#e5d5c4")
	var trim := Color("#f1efe1") if family != 1 else Color("#445f68")
	_emit_box(data, xf, Vector3(8.8, 0.26, 8.8), Vector3(0.0, 0.13, 0.0), Color("#aeb8ae"))
	var length: float = 7.2 if family == 0 else 6.5 if family == 1 else 8.0
	var width: float = 6.0 if family == 0 else 7.6 if family == 1 else 5.7
	var h: float = 4.0 if family == 0 else 5.4 if family == 1 else 3.9
	_emit_box(data, xf, Vector3(length, h, width), Vector3(0, h * 0.5 + 0.25, -0.6), body)
	_emit_box(data, xf, Vector3(length + 0.4, 0.42, width + 0.6), Vector3(0, h + 0.48, -0.6), trim)
	var door_x: float = -1.7 if family == 0 else 0.0 if family == 1 else 1.9
	_emit_box(data, xf, Vector3(1.25, 2.25, 0.12), Vector3(door_x, 1.45, width * 0.5 - 0.55), Color("#4f626b"))
	for side in [-1.0, 1.0]:
		_emit_box(data, xf, Vector3(1.4, 1.3, 0.13),
			Vector3(side * 2.4, 2.3, width * 0.5 - 0.53), Color("#6aa8ba"))
		_emit_box(data, xf, Vector3(1.55, 0.14, 0.27),
			Vector3(side * 2.4, 1.63, width * 0.5 - 0.47), trim)
	if family == 0:
		_emit_box(data, xf, Vector3(4.0, 0.23, 2.3), Vector3(-2.0, 3.25, 3.4), Color("#607f7a"))
	elif family == 1:
		_emit_box(data, xf, Vector3(2.5, 0.28, 2.0), Vector3(2.5, 3.55, 3.4), Color("#54717b"))
		_emit_box(data, xf, Vector3(1.6, 1.4, 0.2), Vector3(2.5, 4.4, 3.45), Color("#6aa8ba"))
	else:
		_emit_box(data, xf, Vector3(2.4, 2.4, 2.4), Vector3(-2.35, 1.45, 3.3), body)
	_emit_shadow(data, 9.8, 9.8)
	return true


func _build_modular_lot(data: Dictionary, style: int, zone: String, tier: int) -> bool:
	if not _modular_templates.has("roof_4"):
		return false
	var container_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.90), Vector3.ZERO)

	var ground_key: String = _pick_key(["wall_store"], "win_brick")
	var wall_key: String = _pick_key(["win_brick"], "wall_store")
	var cornice_key: String = _pick_key(["cornice_brick"], "")
	var door_key: String = _pick_key(["door_1"], "")
	var use_mansard := false
	var floors: int = clampi(1 + tier * 2 + posmod(style, 3), 2, 9)

	if zone == "commercial":
		ground_key = _pick_key(["wall_store_win", "wall_trim_win", "wall_store"], wall_key)
		wall_key = _pick_key(["win_metal_full", "win_metal", "win_brick_curved"], wall_key)
		cornice_key = _pick_key(["cornice_metal", "cornice_trim", "cornice_brick"], "")
		door_key = _pick_key(["door_2", "door_1"], "")
		floors = clampi(2 + tier * 2 + posmod(style, 3), 3, 11)
	elif zone == "industrial":
		ground_key = _pick_key(["wall_store", "win_brick"], wall_key)
		wall_key = _pick_key(["win_metal", "win_brick_redwhite", "win_brick"], wall_key)
		cornice_key = _pick_key(["cornice_metal", "cornice_brick"], "")
		floors = clampi(1 + tier + posmod(style, 2), 2, 4)
	else:
		var variant := posmod(style + tier, 3)
		if variant == 1:
			wall_key = _pick_key(["win_brick_redwhite", "win_brick"], wall_key)
			cornice_key = _pick_key(["cornice_trim", "cornice_brick"], "")
		elif variant == 2:
			wall_key = _pick_key(["win_brick_curved", "win_brick"], wall_key)
			ground_key = _pick_key(["wall_trim_win", "wall_store"], ground_key)
			use_mansard = _modular_templates.has("roof_slate")

	var base_y := 0.24
	var floor_h := 3.0
	var half := 4.0
	var total_wall_h: float = float(floors + 1) * floor_h

	_emit_box(data, container_xf, Vector3(8.4, 0.30, 8.4), Vector3(0.0, 0.09, 0.0), FOUNDATION_COLOR)

	var sides := [
		{"yaw": 0.0, "axis_n": Vector3(0, 0, 1), "axis_r": Vector3(1, 0, 0), "front": true},
		{"yaw": PI * 0.5, "axis_n": Vector3(1, 0, 0), "axis_r": Vector3(0, 0, -1), "front": false},
		{"yaw": PI, "axis_n": Vector3(0, 0, -1), "axis_r": Vector3(-1, 0, 0), "front": false},
		{"yaw": -PI * 0.5, "axis_n": Vector3(-1, 0, 0), "axis_r": Vector3(0, 0, 1), "front": false},
	]
	for s in sides:
		var yaw: float = float(s["yaw"])
		var n_dir: Vector3 = s["axis_n"]
		var r_dir: Vector3 = s["axis_r"]
		_tile_facade(data, container_xf, ground_key, n_dir, r_dir, half, base_y, yaw, floor_h)
		if bool(s["front"]) and door_key != "":
			var db: AABB = _modular_templates[door_key]["aabb"]
			var cx: float = -(db.position.x + db.size.x * 0.5)
			_emit_module(data, container_xf, door_key, n_dir * (half + 0.09) + r_dir * cx + Vector3.UP * base_y, yaw)
		for f in range(floors):
			_tile_facade(data, container_xf, wall_key, n_dir, r_dir, half, base_y + float(f + 1) * floor_h, yaw, floor_h)
		if cornice_key != "":
			_tile_facade(data, container_xf, cornice_key, n_dir, r_dir, half + 0.14, base_y + total_wall_h - 0.1, yaw, 0.0)
		if use_mansard:
			_tile_facade(data, container_xf, "roof_slate", n_dir, r_dir, half, base_y + total_wall_h + 0.15, yaw, 0.0)

	var corner_col: Color = CORNER_COLORS[posmod(style + tier * 3, CORNER_COLORS.size())]
	for sx_raw in [-1.0, 1.0]:
		var sx: float = float(sx_raw)
		for sz_raw in [-1.0, 1.0]:
			var sz: float = float(sz_raw)
			_emit_box(data, container_xf, Vector3(0.42, total_wall_h + 0.15, 0.42),
					Vector3(sx * 3.92, base_y + total_wall_h * 0.5, sz * 3.92), corner_col)

	var roof_surface_y: float = base_y + total_wall_h + (3.15 if use_mansard else 0.72)
	for rx_raw in [-2.0, 2.0]:
		var rx: float = float(rx_raw)
		for rz_raw in [-2.0, 2.0]:
			var rz: float = float(rz_raw)
			_emit_module(data, container_xf, "roof_4", Vector3(rx, roof_surface_y + 0.2, rz), 0.0)

	if not use_mansard:
		_emit_box(data, container_xf, Vector3(8.2, 0.42, 0.28), Vector3(0.0, roof_surface_y + 0.18, -3.96), PARAPET_COLOR)
		_emit_box(data, container_xf, Vector3(8.2, 0.42, 0.28), Vector3(0.0, roof_surface_y + 0.18, 3.96), PARAPET_COLOR)
		_emit_box(data, container_xf, Vector3(0.28, 0.42, 8.2), Vector3(-3.96, roof_surface_y + 0.18, 0.0), PARAPET_COLOR)
		_emit_box(data, container_xf, Vector3(0.28, 0.42, 8.2), Vector3(3.96, roof_surface_y + 0.18, 0.0), PARAPET_COLOR)

	if _modular_templates.has("ac"):
		var ab: AABB = _modular_templates["ac"]["aabb"]
		_emit_module(data, container_xf, "ac", Vector3(-1.4, roof_surface_y - ab.position.y, -1.2), 0.0)
		_emit_module(data, container_xf, "ac", Vector3(1.1, roof_surface_y - ab.position.y, -1.4), PI * 0.5)

	if zone == "industrial":
		_emit_cyl(data, container_xf, 1.45, 3.2, Vector3(-1.3, roof_surface_y + 1.6, 1.0), Color("#4f748d"))

	# Tipologias que mudam com a evolução sem carregar novas cenas.
	if zone == "residential" and tier >= 2:
		var family: int = posmod(style, 4)
		if family == 0:
			# Apartamentos com sacadas distribuídas pela fachada.
			for floor_idx in range(2, mini(floors + 1, 7), 2):
				var floor_y: float = base_y + float(floor_idx) * floor_h - 0.25
				_emit_box(data, container_xf, Vector3(6.8, 0.22, 1.05),
						Vector3(0, floor_y, 4.28), Color("#c8d3cb"))
				_emit_box(data, container_xf, Vector3(6.9, 0.45, 0.12),
						Vector3(0, floor_y + 0.39, 4.77), Color("#608b98"))
		elif family == 1:
			# Torre de fachada envidraçada.
			for sx in [-3.20, 3.20]:
				_emit_box(data, container_xf, Vector3(0.52, total_wall_h * 0.82, 0.14),
						Vector3(float(sx), base_y + total_wall_h * 0.59, 4.10),
						Color("#5c9bb0"))
		elif family == 2:
			# Condomínio com terraço ajardinado.
			_emit_box(data, container_xf, Vector3(5.8, 0.28, 5.4),
					Vector3(0, roof_surface_y + 0.38, 0), Color("#5e9369"))
			for sx in [-2.5, 2.5]:
				_emit_box(data, container_xf, Vector3(0.75, 1.3, 0.8),
						Vector3(float(sx), roof_surface_y + 1.0, 2.3),
						Color("#377453"))
		else:
			# Fachada com pilastras claras e marquise frontal.
			for sx in [-2.75, 2.75]:
				_emit_box(data, container_xf, Vector3(0.36, total_wall_h * 0.80, 0.32),
						Vector3(float(sx), base_y + total_wall_h * 0.58, 4.15),
						Color("#d7d2c1"))
		if tier == 3:
			_emit_box(data, container_xf, Vector3(3.6, 0.30, 2.8),
					Vector3(0, roof_surface_y + 0.65, 0), Color("#a3c3be"))
	elif zone == "commercial" and tier >= 2:
		# Escritórios ganham identidade própria conforme a verticalização.
		var accent := Color("#56a7b6") if posmod(style, 2) == 0 else Color("#d8b76a")
		_emit_box(data, container_xf, Vector3(6.0, 0.42, 0.35),
				Vector3(0, base_y + floor_h * 1.25, 4.25), accent)
		if tier == 3:
			_emit_box(data, container_xf, Vector3(3.4, 1.1, 3.2),
					Vector3(0, roof_surface_y + 0.65, 0), accent)

	_emit_shadow(data, 9.8, 9.8)
	return true


func _add_prefab_model(data: Dictionary, tpl: Dictionary, style: int, tier: int) -> bool:
	var bounds: AABB = tpl["aabb"]
	var extent: Vector3 = bounds.size
	var footprint: float = maxf(extent.x, extent.z)
	if footprint <= 0.001:
		return false
	var height_limit: float = 12.5 + float(tier - 1) * 4.5
	if style % 3 == 1:
		height_limit += 2.5
	elif style % 3 == 2:
		height_limit += 5.0
	var factor: float = minf(8.2 / footprint, height_limit / maxf(extent.y, 0.01))
	var model_pos := Vector3(
		-(bounds.position.x + extent.x * 0.5) * factor,
		-bounds.position.y * factor + 0.18,
		-(bounds.position.z + extent.z * 0.5) * factor
	)
	var model_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), model_pos)
	_emit_template_parts(data, tpl, model_xf)
	_emit_box(data, Transform3D.IDENTITY, Vector3(8.2, 0.28, 8.2), Vector3(0.0, 0.08, 0.0), FOUNDATION_COLOR)
	_emit_shadow(data, 10.6, 10.6)
	return true


func _build_factory_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var h: float = 3.8 + float(tier - 1) * 1.15
	_emit_box(data, id, Vector3(9.2, 0.30, 9.6), Vector3(0.0, 0.15, 0.0), Color("#6d7174"))
	# Galpao principal com cobertura serrilhada
	_emit_box(data, id, Vector3(6.6, h, 5.2), Vector3(-0.9, 0.30 + h * 0.5, -1.6), Color("#8c5e4b"))
	_emit_box(data, id, Vector3(6.8, 0.36, 5.4), Vector3(-0.9, 0.30 + h + 0.18, -1.6), Color("#464d54"))
	for i in range(3):
		var z_off: float = -3.3 + float(i) * 1.7
		_emit_box(data, id, Vector3(6.4, 0.9, 1.05), Vector3(-0.9, 0.30 + h + 0.72, z_off), Color("#5a636b"))
		_emit_box(data, id, Vector3(6.42, 0.35, 0.16), Vector3(-0.9, 0.30 + h + 0.72, z_off + 0.50), Color("#b7d2de"))
	# Portoes de carga
	_emit_box(data, id, Vector3(1.8, 2.3, 0.18), Vector3(-2.1, 1.45, 1.04), Color("#2d3338"))
	_emit_box(data, id, Vector3(1.8, 2.3, 0.18), Vector3(0.3, 1.45, 1.04), Color("#2d3338"))
	# Chamines com faixa vermelha
	var stack_count: int = 1 if tier == 1 else (2 if tier == 2 else 3)
	for i in range(stack_count):
		var sx: float = 3.2
		var sz: float = -3.4 + float(i) * 1.9
		var sh: float = 6.2 + float(tier) * 1.0
		_emit_cyl(data, id, 0.48, sh, Vector3(sx, 0.30 + sh * 0.5, sz), Color("#70757a"))
		_emit_cyl(data, id, 0.50, 0.75, Vector3(sx, 0.30 + sh - 0.85, sz), Color("#c94a38"))
	# Silos e pilhas de materiais produzidos
	if tier >= 2:
		_emit_cyl(data, id, 0.95, 4.4, Vector3(3.0, 2.5, 1.8), Color("#9ca4ab"))
	_emit_box(data, id, Vector3(1.8, 0.9, 1.2), Vector3(-2.8, 0.75, 2.9), Color("#b85d40"))
	_emit_box(data, id, Vector3(2.1, 0.55, 1.0), Vector3(-0.5, 0.58, 3.0), Color("#b58952"))
	_emit_beacon(data, id, Vector3(0.45, 0.25, 0.45), Vector3(3.2, 0.55 + 6.2 + float(tier) * 1.0, -3.4), Color("#ffb042"))
	_emit_shadow(data, 10.2, 10.6)


func _build_specialized_industry_lot(data: Dictionary, zone: String, tier: int) -> void:
	# Tipologias compactas distintas. Todos os detalhes entram no MultiMesh.
	var xf := Transform3D.IDENTITY
	_emit_box(data, xf, Vector3(9.4, 0.28, 9.8), Vector3(0, 0.14, 0), Color("#657076"))
	match zone:
		"sawmill":
			_emit_box(data, xf, Vector3(6.6, 3.7 + tier * 0.6, 5.4),
					Vector3(-0.9, 2.5 + tier * 0.3, -1.5), Color("#b58b60"))
			_emit_box(data, xf, Vector3(7.1, 0.55, 5.9),
					Vector3(-0.9, 4.5 + tier * 0.6, -1.5), Color("#4f6d59"))
			_emit_box(data, xf, Vector3(2.3, 2.2, 0.15),
					Vector3(-1.2, 1.38, 1.3), Color("#454b47"))
			for i in range(2 + tier):
				var x: float = -2.7 + float(i % 3) * 2.15
				var z: float = 2.2 + float(i / 3) * 0.8
				_emit_box(data, xf, Vector3(1.8, 0.65, 1.1),
						Vector3(x, 0.61, z), Color("#c39a68"))
				_emit_box(data, xf, Vector3(1.8, 0.20, 1.1),
						Vector3(x, 1.02, z), Color("#ddbd8d"))
		"concrete_plant":
			_emit_box(data, xf, Vector3(5.0, 4.1, 5.1),
					Vector3(-1.8, 2.35, -1.4), Color("#8e9a9f"))
			_emit_box(data, xf, Vector3(5.2, 0.32, 5.4),
					Vector3(-1.8, 4.60, -1.4), Color("#456e80"))
			for i in range(mini(tier + 1, 3)):
				var x: float = 1.35 + float(i % 2) * 2.25
				var z: float = -2.5 if i < 2 else 1.8
				var h: float = 6.5 + float(tier) * 0.8
				_emit_cyl(data, xf, 0.94, h, Vector3(x, h * 0.5 + 0.22, z), Color("#c2cdd0"))
				_emit_cyl(data, xf, 1.0, 0.30, Vector3(x, h + 0.23, z), Color("#6c8894"))
			_emit_box(data, xf, Vector3(4.3, 0.65, 1.0),
					Vector3(-0.5, 2.35, 2.5), Color("#bda97b"))
		"steelworks":
			var h: float = 5.0 + float(tier) * 1.3
			_emit_box(data, xf, Vector3(7.2, h, 5.2),
					Vector3(-0.7, h * 0.5 + 0.3, -1.6), Color("#48545e"))
			_emit_box(data, xf, Vector3(7.5, 0.55, 5.5),
					Vector3(-0.7, h + 0.55, -1.6), Color("#879399"))
			for i in range(mini(1 + tier, 3)):
				var x: float = 2.3 + float(i % 2) * 1.0
				var z: float = -2.3 + float(i) * 1.7
				var stack_h: float = 8.0 + float(tier) * 1.9
				_emit_cyl(data, xf, 0.40, stack_h,
						Vector3(x, stack_h * 0.5 + 0.3, z), Color("#626d75"))
				_emit_cyl(data, xf, 0.46, 0.65,
						Vector3(x, stack_h + 0.08, z), Color("#d36a48"))
			_emit_box(data, xf, Vector3(2.6, 2.4, 0.25),
					Vector3(-2.0, 1.58, 1.2), Color("#dd7b45"))
			_emit_box(data, xf, Vector3(5.0, 0.65, 1.9),
					Vector3(0.1, 0.65, 2.8), Color("#84939c"))
	_emit_shadow(data, 10.4, 10.8)


func _build_materials_depot_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var wh_h: float = 3.4 + float(tier - 1) * 1.0
	# Patio cimentado
	_emit_box(data, id, Vector3(9.4, 0.28, 9.8), Vector3(0.0, 0.14, 0.0), Color("#7e8488"))
	# Galpao azul/laranja de compra e venda de materiais
	_emit_box(data, id, Vector3(8.4, wh_h, 4.4), Vector3(0.0, 0.28 + wh_h * 0.5, -2.3), Color("#2a5a85"))
	_emit_box(data, id, Vector3(8.8, 0.46, 4.9), Vector3(0.0, 0.28 + wh_h + 0.23, -2.3), Color("#e58a24"))
	# Marquise/letreiro frontal
	_emit_box(data, id, Vector3(7.6, 0.30, 1.5), Vector3(0.0, 2.8, 0.55), Color("#f0a22e"))
	_emit_beacon(data, id, Vector3(6.2, 0.55, 0.22), Vector3(0.0, 0.28 + wh_h + 0.72, -0.05), Color("#ffd45c"))
	# Portas de despacho
	for ox in [-2.6, 0.0, 2.6]:
		_emit_box(data, id, Vector3(1.8, 2.35, 0.18), Vector3(ox, 1.45, -0.06), Color("#2b333a"))
	# Pilhas visiveis de estoque (tijolo, madeira, cimento e aco)
	_emit_box(data, id, Vector3(1.8, 1.05, 1.4), Vector3(-3.0, 0.80, 2.4), Color("#c25b3d"))
	_emit_box(data, id, Vector3(2.2, 0.75, 1.1), Vector3(-0.4, 0.65, 2.7), Color("#bc8e51"))
	_emit_box(data, id, Vector3(1.6, 0.85, 1.3), Vector3(2.3, 0.70, 2.3), Color("#c9cfd4"))
	_emit_box(data, id, Vector3(2.4, 0.45, 0.65), Vector3(2.2, 0.50, 3.65), Color("#4c6478"))
	if tier >= 2:
		_emit_box(data, id, Vector3(1.8, 0.90, 1.4), Vector3(-3.0, 1.75, 2.4), Color("#d46a49"))
		_emit_box(data, id, Vector3(2.1, 0.60, 1.0), Vector3(-0.4, 1.32, 2.7), Color("#cca163"))
	if tier >= 3:
		_emit_cyl(data, id, 0.85, 4.6, Vector3(3.4, 2.58, -1.2), Color("#bcc4ca"))
		_emit_box(data, id, Vector3(8.6, 0.35, 4.6), Vector3(0.0, 0.28 + wh_h + 1.35, -2.3), Color("#23496d"))
	_emit_shadow(data, 10.2, 10.8)


func _build_power_plant_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	_emit_box(data, id, Vector3(9.4, 0.30, 9.8), Vector3(0.0, 0.15, 0.0), Color("#63686c"))
	# Casa de forca / turbinas
	_emit_box(data, id, Vector3(8.2, 3.8 + float(tier - 1) * 0.9, 3.8), Vector3(0.0, 0.30 + (3.8 + float(tier - 1) * 0.9) * 0.5, 2.2), Color("#4c5761"))
	_emit_box(data, id, Vector3(8.4, 0.32, 0.3), Vector3(0.0, 3.5, 4.12), Color("#e6b92e"))
	# Torres de resfriamento escalonadas
	var tower_positions: Array[Vector2] = [Vector2(-2.2, -1.8)]
	if tier >= 2:
		tower_positions.append(Vector2(2.2, -1.8))
	if tier >= 3:
		tower_positions.append(Vector2(0.0, -3.1))
	for tp in tower_positions:
		var th: float = 7.4 + float(tier) * 1.4
		_emit_cyl(data, id, 2.05, th * 0.38, Vector3(tp.x, 0.30 + th * 0.19, tp.y), Color("#9ea5a8"))
		_emit_cyl(data, id, 1.55, th * 0.42, Vector3(tp.x, 0.30 + th * 0.57, tp.y), Color("#b4babd"))
		_emit_cyl(data, id, 1.72, th * 0.24, Vector3(tp.x, 0.30 + th * 0.88, tp.y), Color("#c6ccce"))
	# Subestacao / transformadores
	_emit_box(data, id, Vector3(1.4, 1.6, 1.2), Vector3(2.8, 1.1, 0.2), Color("#3c464f"))
	_emit_beacon(data, id, Vector3(0.55, 0.32, 0.55), Vector3(-3.3, 4.35 + float(tier - 1) * 0.9, 2.2), Color("#ffcf40"))
	_emit_beacon(data, id, Vector3(1.2, 0.26, 0.22), Vector3(0.0, 4.0, 4.15), Color("#ffe066"))
	_emit_shadow(data, 10.4, 10.8)


func _build_water_plant_lot(data: Dictionary, tier: int) -> void:
	# Estação de tratamento local: reservatórios, filtros e sala de bombas.
	var id := Transform3D.IDENTITY
	_emit_box(data, id, Vector3(9.4, 0.28, 9.8), Vector3(0.0, 0.14, 0.0), Color("#788b8e"))
	_emit_box(data, id, Vector3(7.5, 3.3 + float(tier - 1), 3.3),
		Vector3(0.0, 1.95 + float(tier - 1) * 0.5, 2.2), Color("#d2dee1"))
	_emit_box(data, id, Vector3(8.0, 0.35, 3.5),
		Vector3(0.0, 3.83 + float(tier - 1), 2.2), Color("#438da5"))
	var reservoirs := [Vector2(-2.35, -1.85)]
	if tier >= 2:
		reservoirs.append(Vector2(2.35, -1.85))
	if tier >= 3:
		reservoirs.append(Vector2(0.0, -3.15))
	for pos in reservoirs:
		_emit_cyl(data, id, 1.65, 2.35, Vector3(pos.x, 1.36, pos.y), Color("#5c9bb0"))
		_emit_cyl(data, id, 1.82, 0.24, Vector3(pos.x, 2.64, pos.y), Color("#b0d4db"))
	_emit_box(data, id, Vector3(1.6, 1.9, 0.18), Vector3(0.0, 1.25, 3.9), Color("#437f94"))
	_emit_shadow(data, 10.4, 10.8)


func _build_sewage_plant_lot(data: Dictionary, tier: int) -> void:
	var xf := Transform3D.IDENTITY
	_emit_box(data, xf, Vector3(9.4, 0.32, 9.8), Vector3(0.0, 0.16, 0.0), Color("#526a6c"))
	_emit_box(data, xf, Vector3(3.2, 3.6, 3.4), Vector3(-2.7, 2.1, 2.0), Color("#b6c8bb"))
	_emit_box(data, xf, Vector3(3.6, 0.35, 3.8), Vector3(-2.7, 4.0, 2.0), Color("#3e7567"))
	for i in range(tier):
		var x: float = 1.8 if i % 2 == 0 else -0.8
		var z: float = -2.5 if i < 2 else 0.8
		_emit_cyl(data, xf, 1.6, 1.35, Vector3(x, 0.95, z), Color("#6da5a3"))
		_emit_cyl(data, xf, 1.72, 0.20, Vector3(x, 1.72, z), Color("#b0d8cd"))
	_emit_box(data, xf, Vector3(2.1, 1.9, 0.36), Vector3(0.0, 1.4, 3.3), Color("#489e8d"))
	_emit_shadow(data, 10.4, 10.8)


func _build_telecom_5g_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var h: float = 15.0 + float(tier - 1) * 3.8
	_emit_box(data, id, Vector3(7.6, 0.28, 7.6), Vector3(0.0, 0.14, 0.0), Color("#6d757a"))
	# Abrigo tecnico
	_emit_box(data, id, Vector3(3.2, 2.4, 2.8), Vector3(-1.8, 1.48, 1.8), Color("#dce2e6"))
	_emit_box(data, id, Vector3(1.0, 1.8, 0.14), Vector3(-1.8, 1.18, 3.22), Color("#345063"))
	# Torre metalica escalonada
	_emit_cyl(data, id, 1.05, 1.2, Vector3(0.6, 0.88, -0.4), Color("#586169"))
	_emit_cyl(data, id, 0.58, h * 0.45, Vector3(0.6, 1.4 + h * 0.225, -0.4), Color("#8c99a3"))
	_emit_cyl(data, id, 0.36, h * 0.40, Vector3(0.6, 1.4 + h * 0.65, -0.4), Color("#a8b5bf"))
	_emit_cyl(data, id, 0.18, h * 0.22, Vector3(0.6, 1.4 + h * 0.94, -0.4), Color("#cfd9e0"))
	# Aneis/antenas setoriais brancas + banda ciano 5G
	for ring_i in range(1 + (1 if tier >= 2 else 0)):
		var ry: float = h - 0.6 - float(ring_i) * 2.8
		_emit_cyl(data, id, 1.25, 0.22, Vector3(0.6, ry, -0.4), Color("#4e5a64"))
		for ang_deg in [0.0, 120.0, 240.0]:
			var ang: float = deg_to_rad(ang_deg)
			var px: float = 0.6 + cos(ang) * 1.15
			var pz: float = -0.4 + sin(ang) * 1.15
			_emit_box(data, id, Vector3(0.36, 1.65, 0.62), Vector3(px, ry + 0.1, pz), Color("#eef4f7"))
	_emit_beacon(data, id, Vector3(0.45, 0.45, 0.45), Vector3(0.6, 1.4 + h * 1.08, -0.4), Color("#ff4757"))
	_emit_beacon(data, id, Vector3(0.38, 0.38, 0.38), Vector3(0.6, h - 0.1, -0.4), Color("#38f2ff"))
	_emit_shadow(data, 8.2, 8.2)


func _build_bus_stop_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var w: float = 6.2 + float(tier - 1) * 1.4
	_emit_box(data, id, Vector3(w + 1.8, 0.24, 5.2), Vector3(0.0, 0.12, 1.6), Color("#a4abb0"))
	# Recuo / baia escura de parada na frente (+Z)
	_emit_box(data, id, Vector3(w + 1.8, 0.10, 1.2), Vector3(0.0, 0.18, 4.4), Color("#454c52"))
	# Pilares e cobertura azul-claro
	for sx in [-1.0, 1.0]:
		_emit_box(data, id, Vector3(0.22, 2.7, 0.22), Vector3(sx * (w * 0.44), 1.55, 0.8), Color("#2c3842"))
		_emit_box(data, id, Vector3(0.22, 2.7, 0.22), Vector3(sx * (w * 0.44), 1.55, 2.6), Color("#2c3842"))
	_emit_box(data, id, Vector3(w + 0.6, 0.26, 2.8), Vector3(0.0, 2.95, 1.7), Color("#2471b8"))
	_emit_box(data, id, Vector3(w - 0.3, 2.1, 0.12), Vector3(0.0, 1.45, 0.78), Color("#8ecae6"))
	# Banco de madeira
	_emit_box(data, id, Vector3(w * 0.62, 0.18, 0.58), Vector3(0.0, 0.68, 1.45), Color("#b5814b"))
	# Totem/placa azul
	_emit_cyl(data, id, 0.10, 3.6, Vector3(w * 0.52, 1.9, 3.0), Color("#34404a"))
	_emit_beacon(data, id, Vector3(0.65, 0.65, 0.22), Vector3(w * 0.52, 3.55, 3.0), Color("#38a8ff"))
	if tier >= 2:
		_emit_beacon(data, id, Vector3(w * 0.5, 0.18, 0.20), Vector3(0.0, 2.78, 2.95), Color("#ffe9a3"))
	_emit_shadow(data, w + 2.2, 6.2)


func _build_police_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var h: float = 4.6 + float(tier - 1) * 1.9
	_emit_box(data, id, Vector3(9.2, 0.28, 9.6), Vector3(0.0, 0.14, 0.0), Color("#7f878f"))
	_emit_box(data, id, Vector3(8.0, h, 5.8), Vector3(0.0, 0.28 + h * 0.5, -0.8), Color("#dce4ec"))
	# Faixa institucional azul marinho + base escura
	_emit_box(data, id, Vector3(8.18, 1.15, 5.98), Vector3(0.0, 0.85, -0.8), Color("#1e3f6e"))
	_emit_box(data, id, Vector3(8.22, 0.72, 6.02), Vector3(0.0, 0.28 + h - 0.36, -0.8), Color("#1e3f6e"))
	# Marquise e entrada
	_emit_box(data, id, Vector3(3.8, 0.34, 1.8), Vector3(0.0, 2.9, 2.75), Color("#25589c"))
	_emit_box(data, id, Vector3(2.1, 2.3, 0.18), Vector3(0.0, 1.43, 2.13), Color("#6aa8d6"))
	if tier >= 2:
		_emit_box(data, id, Vector3(3.0, 2.2, 4.4), Vector3(2.5, 0.28 + h + 1.1, -1.2), Color("#cfdbe6"))
	# Antena e barra azul luminosa (giroflex)
	_emit_cyl(data, id, 0.10, 3.6, Vector3(-2.8, 0.28 + h + 1.8, -1.6), Color("#46535e"))
	_emit_beacon(data, id, Vector3(2.6, 0.42, 0.42), Vector3(0.0, 0.28 + h + 0.35, 2.0), Color("#38a8ff"))
	_emit_beacon(data, id, Vector3(0.45, 0.35, 0.45), Vector3(-2.8, 0.28 + h + 3.65, -1.6), Color("#6bc5ff"))
	_emit_shadow(data, 10.0, 10.2)


func _build_fire_station_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var h: float = 4.6 + float(tier - 1) * 1.35
	_emit_box(data, id, Vector3(9.2, 0.28, 9.6), Vector3(0.0, 0.14, 0.0), Color("#7d8082"))
	# Predio principal vermelho e creme
	_emit_box(data, id, Vector3(8.2, h, 5.6), Vector3(0.0, 0.28 + h * 0.5, -0.6), Color("#f0e4d8"))
	_emit_box(data, id, Vector3(8.38, 1.35, 5.78), Vector3(0.0, 0.28 + h - 0.55, -0.6), Color("#c6382b"))
	# Garagens dos caminhoes
	for ox in [-2.3, 0.0, 2.3]:
		_emit_box(data, id, Vector3(1.85, 2.85, 0.20), Vector3(ox, 1.7, 2.24), Color("#333b42"))
	# Torre de mangueiras
	var tower_h: float = 7.6 + float(tier - 1) * 1.7
	_emit_box(data, id, Vector3(2.1, tower_h, 2.1), Vector3(-2.9, 0.28 + tower_h * 0.5, -2.5), Color("#c6382b"))
	_emit_box(data, id, Vector3(2.3, 0.36, 2.3), Vector3(-2.9, 0.28 + tower_h + 0.18, -2.5), Color("#464d54"))
	# Sinalizacao vermelha
	_emit_beacon(data, id, Vector3(2.8, 0.45, 0.38), Vector3(0.0, 0.28 + h + 0.40, 2.08), Color("#ff4c3b"))
	_emit_beacon(data, id, Vector3(0.55, 0.42, 0.55), Vector3(-2.9, 0.28 + tower_h + 0.58, -2.5), Color("#ff5b4a"))
	_emit_shadow(data, 10.2, 10.4)


func _build_school_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	_emit_box(data, id, Vector3(9.4, 0.28, 9.8), Vector3(0.0, 0.14, 0.0), Color("#8c9a82"))
	if tier == 1:
		# Fundamental: predio horizontal acolhedor + quadra
		_emit_box(data, id, Vector3(8.0, 3.6, 4.0), Vector3(0.0, 2.08, -2.2), Color("#ede3c8"))
		_emit_box(data, id, Vector3(8.4, 0.55, 4.4), Vector3(0.0, 4.15, -2.2), Color("#b85d3c"))
		_emit_box(data, id, Vector3(1.8, 2.2, 0.18), Vector3(0.0, 1.38, -0.15), Color("#367d5f"))
		# Quadra simples na frente
		_emit_box(data, id, Vector3(6.2, 0.12, 3.4), Vector3(0.0, 0.34, 2.4), Color("#3c84a8"))
		_emit_box(data, id, Vector3(5.6, 0.14, 2.8), Vector3(0.0, 0.35, 2.4), Color("#d48d46"))
	elif tier == 2:
		# Ensino Medio: 2 blocos mais altos + cobertura esportiva
		_emit_box(data, id, Vector3(8.4, 6.2, 4.2), Vector3(0.0, 3.38, -2.2), Color("#e6dec8"))
		_emit_box(data, id, Vector3(8.7, 0.50, 4.5), Vector3(0.0, 6.72, -2.2), Color("#2d6f85"))
		_emit_box(data, id, Vector3(2.8, 6.8, 2.2), Vector3(0.0, 3.68, -0.4), Color("#d8e3e8"))
		_emit_box(data, id, Vector3(6.8, 0.34, 3.4), Vector3(0.0, 2.75, 2.6), Color("#4f6675"))
		for sx in [-3.1, 3.1]:
			_emit_box(data, id, Vector3(0.28, 2.5, 0.28), Vector3(sx, 1.5, 3.9), Color("#3c464f"))
		_emit_beacon(data, id, Vector3(1.2, 0.45, 0.20), Vector3(0.0, 6.2, 0.72), Color("#ffd866"))
	else:
		# Campus Universitario: complexo em U + torre do relogio + jardins
		_emit_box(data, id, Vector3(8.6, 8.2, 2.8), Vector3(0.0, 4.38, -3.1), Color("#e8e0cf"))
		_emit_box(data, id, Vector3(2.4, 6.6, 4.4), Vector3(-3.1, 3.58, -0.1), Color("#ded5c1"))
		_emit_box(data, id, Vector3(2.4, 6.6, 4.4), Vector3(3.1, 3.58, -0.1), Color("#ded5c1"))
		_emit_box(data, id, Vector3(8.9, 0.55, 3.1), Vector3(0.0, 8.75, -3.1), Color("#2d5f7a"))
		# Torre do relogio central
		_emit_box(data, id, Vector3(2.6, 11.4, 2.6), Vector3(0.0, 5.98, -2.5), Color("#f2ecdc"))
		_emit_cyl(data, id, 1.45, 1.8, Vector3(0.0, 12.6, -2.5), Color("#326f8a"))
		_emit_beacon(data, id, Vector3(0.95, 0.95, 0.18), Vector3(0.0, 10.2, -1.16), Color("#fff1b5"))
		_emit_tree(data, id, Vector3(-1.1, 0.28, 2.8), 0.72)
		_emit_tree(data, id, Vector3(1.1, 0.28, 2.8), 0.72)
	_emit_shadow(data, 10.4, 10.6)


func _build_health_center_lot(data: Dictionary, tier: int) -> void:
	# Posto (Nv1), clinica (Nv2) e hospital (Nv3) com identidade propria.
	var id := Transform3D.IDENTITY
	var h: float = 4.8 + float(tier - 1) * 3.1
	_emit_box(data, id, Vector3(9.3, 0.28, 9.5), Vector3(0.0, 0.14, 0.0), Color("#a9b3ad"))
	_emit_box(data, id, Vector3(8.2, h, 6.4), Vector3(0.0, h * 0.5 + 0.3, -1.0), Color("#e5ecea"))
	_emit_box(data, id, Vector3(8.5, 0.45, 6.7), Vector3(0.0, h + 0.5, -1.0), Color("#417e83"))
	_emit_box(data, id, Vector3(3.6, 0.24, 2.0), Vector3(0.0, 0.39, 3.55), Color("#d3d7d5"))
	_emit_box(data, id, Vector3(1.8, 2.55, 0.18), Vector3(0.0, 1.57, 2.25), Color("#4c9bb1"))
	for i in range(2 + tier):
		var y: float = 2.5 + float(i) * 2.3
		if y > h - 0.6:
			break
		for x in [-2.7, 2.7]:
			_emit_box(data, id, Vector3(1.3, 1.0, 0.14), Vector3(x, y, 2.25), Color("#5caeb5"))
	# Cruz medica em relevo na fachada.
	_emit_box(data, id, Vector3(0.45, 1.6, 0.20), Vector3(0.0, h - 1.15, 2.3), Color("#cc393e"))
	_emit_box(data, id, Vector3(1.5, 0.45, 0.21), Vector3(0.0, h - 1.15, 2.32), Color("#cc393e"))
	if tier >= 2:
		_emit_box(data, id, Vector3(2.8, h - 0.8, 3.5), Vector3(2.5, h * 0.5, -2.5), Color("#d6e5e4"))
	if tier >= 3:
		_emit_box(data, id, Vector3(2.6, h + 3.2, 3.5), Vector3(-2.4, (h + 3.2) * 0.5 + 0.2, -2.5), Color("#cfe2e1"))
	_emit_shadow(data, 10.2, 10.5)


func _build_city_hall_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	var hall_h: float = 5.4 + float(tier - 1) * 1.4
	# Base monumental + escadaria frontal
	_emit_box(data, id, Vector3(9.6, 0.65, 10.0), Vector3(0.0, 0.32, 0.0), Color("#c2c6c4"))
	_emit_box(data, id, Vector3(5.6, 0.34, 1.2), Vector3(0.0, 0.17, 4.4), Color("#d8dbd6"))
	# Corpo neoclassico
	_emit_box(data, id, Vector3(8.6, hall_h, 6.2), Vector3(0.0, 0.65 + hall_h * 0.5, -0.6), Color("#e8e4da"))
	_emit_box(data, id, Vector3(9.0, 0.55, 6.6), Vector3(0.0, 0.65 + hall_h + 0.28, -0.6), Color("#b5afa0"))
	# Colunata frontal branca
	for cx in [-3.1, -1.85, -0.62, 0.62, 1.85, 3.1]:
		_emit_cyl(data, id, 0.28, hall_h - 0.2, Vector3(cx, 0.65 + (hall_h - 0.2) * 0.5, 2.75), Color("#f5f3ed"))
	_emit_box(data, id, Vector3(7.6, 0.65, 1.3), Vector3(0.0, 0.65 + hall_h - 0.1, 2.65), Color("#dcd6c8"))
	# Cupula dourada/cobre escalonada
	var dome_base: float = 0.65 + hall_h + 0.55
	var dome_r: float = 2.0 + float(tier - 1) * 0.35
	_emit_cyl(data, id, dome_r, 2.0 + float(tier - 1) * 0.7, Vector3(0.0, dome_base + 1.0, -0.6), Color("#dcd6c8"))
	_emit_cyl(data, id, dome_r * 0.86, 1.6 + float(tier - 1) * 0.5, Vector3(0.0, dome_base + 2.5 + float(tier - 1) * 0.5, -0.6), Color("#d4a437"))
	_emit_cyl(data, id, 0.32, 2.4, Vector3(0.0, dome_base + 4.0 + float(tier - 1) * 0.7, -0.6), Color("#f0c859"))
	_emit_beacon(data, id, Vector3(0.55, 0.55, 0.55), Vector3(0.0, dome_base + 5.2 + float(tier - 1) * 0.7, -0.6), Color("#ffe985"))
	# Mastros de bandeira
	for sx in [-3.4, 3.4]:
		_emit_cyl(data, id, 0.08, 4.4, Vector3(sx, 2.8, 3.9), Color("#dfe5e8"))
		_emit_box(data, id, Vector3(1.1, 0.62, 0.10), Vector3(sx + (0.55 if sx < 0.0 else -0.55), 4.6, 3.9), Color("#2ea35c" if sx < 0.0 else "#f2c12e"))
	_emit_shadow(data, 10.8, 11.0)


func _build_park_lot(data: Dictionary, tier: int) -> void:
	var id := Transform3D.IDENTITY
	# Gramado cuidado
	_emit_box(data, id, Vector3(9.4, 0.22, 9.8), Vector3(0.0, 0.11, 0.0), Color("#3f8f45"))
	# Caminhos em cruz
	_emit_box(data, id, Vector3(1.6, 0.25, 9.8), Vector3(0.0, 0.13, 0.0), Color("#c9c2b2"))
	_emit_box(data, id, Vector3(9.4, 0.25, 1.6), Vector3(0.0, 0.13, 0.0), Color("#c9c2b2"))
	# Fonte central
	var f_r: float = 1.45 + float(tier - 1) * 0.25
	_emit_cyl(data, id, f_r, 0.55, Vector3(0.0, 0.35, 0.0), Color("#b9bdc0"))
	_emit_cyl(data, id, f_r * 0.78, 0.45, Vector3(0.0, 0.42, 0.0), Color("#3bb4e8"))
	if tier >= 2:
		_emit_cyl(data, id, 0.24, 1.65, Vector3(0.0, 1.25, 0.0), Color("#dce6eb"))
		_emit_beacon(data, id, Vector3(0.45, 0.45, 0.45), Vector3(0.0, 2.2, 0.0), Color("#8be9ff"))
	if tier >= 3:
		_emit_cyl(data, id, 1.0, 0.22, Vector3(0.0, 2.1, 0.0), Color("#d4dbe0"))
	# Arvores nos cantos
	_emit_tree(data, id, Vector3(-3.1, 0.22, -3.1), 0.95)
	_emit_tree(data, id, Vector3(3.1, 0.22, -3.1), 1.05)
	_emit_tree(data, id, Vector3(-3.1, 0.22, 3.1), 0.88)
	_emit_tree(data, id, Vector3(3.1, 0.22, 3.1), 0.98)
	if tier >= 2:
		_emit_tree(data, id, Vector3(-2.6, 0.22, -0.8), 0.68)
		_emit_tree(data, id, Vector3(2.6, 0.22, 0.8), 0.70)
	# Bancos
	_emit_box(data, id, Vector3(1.5, 0.32, 0.48), Vector3(-2.0, 0.38, 1.45), Color("#9c6d3e"))
	_emit_box(data, id, Vector3(1.5, 0.32, 0.48), Vector3(2.0, 0.38, -1.45), Color("#9c6d3e"))
	_emit_shadow(data, 9.6, 10.0)


func _populate_lot_visual(node_name: String, style: int, zone: String, tier: int) -> bool:
	var data: Dictionary = _new_visual_data()
	var placed := false

	match zone:
		"factory":
			_build_factory_lot(data, tier)
			placed = true
		"sawmill", "concrete_plant", "steelworks":
			_build_specialized_industry_lot(data, zone, tier)
			placed = true
		"materials_depot":
			_build_materials_depot_lot(data, tier)
			placed = true
		"power_plant":
			_build_power_plant_lot(data, tier)
			placed = true
		"water_plant":
			_build_water_plant_lot(data, tier)
			placed = true
		"sewage_plant":
			_build_sewage_plant_lot(data, tier)
			placed = true
		"telecom_5g":
			_build_telecom_5g_lot(data, tier)
			placed = true
		"bus_stop":
			_build_bus_stop_lot(data, tier)
			placed = true
		"police":
			_build_police_lot(data, tier)
			placed = true
		"fire_station":
			_build_fire_station_lot(data, tier)
			placed = true
		"school":
			_build_school_lot(data, tier)
			placed = true
		"health_center":
			_build_health_center_lot(data, tier)
			placed = true
		"city_hall":
			_build_city_hall_lot(data, tier)
			placed = true
		"park":
			_build_park_lot(data, tier)
			placed = true
		_:
			if zone == "residential":
				placed = _build_residential_variety(data, style, tier)
			if not placed and zone == "commercial" and _prefab_templates.size() > 0 and tier >= 2 and style % 2 == 0:
				placed = _add_prefab_model(data, _prefab_templates[posmod(style, _prefab_templates.size())], style, tier)
			elif not placed and zone == "residential" and _prefab_templates.size() > 0 and tier >= 2 and style % 5 == 0:
				placed = _add_prefab_model(data, _prefab_templates[posmod(int(style / 4), _prefab_templates.size())], style, tier)
			if not placed:
				placed = _build_modular_lot(data, style, zone, tier)
			if not placed and _prefab_templates.size() > 0:
				placed = _add_prefab_model(data, _prefab_templates[posmod(style, _prefab_templates.size())], style, tier)
			if not placed:
				_emit_box(data, Transform3D.IDENTITY, Vector3(7.0, 0.35, 7.0), Vector3(0.0, 0.14, 0.0), FOUNDATION_COLOR)
				_emit_box(data, Transform3D.IDENTITY, Vector3(6.6, 4.4, 6.6), Vector3(0.0, 2.5, 0.0), CORNER_COLORS[posmod(style, CORNER_COLORS.size())])

	_visual_cache[node_name] = data
	return placed


func _effective_lot_xf(home: Node3D, node_name: String) -> Transform3D:
	var st: Dictionary = _lot_visual_state.get(node_name, {})
	var vis: bool = bool(st.get("visible", true))
	var sc: Vector3 = st.get("scale", Vector3.ONE)
	if not vis:
		return Transform3D(
			home.transform.basis.scaled_local(HIDDEN_SCALE),
			home.transform.origin + Vector3(0.0, HIDDEN_Y_OFFSET, 0.0)
		)
	var safe_sc := Vector3(maxf(sc.x, 0.001), maxf(sc.y, 0.001), maxf(sc.z, 0.001))
	return Transform3D(home.transform.basis.scaled_local(safe_sc), home.transform.origin)


func _sync_lot_slots(node_name: String) -> void:
	if not _lot_slots.has(node_name):
		return
	var home: Node3D = get_node_or_null(node_name) as Node3D
	if home == null:
		return
	var eff_xf: Transform3D = _effective_lot_xf(home, node_name)
	var slots: Array[Dictionary] = _lot_slots[node_name]
	for slot in slots:
		var mm: MultiMesh = slot["mm"]
		var idx: int = int(slot["idx"])
		if is_instance_valid(mm) and idx < mm.instance_count:
			mm.set_instance_transform(idx, eff_xf * (slot["local_xf"] as Transform3D))


func _compute_custom_aabb_points(points: Array[Vector3], pad_xz: float = 24.0, pad_y_top: float = 48.0) -> AABB:
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	for o in points:
		min_p = min_p.min(o)
		max_p = max_p.max(o)
	return AABB(
		min_p - Vector3(pad_xz, 20.0, pad_xz),
		(max_p - min_p) + Vector3(pad_xz * 2.0, pad_y_top, pad_xz * 2.0)
	)


func _record_slot(node_name: String, mm: MultiMesh, idx: int, local_xf: Transform3D) -> void:
	if not _lot_slots.has(node_name):
		var empty_slots: Array[Dictionary] = []
		_lot_slots[node_name] = empty_slots
	var arr: Array[Dictionary] = _lot_slots[node_name]
	arr.append({"mm": mm, "idx": idx, "local_xf": local_xf})


func _rebuild_batches() -> void:
	if _batch_root == null:
		return
	for child in _batch_root.get_children():
		_batch_root.remove_child(child)
		child.queue_free()
	_lot_slots.clear()

	var part_batches: Dictionary = {}
	var box_items: Array[Dictionary] = []
	var tank_items: Array[Dictionary] = []
	var beacon_items: Array[Dictionary] = []
	var shadow_items: Array[Dictionary] = []

	for key_raw in _visual_cache.keys():
		var node_name: String = String(key_raw)
		var home: Node3D = get_node_or_null(node_name) as Node3D
		if home == null:
			continue
		# Mantem home.scale = ONE para evitar escala dupla com _lot_visual_state.
		home.scale = Vector3.ONE
		var eff_xf: Transform3D = _effective_lot_xf(home, node_name)
		var anchor_origin: Vector3 = home.transform.origin
		var data: Dictionary = _visual_cache[node_name]

		var parts: Array[Dictionary] = data["parts"]
		for p in parts:
			var b_key: String = String(p["batch_key"])
			if not _part_meshes.has(b_key):
				continue
			if not part_batches.has(b_key):
				var arr: Array[Dictionary] = []
				part_batches[b_key] = arr
			var local_xf: Transform3D = p["xf"]
			(part_batches[b_key] as Array[Dictionary]).append({
				"node_name": node_name,
				"local_xf": local_xf,
				"world_xf": eff_xf * local_xf,
				"aabb_pt": anchor_origin,
			})

		var boxes: Array[Dictionary] = data["boxes"]
		for b_item in boxes:
			var b_local: Transform3D = b_item["xf"]
			box_items.append({
				"node_name": node_name,
				"local_xf": b_local,
				"world_xf": eff_xf * b_local,
				"color": b_item["color"],
				"aabb_pt": anchor_origin,
			})

		var tanks: Array[Dictionary] = data["tanks"]
		for t_item in tanks:
			var t_local: Transform3D = t_item["xf"]
			tank_items.append({
				"node_name": node_name,
				"local_xf": t_local,
				"world_xf": eff_xf * t_local,
				"color": t_item["color"],
				"aabb_pt": anchor_origin,
			})

		var beacons: Array[Dictionary] = data["beacons"]
		for bc_item in beacons:
			var bc_local: Transform3D = bc_item["xf"]
			beacon_items.append({
				"node_name": node_name,
				"local_xf": bc_local,
				"world_xf": eff_xf * bc_local,
				"color": bc_item["color"],
				"aabb_pt": anchor_origin,
			})

		var shadows: Array[Transform3D] = data["shadows"]
		for s_local in shadows:
			shadow_items.append({
				"node_name": node_name,
				"local_xf": s_local,
				"world_xf": eff_xf * s_local,
				"aabb_pt": anchor_origin,
			})

	for b_key_raw in part_batches.keys():
		var b_key: String = String(b_key_raw)
		var items: Array[Dictionary] = part_batches[b_key]
		if items.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _part_meshes[b_key]
		mm.instance_count = items.size()
		var pts: Array[Vector3] = []
		for i in range(items.size()):
			var item: Dictionary = items[i]
			mm.set_instance_transform(i, item["world_xf"])
			pts.append(item["aabb_pt"])
			_record_slot(String(item["node_name"]), mm, i, item["local_xf"])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch_" + b_key.replace(":", "_")
		mmi.multimesh = mm
		mmi.custom_aabb = _compute_custom_aabb_points(pts)
		_batch_root.add_child(mmi)

	if not box_items.is_empty():
		var mm_b := MultiMesh.new()
		mm_b.transform_format = MultiMesh.TRANSFORM_3D
		mm_b.use_colors = true
		mm_b.mesh = _box_mesh
		mm_b.instance_count = box_items.size()
		var pts_b: Array[Vector3] = []
		for i in range(box_items.size()):
			var item: Dictionary = box_items[i]
			mm_b.set_instance_transform(i, item["world_xf"])
			mm_b.set_instance_color(i, item["color"])
			pts_b.append(item["aabb_pt"])
			_record_slot(String(item["node_name"]), mm_b, i, item["local_xf"])
		var mmi_b := MultiMeshInstance3D.new()
		mmi_b.name = "BuildingBoxes"
		mmi_b.multimesh = mm_b
		mmi_b.material_override = _box_mat
		mmi_b.custom_aabb = _compute_custom_aabb_points(pts_b, 16.0, 42.0)
		_batch_root.add_child(mmi_b)

	if not tank_items.is_empty():
		var mm_t := MultiMesh.new()
		mm_t.transform_format = MultiMesh.TRANSFORM_3D
		mm_t.use_colors = true
		mm_t.mesh = _tank_mesh
		mm_t.instance_count = tank_items.size()
		var pts_t: Array[Vector3] = []
		for i in range(tank_items.size()):
			var item: Dictionary = tank_items[i]
			mm_t.set_instance_transform(i, item["world_xf"])
			mm_t.set_instance_color(i, item["color"])
			pts_t.append(item["aabb_pt"])
			_record_slot(String(item["node_name"]), mm_t, i, item["local_xf"])
		var mmi_t := MultiMeshInstance3D.new()
		mmi_t.name = "BuildingTanks"
		mmi_t.multimesh = mm_t
		mmi_t.material_override = _tank_mat
		mmi_t.custom_aabb = _compute_custom_aabb_points(pts_t, 14.0, 32.0)
		_batch_root.add_child(mmi_t)

	if not beacon_items.is_empty():
		var mm_bc := MultiMesh.new()
		mm_bc.transform_format = MultiMesh.TRANSFORM_3D
		mm_bc.use_colors = true
		mm_bc.mesh = _beacon_mesh
		mm_bc.instance_count = beacon_items.size()
		var pts_bc: Array[Vector3] = []
		for i in range(beacon_items.size()):
			var item: Dictionary = beacon_items[i]
			mm_bc.set_instance_transform(i, item["world_xf"])
			mm_bc.set_instance_color(i, item["color"])
			pts_bc.append(item["aabb_pt"])
			_record_slot(String(item["node_name"]), mm_bc, i, item["local_xf"])
		var mmi_bc := MultiMeshInstance3D.new()
		mmi_bc.name = "BuildingBeacons"
		mmi_bc.multimesh = mm_bc
		mmi_bc.material_override = _beacon_mat
		mmi_bc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_bc.custom_aabb = _compute_custom_aabb_points(pts_bc, 14.0, 32.0)
		_batch_root.add_child(mmi_bc)

	if not shadow_items.is_empty():
		var mm_s := MultiMesh.new()
		mm_s.transform_format = MultiMesh.TRANSFORM_3D
		mm_s.mesh = _shadow_mesh
		mm_s.instance_count = shadow_items.size()
		var pts_s: Array[Vector3] = []
		for i in range(shadow_items.size()):
			var item: Dictionary = shadow_items[i]
			mm_s.set_instance_transform(i, item["world_xf"])
			pts_s.append(item["aabb_pt"])
			_record_slot(String(item["node_name"]), mm_s, i, item["local_xf"])
		var mmi_s := MultiMeshInstance3D.new()
		mmi_s.name = "BuildingShadows"
		mmi_s.multimesh = mm_s
		mmi_s.material_override = _shadow_mat
		mmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_s.custom_aabb = _compute_custom_aabb_points(pts_s, 14.0, 8.0)
		_batch_root.add_child(mmi_s)


func _kill_lot_tween(node_name: String) -> void:
	if _active_tweens.has(node_name):
		var old_tw: Tween = _active_tweens[node_name]
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
		_active_tweens.erase(node_name)


func _apply_lot_scale(scale_vec: Vector3, node_name: String) -> void:
	_lot_visual_state[node_name] = {"visible": true, "scale": scale_vec}
	_sync_lot_slots(node_name)


func set_lot_construction_visible(node_name: String, is_visible: bool) -> void:
	_kill_lot_tween(node_name)
	var cur: Dictionary = _lot_visual_state.get(node_name, {"scale": Vector3.ONE})
	_lot_visual_state[node_name] = {"visible": is_visible, "scale": cur.get("scale", Vector3.ONE)}
	_sync_lot_slots(node_name)


func set_lot_scale(node_name: String, scale_vec: Vector3) -> void:
	_kill_lot_tween(node_name)
	_apply_lot_scale(scale_vec, node_name)


## Chamado por main.gd durante a obra: reveal <= 0 esconde no MultiMesh; 0..1 ergue do chao.
func set_lot_reveal(node_name: String, reveal: float, start_y_ratio: float = 0.0) -> void:
	_kill_lot_tween(node_name)
	var r: float = clampf(reveal, 0.0, 1.0)
	if r <= 0.001:
		_lot_visual_state[node_name] = {"visible": false, "scale": Vector3.ONE}
	else:
		var sy: float = maxf(lerpf(start_y_ratio, 1.0, r), 0.03)
		var sxz: float = lerpf(0.92 if start_y_ratio <= 0.0 else 0.96, 1.0, r)
		_lot_visual_state[node_name] = {"visible": true, "scale": Vector3(sxz, sy, sxz)}
	_sync_lot_slots(node_name)


func play_lot_pop_in(node_name: String, start_scale: Vector3 = Vector3(1.06, 0.88, 1.06), duration: float = 0.28) -> void:
	_start_pop_tween(node_name, start_scale, duration)


func _start_pop_tween(node_name: String, start_scale: Vector3, duration: float) -> void:
	_kill_lot_tween(node_name)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(_apply_lot_scale.bind(node_name), start_scale, Vector3.ONE, duration)
	_active_tweens[node_name] = tw


func add_house(
	location: Vector3,
	style: int = 0,
	register_lot: bool = true,
	zone_type: String = "residential",
	tier: int = 1,
	start_under_construction: bool = false
) -> bool:
	if terrain == null:
		return false
	var resolved_zone: String = zone_type if zone_type in VALID_ZONES else "residential"
	var clamped_tier := clampi(tier, 1, 3)
	var lot_id := _next_lot_id
	var node_name := "House_%03d" % lot_id
	if register_lot:
		if not can_place_house(location):
			return false
		var pad_y: float = terrain.mesh_height_at(location.x, location.z)
		_lots.append({
			"id": lot_id,
			"node_name": node_name,
			"center": Vector2(location.x, location.z),
			"width": LOT_WIDTH,
			"depth": LOT_DEPTH,
			"level": pad_y,
			"tier": clamped_tier,
			"operational_tier": 0 if start_under_construction else clamped_tier,
			"under_construction": start_under_construction,
			"style": style,
			"zone": resolved_zone,
		})
		_sync_terrain_lots()
		_realign_nodes()
	_next_lot_id += 1

	var home := Node3D.new()
	home.name = node_name
	home.position = Vector3(location.x, terrain.mesh_height_at(location.x, location.z) + 0.08, location.z)
	home.rotation.y = _facade_heading(location)
	add_child(home)

	if start_under_construction:
		_lot_visual_state[node_name] = {"visible": false, "scale": Vector3.ONE}
	elif register_lot:
		_lot_visual_state[node_name] = {"visible": true, "scale": Vector3(0.08, 0.04, 0.08)}
	else:
		_lot_visual_state[node_name] = {"visible": true, "scale": Vector3.ONE}

	if _populate_lot_visual(node_name, style, resolved_zone, clamped_tier):
		imported_house_count += 1
	_rebuild_batches()
	set_night_factor(_night_factor)

	if register_lot and not start_under_construction:
		_start_pop_tween(node_name, Vector3(0.08, 0.04, 0.08), 0.36)

	house_count = _lots.size()
	_lot_name_status[node_name] = not start_under_construction
	return true


func upgrade_lot(lot_index: int, start_under_construction: bool = false) -> bool:
	if lot_index < 0 or lot_index >= _lots.size():
		return false
	var lot: Dictionary = _lots[lot_index]
	var cur_tier: int = int(lot.get("tier", 1))
	if cur_tier >= 3:
		return false
	var next_tier: int = cur_tier + 1
	lot["tier"] = next_tier
	lot["under_construction"] = start_under_construction
	if start_under_construction:
		# Mantem o nivel concluido anterior ate a reforma terminar.
		lot["operational_tier"] = cur_tier
	else:
		lot["operational_tier"] = next_tier
	var node_name: String = String(lot["node_name"])
	var home: Node3D = get_node_or_null(node_name) as Node3D
	if home == null:
		lot["tier"] = cur_tier
		lot["under_construction"] = false
		return false
	_lot_name_status[node_name] = not start_under_construction
	_kill_lot_tween(node_name)
	_populate_lot_visual(node_name, int(lot.get("style", 0)), String(lot.get("zone", "residential")), next_tier)
	if start_under_construction:
		_lot_visual_state[node_name] = {"visible": false, "scale": Vector3.ONE}
	else:
		_lot_visual_state[node_name] = {"visible": true, "scale": Vector3(1.0, 0.35, 1.0)}
	_rebuild_batches()
	set_night_factor(_night_factor)
	if not start_under_construction:
		_start_pop_tween(node_name, Vector3(1.0, 0.35, 1.0), 0.32)
	return true


func remove_lot(lot_index: int) -> Dictionary:
	if lot_index < 0 or lot_index >= _lots.size():
		return {}
	var removed: Dictionary = _lots[lot_index].duplicate(true)
	var node_name: String = String(removed["node_name"])
	_kill_lot_tween(node_name)
	_visual_cache.erase(node_name)
	_lot_visual_state.erase(node_name)
	_lot_slots.erase(node_name)
	var home: Node3D = get_node_or_null(node_name) as Node3D
	if home != null:
		remove_child(home)
		home.queue_free()
	_lots.remove_at(lot_index)
	_lot_name_status.erase(node_name)
	house_count = _lots.size()
	_sync_terrain_lots()
	_realign_nodes()
	_rebuild_batches()
	return removed


func _sync_terrain_lots() -> void:
	var profiles: Array[Dictionary] = []
	for lot in _lots:
		profiles.append({
			"center": lot["center"],
			"width": lot["width"],
			"depth": lot["depth"],
			"level": float(lot.get("level", 0.0)),
		})
	terrain.set_lot_profiles(profiles)


func get_lots_for_smoke() -> Array[Dictionary]:
	return _lots.duplicate(true)


func _realign_nodes() -> bool:
	var changed := false
	for lot in _lots:
		var building: Node3D = get_node_or_null(String(lot["node_name"])) as Node3D
		if building != null:
			var target_y: float = terrain.mesh_height_at(building.position.x, building.position.z) + 0.08
			if absf(building.position.y - target_y) > 0.0001:
				building.position.y = target_y
				changed = true
	return changed


func realign_to_terrain() -> void:
	if _realign_nodes():
		_rebuild_batches()


func clear_all() -> void:
	for tw_raw in _active_tweens.values():
		var tw: Tween = tw_raw
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	_visual_cache.clear()
	_lot_visual_state.clear()
	_lot_slots.clear()
	for child in get_children():
		if child == _batch_root:
			continue
		remove_child(child)
		child.queue_free()
	if _batch_root != null:
		for b_child in _batch_root.get_children():
			_batch_root.remove_child(b_child)
			b_child.queue_free()
	_lots.clear()
	_lot_name_status.clear()
	_next_lot_id = 1
	house_count = 0
	imported_house_count = 0
	_sync_terrain_lots()


func load_initial_neighborhood() -> void:
	var coordinates: Array[Vector2] = [
		Vector2(-54, -22), Vector2(-36, -22),
		Vector2(-54, 21), Vector2(-36, 21),
		Vector2(5, -22), Vector2(24, -22),
		Vector2(5, 22), Vector2(24, 22),
		Vector2(63, -24), Vector2(63, 23),
		Vector2(-54, 41), Vector2(4, 43)
	]
	var zones := [
		"residential", "residential",
		"residential", "commercial",
		"commercial", "commercial",
		"residential", "commercial",
		"industrial", "industrial",
		"residential", "residential"
	]
	clear_all()
	for i in range(coordinates.size()):
		var pt: Vector2 = coordinates[i]
		var pad_y: float = terrain.mesh_height_at(pt.x, pt.y)
		_lots.append({
			"id": i + 1,
			"node_name": "House_%03d" % (i + 1),
			"center": pt,
			"width": LOT_WIDTH,
			"depth": LOT_DEPTH,
			"level": pad_y,
			"tier": 1,
			"operational_tier": 1,
			"under_construction": false,
			"style": i,
			"zone": zones[i],
		})
	_next_lot_id = coordinates.size() + 1
	_sync_terrain_lots()
	for i in range(coordinates.size()):
		var pt: Vector2 = coordinates[i]
		var lot: Dictionary = _lots[i]
		var node_name: String = String(lot["node_name"])
		_lot_name_status[node_name] = true
		var home := Node3D.new()
		home.name = node_name
		home.position = Vector3(pt.x, terrain.mesh_height_at(pt.x, pt.y) + 0.08, pt.y)
		home.rotation.y = _facade_heading(Vector3(pt.x, 0.0, pt.y))
		add_child(home)
		_lot_visual_state[node_name] = {"visible": true, "scale": Vector3.ONE}
		if _populate_lot_visual(node_name, i, String(lot["zone"]), 1):
			imported_house_count += 1
	house_count = _lots.size()
	_rebuild_batches()
	set_night_factor(_night_factor)


func serialize_lots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lot in _lots:
		var c: Vector2 = lot["center"]
		out.append({
			"x": c.x,
			"z": c.y,
			"zone": String(lot.get("zone", "residential")),
			"style": int(lot.get("style", 0)),
			"tier": int(lot.get("tier", 1)),
		})
	return out


func load_serialized_lots(saved_lots: Array) -> void:
	clear_all()
	for item in saved_lots:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var x: float = float(d.get("x", 0.0))
		var z: float = float(d.get("z", 0.0))
		var id := _next_lot_id
		_next_lot_id += 1
		var n_name := "House_%03d" % id
		var raw_zone := String(d.get("zone", "residential"))
		_lots.append({
			"id": id,
			"node_name": n_name,
			"center": Vector2(x, z),
			"width": LOT_WIDTH,
			"depth": LOT_DEPTH,
			"level": terrain.mesh_height_at(x, z),
			"tier": clampi(int(d.get("tier", d.get("level", 1))), 1, 3),
			"operational_tier": clampi(int(d.get("tier", d.get("level", 1))), 1, 3),
			"under_construction": false,
			"style": int(d.get("style", id)),
			"zone": raw_zone if raw_zone in VALID_ZONES else "residential",
		})
	_sync_terrain_lots()
	for lot in _lots:
		var c: Vector2 = lot["center"]
		var node_name: String = String(lot["node_name"])
		_lot_name_status[node_name] = true
		var home := Node3D.new()
		home.name = node_name
		home.position = Vector3(c.x, terrain.mesh_height_at(c.x, c.y) + 0.08, c.y)
		home.rotation.y = _facade_heading(Vector3(c.x, 0.0, c.y))
		add_child(home)
		_lot_visual_state[node_name] = {"visible": true, "scale": Vector3.ONE}
		if _populate_lot_visual(node_name, int(lot["style"]), String(lot["zone"]), int(lot["tier"])):
			imported_house_count += 1
	house_count = _lots.size()
	_rebuild_batches()
	set_night_factor(_night_factor)


func _facade_heading(location: Vector3) -> float:
	if roads == null:
		return 0.0
	var nearest_distance := INF
	var toward_road := Vector2(0.0, 1.0)
	for road in roads.get_profiles():
		var start: Vector3 = road["from"]
		var finish: Vector3 = road["to"]
		var a := Vector2(start.x, start.z)
		var segment := Vector2(finish.x - start.x, finish.z - start.z)
		var segment_sq: float = segment.length_squared()
		if segment_sq < 0.01:
			continue
		var point := Vector2(location.x, location.z)
		var t: float = clampf((point - a).dot(segment) / segment_sq, 0.0, 1.0)
		var delta := a + segment * t - point
		var distance_to_road: float = delta.length()
		if distance_to_road > 0.001 and distance_to_road < nearest_distance:
			nearest_distance = distance_to_road
			toward_road = delta.normalized()
	return atan2(toward_road.x, toward_road.y)