extends Node3D
## Biblioteca modular completa (glTF Quaternius Downtown MegaKit) com zonas R/C/I,
## evolução tier 1->3 (mantendo "level" como cota do terreno para smoke_test e underground),
## demolição segura por ID, sombra AO falsa e janelas noturnas.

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

var terrain
var roads
var house_count := 0
var imported_house_count := 0
var loaded_module_keys: Array[String] = []

var _lots: Array[Dictionary] = []
var _next_lot_id := 1
var _prefabs: Array[PackedScene] = []
var _modular: Dictionary = {}
var _modular_bounds: Dictionary = {}
var _glass_materials: Array[StandardMaterial3D] = []
var _glass_cache: Dictionary = {}
var _night_factor := 0.0

var _foundation_mat: StandardMaterial3D
var _corner_mats: Array[StandardMaterial3D] = []
var _shadow_mat: StandardMaterial3D
var _shadow_mesh: PlaneMesh
var _parapet_mat: StandardMaterial3D
var _tank_mat: StandardMaterial3D


func _ready() -> void:
	_foundation_mat = _mat(Color("#7f827c"), 0.90)
	_parapet_mat = _mat(Color("#8e7969"), 0.88)
	_tank_mat = _mat(Color("#4f748d"), 0.50, 0.35)
	for c in [Color("#8e5445"), Color("#6d625a"), Color("#4b535c"), Color("#9a806b")]:
		_corner_mats.append(_mat(c, 0.84))

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.albedo_texture = _create_contact_shadow_tex()
	_shadow_mat.albedo_color = Color(0.05, 0.07, 0.09, 0.44)
	_shadow_mesh = PlaneMesh.new()
	_shadow_mesh.size = Vector2(1.0, 1.0)
	_load_assets()


func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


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


func _load_assets() -> void:
	loaded_module_keys.clear()
	for filename in PREFAB_FILES:
		var path: String = ASSET_FOLDER + filename
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is PackedScene:
				_prefabs.append(res as PackedScene)
	for key in MODULAR_FILES.keys():
		var path: String = ASSET_FOLDER + String(MODULAR_FILES[key])
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is PackedScene:
				_modular[key] = res
				loaded_module_keys.append(String(key))
				var sample: Node = (res as PackedScene).instantiate()
				if sample is Node3D:
					_modular_bounds[key] = _measure_aabb(sample as Node3D)
				sample.free()


func _collect_meshes(node: Node, local_xf: Transform3D, out: Array[Dictionary]) -> void:
	var xf: Transform3D = local_xf
	if node is Node3D:
		xf = local_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append({"node": node as MeshInstance3D, "xf": xf})
	for child in node.get_children():
		_collect_meshes(child, xf, out)


func _measure_aabb(root_node: Node3D) -> AABB:
	var meshes: Array[Dictionary] = []
	_collect_meshes(root_node, Transform3D.IDENTITY, meshes)
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var found := false
	for entry in meshes:
		var mi: MeshInstance3D = entry["node"]
		var xf: Transform3D = entry["xf"]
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
	return AABB(min_v, max_v - min_v) if found else AABB(Vector3.ZERO, Vector3.ZERO)


func _tag_glass_materials(root_node: Node3D) -> void:
	var meshes: Array[Dictionary] = []
	_collect_meshes(root_node, Transform3D.IDENTITY, meshes)
	for entry in meshes:
		var mi: MeshInstance3D = entry["node"]
		var mesh: Mesh = mi.mesh
		for s in range(mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if not (mat is StandardMaterial3D):
				continue
			var sm: StandardMaterial3D = mat as StandardMaterial3D
			var mat_name: String = sm.resource_name.to_lower()
			var is_glass: bool = mat_name.contains("glass") or mat_name.contains("window") or (sm.metallic > 0.35 and sm.roughness < 0.35)
			if not is_glass:
				continue
			var id: int = sm.get_instance_id()
			if not _glass_cache.has(id):
				var dup: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
				dup.emission_enabled = true
				dup.emission = Color("#ffcf7f")
				dup.emission_energy_multiplier = 0.0
				_glass_cache[id] = dup
				_glass_materials.append(dup)
			mi.set_surface_override_material(s, _glass_cache[id])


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
		if _modular.has(k):
			return k
	return fallback


func _add_contact_shadow(parent: Node3D, w: float, d: float) -> void:
	var sh := MeshInstance3D.new()
	sh.name = "ContactShadow"
	sh.mesh = _shadow_mesh
	sh.material_override = _shadow_mat
	sh.position = Vector3(0.0, 0.04, 0.0)
	sh.scale = Vector3(w, 1.0, d)
	parent.add_child(sh)


func _add_box(parent: Node3D, label: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _place_module(parent: Node3D, key: String, pos: Vector3, yaw: float, scale_vec: Vector3 = Vector3.ONE) -> void:
	if not _modular.has(key):
		return
	var inst: Node = (_modular[key] as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.free()
		return
	var n: Node3D = inst as Node3D
	n.position = pos
	n.rotation.y = yaw
	n.scale = scale_vec
	parent.add_child(n)
	_tag_glass_materials(n)


## Distribui módulos de qualquer largura (2m, 4m, etc.) ao longo de um vão de 8.0m sem frestas.
func _tile_facade(container: Node3D, key: String, n_dir: Vector3, r_dir: Vector3, face_dist: float, y: float, yaw: float, target_h: float = 0.0) -> void:
	if not _modular.has(key):
		return
	var b: AABB = _modular_bounds.get(key, AABB(Vector3(-1, 0, -0.2), Vector3(2, 3, 0.2)))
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
		_place_module(container, key, pos, yaw, Vector3(sx, sy, 1.0))


func _build_modular_lot(home: Node3D, style: int, zone: String, tier: int) -> bool:
	if not _modular.has("roof_4"):
		return false
	var container := Node3D.new()
	container.name = "QuaterniusModular"
	container.scale = Vector3.ONE * 0.90
	home.add_child(container)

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
			use_mansard = _modular.has("roof_slate")

	var base_y := 0.24
	var floor_h := 3.0
	var half := 4.0
	var total_wall_h: float = float(floors + 1) * floor_h

	_add_box(container, "Plinth", Vector3(8.4, 0.30, 8.4), Vector3(0.0, 0.09, 0.0), _foundation_mat)

	var sides := [
		{"yaw": 0.0, "axis_n": Vector3(0, 0, 1), "axis_r": Vector3(1, 0, 0), "front": true},
		{"yaw": PI * 0.5, "axis_n": Vector3(1, 0, 0), "axis_r": Vector3(0, 0, -1), "front": false},
		{"yaw": PI, "axis_n": Vector3(0, 0, -1), "axis_r": Vector3(-1, 0, 0), "front": false},
		{"yaw": -PI * 0.5, "axis_n": Vector3(-1, 0, 0), "axis_r": Vector3(0, 0, 1), "front": false},
	]
	for s in sides:
		var yaw: float = s["yaw"]
		var n_dir: Vector3 = s["axis_n"]
		var r_dir: Vector3 = s["axis_r"]
		_tile_facade(container, ground_key, n_dir, r_dir, half, base_y, yaw, floor_h)
		if bool(s["front"]) and door_key != "":
			var db: AABB = _modular_bounds.get(door_key, AABB())
			var cx: float = -(db.position.x + db.size.x * 0.5)
			_place_module(container, door_key, n_dir * (half + 0.09) + r_dir * cx + Vector3.UP * base_y, yaw)
		for f in range(floors):
			_tile_facade(container, wall_key, n_dir, r_dir, half, base_y + float(f + 1) * floor_h, yaw, floor_h)
		if cornice_key != "":
			_tile_facade(container, cornice_key, n_dir, r_dir, half + 0.14, base_y + total_wall_h - 0.1, yaw, 0.0)
		if use_mansard:
			_tile_facade(container, "roof_slate", n_dir, r_dir, half, base_y + total_wall_h + 0.15, yaw, 0.0)

	var corner_mat: StandardMaterial3D = _corner_mats[2 if zone == "commercial" else posmod(style, _corner_mats.size())]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box(container, "CornerPier", Vector3(0.42, total_wall_h + 0.15, 0.42),
					Vector3(sx * 3.92, base_y + total_wall_h * 0.5, sz * 3.92), corner_mat)

	var roof_surface_y: float = base_y + total_wall_h + (3.15 if use_mansard else 0.72)
	for rx in [-2.0, 2.0]:
		for rz in [-2.0, 2.0]:
			_place_module(container, "roof_4", Vector3(rx, roof_surface_y + 0.2, rz), 0.0)

	if not use_mansard:
		_add_box(container, "ParapetN", Vector3(8.2, 0.42, 0.28), Vector3(0.0, roof_surface_y + 0.18, -3.96), _parapet_mat)
		_add_box(container, "ParapetS", Vector3(8.2, 0.42, 0.28), Vector3(0.0, roof_surface_y + 0.18, 3.96), _parapet_mat)
		_add_box(container, "ParapetW", Vector3(0.28, 0.42, 8.2), Vector3(-3.96, roof_surface_y + 0.18, 0.0), _parapet_mat)
		_add_box(container, "ParapetE", Vector3(0.28, 0.42, 8.2), Vector3(3.96, roof_surface_y + 0.18, 0.0), _parapet_mat)

	if _modular.has("ac"):
		var ab: AABB = _modular_bounds.get("ac", AABB())
		_place_module(container, "ac", Vector3(-1.4, roof_surface_y - ab.position.y, -1.2), 0.0)
		_place_module(container, "ac", Vector3(1.1, roof_surface_y - ab.position.y, -1.4), PI * 0.5)

	if zone == "industrial":
		var tank := CylinderMesh.new()
		tank.top_radius = 1.45
		tank.bottom_radius = 1.45
		tank.height = 3.2
		tank.radial_segments = 12
		var t_mi := MeshInstance3D.new()
		t_mi.mesh = tank
		t_mi.material_override = _tank_mat
		t_mi.position = Vector3(-1.3, roof_surface_y + 1.6, 1.0)
		container.add_child(t_mi)

	_add_contact_shadow(home, 9.8, 9.8)
	return true


func _add_prefab_model(home: Node3D, scene: PackedScene, style: int, tier: int) -> bool:
	var root_node: Node = scene.instantiate()
	if not (root_node is Node3D):
		root_node.free()
		return false
	var model: Node3D = root_node as Node3D
	home.add_child(model)
	var bounds: AABB = _measure_aabb(model)
	var extent: Vector3 = bounds.size
	var footprint: float = maxf(extent.x, extent.z)
	if footprint <= 0.001:
		model.queue_free()
		return false
	var height_limit: float = 12.5 + float(tier - 1) * 4.5
	if style % 3 == 1:
		height_limit += 2.5
	elif style % 3 == 2:
		height_limit += 5.0
	var factor: float = minf(8.2 / footprint, height_limit / maxf(extent.y, 0.01))
	model.scale *= factor
	model.position = Vector3(
		-(bounds.position.x + extent.x * 0.5) * factor,
		-bounds.position.y * factor + 0.18,
		-(bounds.position.z + extent.z * 0.5) * factor
	)
	model.name = "QuaterniusBuilding"
	_tag_glass_materials(model)
	_add_box(home, "Foundation", Vector3(8.2, 0.28, 8.2), Vector3(0.0, 0.08, 0.0), _foundation_mat)
	_add_contact_shadow(home, 10.6, 10.6)
	return true


func _populate_lot_visual(home: Node3D, style: int, zone: String, tier: int) -> bool:
	var placed := false
	if zone == "commercial" and _prefabs.size() > 0 and tier >= 2 and style % 2 == 0:
		placed = _add_prefab_model(home, _prefabs[posmod(style, _prefabs.size())], style, tier)
	elif zone == "residential" and _prefabs.size() > 0 and style % 4 == 0:
		placed = _add_prefab_model(home, _prefabs[posmod(int(style / 4), _prefabs.size())], style, tier)
	if not placed:
		placed = _build_modular_lot(home, style, zone, tier)
	if not placed and _prefabs.size() > 0:
		placed = _add_prefab_model(home, _prefabs[posmod(style, _prefabs.size())], style, tier)
	if not placed:
		_add_box(home, "Foundation", Vector3(7.0, 0.35, 7.0), Vector3(0.0, 0.14, 0.0), _foundation_mat)
		_add_box(home, "HouseWalls", Vector3(6.6, 4.4, 6.6), Vector3(0.0, 2.5, 0.0), _corner_mats[posmod(style, _corner_mats.size())])
	return placed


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
		realign_to_terrain()
	_next_lot_id += 1

	var home := Node3D.new()
	home.name = node_name
	home.position = Vector3(location.x, terrain.mesh_height_at(location.x, location.z) + 0.08, location.z)
	home.rotation.y = _facade_heading(location)
	add_child(home)

	if _populate_lot_visual(home, style, resolved_zone, clamped_tier):
		imported_house_count += 1
		set_night_factor(_night_factor)

	if register_lot:
		home.scale = Vector3(0.08, 0.04, 0.08)
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(home, "scale", Vector3.ONE, 0.36)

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
	var home: Node3D = get_node_or_null(String(lot["node_name"])) as Node3D
	if home == null:
		return false
	for child in home.get_children():
		home.remove_child(child)
		child.queue_free()
	_populate_lot_visual(home, int(lot.get("style", 0)), String(lot.get("zone", "residential")), next_tier)
	set_night_factor(_night_factor)
	home.scale = Vector3(1.0, 0.35, 1.0)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(home, "scale", Vector3.ONE, 0.32)
	return true


func remove_lot(lot_index: int) -> Dictionary:
	if lot_index < 0 or lot_index >= _lots.size():
		return {}
	var removed: Dictionary = _lots[lot_index].duplicate(true)
	var home: Node3D = get_node_or_null(String(removed["node_name"])) as Node3D
	if home != null:
		remove_child(home)
		home.queue_free()
	_lots.remove_at(lot_index)
	house_count = _lots.size()
	_sync_terrain_lots()
	realign_to_terrain()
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


func realign_to_terrain() -> void:
	for lot in _lots:
		var building: Node3D = get_node_or_null(String(lot["node_name"])) as Node3D
		if building != null:
			building.position.y = terrain.mesh_height_at(building.position.x, building.position.z) + 0.08


func clear_all() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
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
		var home := Node3D.new()
		home.name = String(lot["node_name"])
		home.position = Vector3(pt.x, terrain.mesh_height_at(pt.x, pt.y) + 0.08, pt.y)
		home.rotation.y = _facade_heading(Vector3(pt.x, 0.0, pt.y))
		add_child(home)
		if _populate_lot_visual(home, i, String(lot["zone"]), 1):
			imported_house_count += 1
	house_count = _lots.size()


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
		var home := Node3D.new()
		home.name = String(lot["node_name"])
		home.position = Vector3(c.x, terrain.mesh_height_at(c.x, c.y) + 0.08, c.y)
		home.rotation.y = _facade_heading(Vector3(c.x, 0.0, c.y))
		add_child(home)
		if _populate_lot_visual(home, int(lot["style"]), String(lot["zone"]), int(lot["tier"])):
			imported_house_count += 1
	house_count = _lots.size()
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