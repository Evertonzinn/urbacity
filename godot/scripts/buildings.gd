extends Node3D
## Biblioteca modular Quaternius Downtown MegaKit em MultiMesh global:
## reduz milhares de draw calls para poucas dezenas, mantendo zonas R/C/I,
## evolução tier 1->3 ("level" = cota do terreno), demolição segura por ID,
## sombra AO falsa, animação pop-in e janelas noturnas.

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

const LOT_WIDTH := 10.0
const LOT_DEPTH := 11.0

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
var _active_tweens: Dictionary = {}

var _box_mat: StandardMaterial3D
var _box_mesh: BoxMesh
var _shadow_mat: StandardMaterial3D
var _shadow_mesh: PlaneMesh
var _tank_mat: StandardMaterial3D
var _tank_mesh: CylinderMesh


func _ready() -> void:
	_box_mat = StandardMaterial3D.new()
	_box_mat.vertex_color_use_as_albedo = true
	_box_mat.roughness = 0.87
	_box_mat.metallic = 0.0

	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE

	_tank_mat = StandardMaterial3D.new()
	_tank_mat.albedo_color = Color("#4f748d")
	_tank_mat.roughness = 0.50
	_tank_mat.metallic = 0.35

	_tank_mesh = CylinderMesh.new()
	_tank_mesh.top_radius = 1.45
	_tank_mesh.bottom_radius = 1.45
	_tank_mesh.height = 3.2
	_tank_mesh.radial_segments = 12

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

		# MultiMeshInstance3D não suporta surface override por índice:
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


func can_place_house(location: Vector3) -> bool:
	if absf(location.x) > 107.0 or absf(location.z) > 107.0:
		return false
	for lot in _lots:
		var center: Vector2 = lot["center"]
		if absf(location.x - center.x) < LOT_WIDTH + 2.0 and absf(location.z - center.y) < LOT_DEPTH + 2.0:
			return false
	return true


func get_lots() -> Array[Dictionary]:
	return _lots.duplicate(true)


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
	var tanks: Array[Transform3D] = []
	var shadows: Array[Transform3D] = []
	return {"parts": parts, "boxes": boxes, "tanks": tanks, "shadows": shadows}


func _emit_template_parts(data: Dictionary, tpl: Dictionary, xf: Transform3D) -> void:
	var dst: Array[Dictionary] = data["parts"]
	var tpl_parts: Array[Dictionary] = tpl["parts"]
	for p in tpl_parts:
		var part_xf: Transform3D = p["xf"]
		dst.append({"batch_key": String(p["batch_key"]), "xf": xf * part_xf})


func _emit_box(data: Dictionary, parent_xf: Transform3D, size: Vector3, pos: Vector3, col: Color) -> void:
	var dst: Array[Dictionary] = data["boxes"]
	dst.append({"xf": parent_xf * Transform3D(Basis.IDENTITY.scaled(size), pos), "color": col})


func _emit_shadow(data: Dictionary, w: float, d: float) -> void:
	var dst: Array[Transform3D] = data["shadows"]
	dst.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w, 1.0, d)), Vector3(0.0, 0.04, 0.0)))


func _emit_module(data: Dictionary, parent_xf: Transform3D, key: String, pos: Vector3, yaw: float, scale_vec: Vector3 = Vector3.ONE) -> void:
	if not _modular_templates.has(key):
		return
	var mod_xf := Transform3D(Basis(Vector3.UP, yaw).scaled_local(scale_vec), pos)
	_emit_template_parts(data, _modular_templates[key], parent_xf * mod_xf)


## Distribui módulos de qualquer largura ao longo de um vão de 8.0m sem frestas.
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


func _build_modular_lot(data: Dictionary, style: int, zone: String, tier: int) -> bool:
	if not _modular_templates.has("roof_4"):
		return false
	var container_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.90), Vector3.ZERO)

	var ground_key: String = _pick_key(["wall_store"], "win_brick")
	var wall_key: String = _pick_key(["win_brick"], "wall_store")
	var cornice_key: String = _pick_key(["cornice_brick"], "")
	var door_key: String = _pick_key(["door_1"], "")
	var use_mansard := false
	var floors: int = clampi(1 + tier + (style % 2), 2, 7)

	if zone == "commercial":
		ground_key = _pick_key(["wall_store_win", "wall_trim_win", "wall_store"], wall_key)
		wall_key = _pick_key(["win_metal_full", "win_metal", "win_brick_curved"], wall_key)
		cornice_key = _pick_key(["cornice_metal", "cornice_trim", "cornice_brick"], "")
		door_key = _pick_key(["door_2", "door_1"], "")
		floors = clampi(2 + tier * 2 + (style % 2), 3, 9)
	elif zone == "industrial":
		ground_key = _pick_key(["wall_store", "win_brick"], wall_key)
		wall_key = _pick_key(["win_metal", "win_brick_redwhite", "win_brick"], wall_key)
		cornice_key = _pick_key(["cornice_metal", "cornice_brick"], "")
		floors = clampi(1 + tier, 1, 3)
	else:
		var variant := posmod(style, 3)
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

	var corner_col: Color = CORNER_COLORS[2 if zone == "commercial" else posmod(style, CORNER_COLORS.size())]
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
		var tanks: Array[Transform3D] = data["tanks"]
		tanks.append(container_xf * Transform3D(Basis.IDENTITY, Vector3(-1.3, roof_surface_y + 1.6, 1.0)))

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


func _populate_lot_visual(node_name: String, style: int, zone: String, tier: int) -> bool:
	var data: Dictionary = _new_visual_data()
	var placed := false
	if zone == "commercial" and _prefab_templates.size() > 0 and tier >= 2 and style % 2 == 0:
		placed = _add_prefab_model(data, _prefab_templates[posmod(style, _prefab_templates.size())], style, tier)
	elif zone == "residential" and _prefab_templates.size() > 0 and style % 4 == 0:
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


func _compute_custom_aabb(transforms: Array[Transform3D], pad_xz: float = 24.0, pad_y_top: float = 48.0) -> AABB:
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	for xf in transforms:
		var o: Vector3 = xf.origin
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
	var shadow_items: Array[Dictionary] = []

	for key_raw in _visual_cache.keys():
		var node_name: String = String(key_raw)
		var home: Node3D = get_node_or_null(node_name) as Node3D
		if home == null:
			continue
		var home_xf: Transform3D = home.transform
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
				"world_xf": home_xf * local_xf,
			})

		var boxes: Array[Dictionary] = data["boxes"]
		for b_item in boxes:
			var b_local: Transform3D = b_item["xf"]
			box_items.append({
				"node_name": node_name,
				"local_xf": b_local,
				"world_xf": home_xf * b_local,
				"color": b_item["color"],
			})

		var tanks: Array[Transform3D] = data["tanks"]
		for t_local in tanks:
			tank_items.append({
				"node_name": node_name,
				"local_xf": t_local,
				"world_xf": home_xf * t_local,
			})

		var shadows: Array[Transform3D] = data["shadows"]
		for s_local in shadows:
			shadow_items.append({
				"node_name": node_name,
				"local_xf": s_local,
				"world_xf": home_xf * s_local,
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
		var xfs: Array[Transform3D] = []
		for i in range(items.size()):
			var item: Dictionary = items[i]
			var wxf: Transform3D = item["world_xf"]
			mm.set_instance_transform(i, wxf)
			xfs.append(wxf)
			_record_slot(String(item["node_name"]), mm, i, item["local_xf"])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch_" + b_key.replace(":", "_")
		mmi.multimesh = mm
		mmi.custom_aabb = _compute_custom_aabb(xfs)
		_batch_root.add_child(mmi)

	if not box_items.is_empty():
		var mm_b := MultiMesh.new()
		mm_b.transform_format = MultiMesh.TRANSFORM_3D
		mm_b.use_colors = true
		mm_b.mesh = _box_mesh
		mm_b.instance_count = box_items.size()
		var xfs_b: Array[Transform3D] = []
		for i in range(box_items.size()):
			var item: Dictionary = box_items[i]
			var wxf: Transform3D = item["world_xf"]
			mm_b.set_instance_transform(i, wxf)
			mm_b.set_instance_color(i, item["color"])
			xfs_b.append(wxf)
			_record_slot(String(item["node_name"]), mm_b, i, item["local_xf"])
		var mmi_b := MultiMeshInstance3D.new()
		mmi_b.name = "BuildingBoxes"
		mmi_b.multimesh = mm_b
		mmi_b.material_override = _box_mat
		mmi_b.custom_aabb = _compute_custom_aabb(xfs_b, 16.0, 42.0)
		_batch_root.add_child(mmi_b)

	if not tank_items.is_empty():
		var mm_t := MultiMesh.new()
		mm_t.transform_format = MultiMesh.TRANSFORM_3D
		mm_t.mesh = _tank_mesh
		mm_t.instance_count = tank_items.size()
		var xfs_t: Array[Transform3D] = []
		for i in range(tank_items.size()):
			var item: Dictionary = tank_items[i]
			var wxf: Transform3D = item["world_xf"]
			mm_t.set_instance_transform(i, wxf)
			xfs_t.append(wxf)
			_record_slot(String(item["node_name"]), mm_t, i, item["local_xf"])
		var mmi_t := MultiMeshInstance3D.new()
		mmi_t.name = "BuildingTanks"
		mmi_t.multimesh = mm_t
		mmi_t.material_override = _tank_mat
		mmi_t.custom_aabb = _compute_custom_aabb(xfs_t, 12.0, 24.0)
		_batch_root.add_child(mmi_t)

	if not shadow_items.is_empty():
		var mm_s := MultiMesh.new()
		mm_s.transform_format = MultiMesh.TRANSFORM_3D
		mm_s.mesh = _shadow_mesh
		mm_s.instance_count = shadow_items.size()
		var xfs_s: Array[Transform3D] = []
		for i in range(shadow_items.size()):
			var item: Dictionary = shadow_items[i]
			var wxf: Transform3D = item["world_xf"]
			mm_s.set_instance_transform(i, wxf)
			xfs_s.append(wxf)
			_record_slot(String(item["node_name"]), mm_s, i, item["local_xf"])
		var mmi_s := MultiMeshInstance3D.new()
		mmi_s.name = "BuildingShadows"
		mmi_s.multimesh = mm_s
		mmi_s.material_override = _shadow_mat
		mmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_s.custom_aabb = _compute_custom_aabb(xfs_s, 14.0, 8.0)
		_batch_root.add_child(mmi_s)


func _apply_lot_scale(scale_vec: Vector3, node_name: String) -> void:
	if not _lot_slots.has(node_name):
		return
	var home: Node3D = get_node_or_null(node_name) as Node3D
	if home == null:
		return
	home.scale = scale_vec
	var home_xf: Transform3D = home.transform
	var slots: Array[Dictionary] = _lot_slots[node_name]
	for slot in slots:
		var mm: MultiMesh = slot["mm"]
		var idx: int = int(slot["idx"])
		if is_instance_valid(mm) and idx < mm.instance_count:
			mm.set_instance_transform(idx, home_xf * (slot["local_xf"] as Transform3D))


func _start_pop_tween(node_name: String, start_scale: Vector3, duration: float) -> void:
	if _active_tweens.has(node_name):
		var old_tw: Tween = _active_tweens[node_name]
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(_apply_lot_scale.bind(node_name), start_scale, Vector3.ONE, duration)
	_active_tweens[node_name] = tw


func add_house(location: Vector3, style: int = 0, register_lot: bool = true, zone_type: String = "residential", tier: int = 1) -> bool:
	if terrain == null:
		return false
	var resolved_zone := zone_type if zone_type in ["residential", "commercial", "industrial"] else "residential"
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
	if register_lot:
		home.scale = Vector3(0.08, 0.04, 0.08)
	add_child(home)

	if _populate_lot_visual(node_name, style, resolved_zone, clamped_tier):
		imported_house_count += 1
	_rebuild_batches()
	set_night_factor(_night_factor)

	if register_lot:
		_start_pop_tween(node_name, Vector3(0.08, 0.04, 0.08), 0.36)

	house_count = _lots.size()
	return true


func upgrade_lot(lot_index: int) -> bool:
	if lot_index < 0 or lot_index >= _lots.size():
		return false
	var lot: Dictionary = _lots[lot_index]
	var cur_tier: int = int(lot.get("tier", 1))
	if cur_tier >= 3:
		return false
	var next_tier: int = cur_tier + 1
	lot["tier"] = next_tier
	var node_name: String = String(lot["node_name"])
	var home: Node3D = get_node_or_null(node_name) as Node3D
	if home == null:
		return false
	_populate_lot_visual(node_name, int(lot.get("style", 0)), String(lot.get("zone", "residential")), next_tier)
	home.scale = Vector3(1.0, 0.35, 1.0)
	_rebuild_batches()
	set_night_factor(_night_factor)
	_start_pop_tween(node_name, Vector3(1.0, 0.35, 1.0), 0.32)
	return true


func remove_lot(lot_index: int) -> Dictionary:
	if lot_index < 0 or lot_index >= _lots.size():
		return {}
	var removed: Dictionary = _lots[lot_index].duplicate(true)
	var node_name: String = String(removed["node_name"])
	if _active_tweens.has(node_name):
		var tw: Tween = _active_tweens[node_name]
		if tw != null and tw.is_valid():
			tw.kill()
		_active_tweens.erase(node_name)
	_visual_cache.erase(node_name)
	var home: Node3D = get_node_or_null(node_name) as Node3D
	if home != null:
		remove_child(home)
		home.queue_free()
	_lots.remove_at(lot_index)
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
			"style": i,
			"zone": zones[i],
		})
	_next_lot_id = coordinates.size() + 1
	_sync_terrain_lots()
	for i in range(coordinates.size()):
		var pt: Vector2 = coordinates[i]
		var lot: Dictionary = _lots[i]
		var node_name: String = String(lot["node_name"])
		var home := Node3D.new()
		home.name = node_name
		home.position = Vector3(pt.x, terrain.mesh_height_at(pt.x, pt.y) + 0.08, pt.y)
		home.rotation.y = _facade_heading(Vector3(pt.x, 0.0, pt.y))
		add_child(home)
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
		_lots.append({
			"id": id,
			"node_name": n_name,
			"center": Vector2(x, z),
			"width": LOT_WIDTH,
			"depth": LOT_DEPTH,
			"level": terrain.mesh_height_at(x, z),
			"tier": clampi(int(d.get("tier", d.get("level", 1))), 1, 3),
			"style": int(d.get("style", id)),
			"zone": String(d.get("zone", "residential")),
		})
	_sync_terrain_lots()
	for lot in _lots:
		var c: Vector2 = lot["center"]
		var node_name: String = String(lot["node_name"])
		var home := Node3D.new()
		home.name = node_name
		home.position = Vector3(c.x, terrain.mesh_height_at(c.x, c.y) + 0.08, c.y)
		home.rotation.y = _facade_heading(Vector3(c.x, 0.0, c.y))
		add_child(home)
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