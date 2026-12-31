extends StaticBody3D
## Terreno 9x9 em chunks (2.16 x 2.16 km, 81 setores) e compra territorial,
## reconstrucao apenas dos chunks afetados e shader multi-bioma unico (GL Compatibility).

signal tile_purchased(tile: Vector2i)

const TILE_SIZE := 240.0
const GRID_COUNT := 9
const GRID_HALF := 4
const HALF_SIZE := 1080.0
const GRID_STEP := 3.0
const OWNED_STEP := 3.0
const LOCKED_STEP := 24.0
const SKIRT_DEPTH := 4.5
const SEED := 314159
const WATER_LEVEL := -1.2

const EXTRA_LAKES := [
	{"name": "NorthLake", "pos": Vector3(300.0, WATER_LEVEL, -280.0), "size": Vector2(156.0, 156.0)},
	{"name": "WestLake", "pos": Vector3(-320.0, WATER_LEVEL, -240.0), "size": Vector2(144.0, 144.0)},
]

var _noise: FastNoiseLite
var _road_profiles: Array[Dictionary] = []
var _lot_profiles: Array[Dictionary] = []
var _owned_tiles: Dictionary = {}
var _airfield_pads: Array[Dictionary] = []
var _chunk_nodes: Dictionary = {}
var _chunks_root: Node3D
var _trim_root: Node3D
var _territory_root: Node3D
var _owned_border_mi: MeshInstance3D
var _expand_grid_mi: MeshInstance3D
var _hover_tile_mi: MeshInstance3D

var _terrain_material: ShaderMaterial
var _xray_material: StandardMaterial3D
var _border_mat: StandardMaterial3D
var _expand_buy_mat: StandardMaterial3D
var _expand_locked_mat: StandardMaterial3D
var _hover_mat: StandardMaterial3D

var _xray_enabled := false
var _expand_mode := false
var _hovered_tile := Vector2i(999, 999)


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = SEED
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.012

	_terrain_material = _build_terrain_material()
	_xray_material = StandardMaterial3D.new()
	_xray_material.albedo_color = Color(0.13, 0.23, 0.30, 0.26)
	_xray_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_xray_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_xray_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_border_mat = _make_overlay_mat(Color(0.92, 0.97, 1.0, 0.58))
	_expand_buy_mat = _make_overlay_mat(Color(0.24, 0.90, 0.62, 0.95))
	_expand_buy_mat.vertex_color_use_as_albedo = true
	_expand_locked_mat = _make_overlay_mat(Color(1.0, 1.0, 1.0, 1.0))
	_expand_locked_mat.vertex_color_use_as_albedo = true
	_hover_mat = _make_overlay_mat(Color(1.0, 1.0, 1.0, 1.0))
	_hover_mat.vertex_color_use_as_albedo = true

	_chunks_root = Node3D.new()
	_chunks_root.name = "ExpansionChunks"
	add_child(_chunks_root)

	_trim_root = Node3D.new()
	_trim_root.name = "TerrainVerticalTrim"
	add_child(_trim_root)

	_territory_root = Node3D.new()
	_territory_root.name = "TerritoryOverlay"
	add_child(_territory_root)

	_owned_border_mi = MeshInstance3D.new()
	_owned_border_mi.name = "OwnedBorder"
	_owned_border_mi.material_override = _border_mat
	_owned_border_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_territory_root.add_child(_owned_border_mi)

	_expand_grid_mi = MeshInstance3D.new()
	_expand_grid_mi.name = "ExpandGrid"
	_expand_grid_mi.material_override = _expand_locked_mat
	_expand_grid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_expand_grid_mi.visible = false
	_territory_root.add_child(_expand_grid_mi)

	_hover_tile_mi = MeshInstance3D.new()
	_hover_tile_mi.name = "HoverTileHighlight"
	_hover_tile_mi.material_override = _hover_mat
	_hover_tile_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_tile_mi.visible = false
	_territory_root.add_child(_hover_tile_mi)

	_owned_tiles.clear()
	_owned_tiles[Vector2i(0, 0)] = true

	_rebuild_all_chunks()
	_rebuild_territory_overlay()


func _make_overlay_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _natural_height_at(x: float, z: float) -> float:
	var radius: float = Vector2(x, z).length()
	var slope: float = smoothstep(16.0, 80.0, radius)
	var hills: float = _noise.get_noise_2d(x, z) * 14.0 * (0.17 + 0.83 * slope)
	var detail: float = _noise.get_noise_2d(x * 3.1 + 170.0, z * 3.1) * 1.2
	# Bacia original da area inicial (intacta).
	var lake_dist: float = Vector2(x + 76.0, z - 57.0).length()
	var basin: float = (1.0 - smoothstep(15.0, 34.0, lake_dist)) * 11.0
	# Bacias extras: Lago Norte e Lago Oeste (fora da area inicial).
	var d2: float = Vector2(x - 300.0, z + 280.0).length()
	var b2: float = 1.0 - smoothstep(38.0, 74.0, d2)
	var d3: float = Vector2(x + 320.0, z + 240.0).length()
	var b3: float = 1.0 - smoothstep(34.0, 68.0, d3)
	var extra_t: float = maxf(b2, b3)
	# Eleva suavemente os vales fora da area inicial para evitar pocas falsas abaixo da agua.
	var outer_lift: float = smoothstep(125.0, 185.0, radius)
	var lifted_hills: float = lerpf(hills, maxf(hills * 0.5 + 8.5, 2.2), outer_lift)
	var base_hills: float = lerpf(lifted_hills, -2.5, extra_t * 0.85)
	var extra_basin: float = b2 * 7.5 + b3 * 7.0
	# Anel de montanhas suaves nas bordas externas (480 m .. 840 m).
	var ring: float = smoothstep(480.0, 840.0, radius)
	var ridge: float = _noise.get_noise_2d(x * 0.45 + 410.0, z * 0.45 - 230.0) * 0.5 + 0.5
	var mountains: float = ring * ring * (14.0 + ridge * 42.0)
	return base_hills + detail + mountains - basin - extra_basin


func height_at(x: float, z: float) -> float:
	var natural: float = _natural_height_at(x, z)
	for pad in _airfield_pads:
		var c: Vector2 = pad["center"]
		var half_len: float = float(pad.get("length", 600.0)) * 0.5
		var half_wid: float = float(pad.get("width", 160.0)) * 0.5
		var dx: float = absf(x - c.x)
		var dz: float = absf(z - c.y)
		var outside: float = maxf(dx - half_len, dz - half_wid)
		if outside >= 35.0:
			continue
		var blend: float = 1.0 - smoothstep(0.0, 35.0, maxf(outside, 0.0))
		return lerpf(natural, float(pad["height"]), blend)
	return natural


func set_airfield_pads(pads: Array[Dictionary]) -> void:
	# Ajuste local do terreno. O resto da cidade preserva suas alturas.
	var old_pads: Array[Dictionary] = _airfield_pads.duplicate(true)
	_airfield_pads = pads.duplicate(true)
	var dirty := {}
	for pad in old_pads + _airfield_pads:
		var c: Vector2 = pad["center"]
		var half_l: float = float(pad.get("length", 600.0)) * 0.5 + 40.0
		var half_w: float = float(pad.get("width", 160.0)) * 0.5 + 40.0
		_mark_dirty_rect(Rect2(c - Vector2(half_l, half_w),
				Vector2(half_l * 2.0, half_w * 2.0)), dirty)
	_rebuild_dirty_chunks(dirty)


func get_water_level() -> float:
	return WATER_LEVEL


func is_in_bounds(x: float, z: float, margin: float = 0.0) -> bool:
	var lim: float = HALF_SIZE - margin
	return absf(x) <= lim and absf(z) <= lim


func tile_from_world(x: float, z: float) -> Vector2i:
	var tx: int = clampi(int(floorf((x + HALF_SIZE) / TILE_SIZE)) - GRID_HALF, -GRID_HALF, GRID_HALF)
	var tz: int = clampi(int(floorf((z + HALF_SIZE) / TILE_SIZE)) - GRID_HALF, -GRID_HALF, GRID_HALF)
	return Vector2i(tx, tz)


func tile_bounds(tile: Vector2i) -> Rect2:
	var min_x: float = float(tile.x) * TILE_SIZE - TILE_SIZE * 0.5
	var min_z: float = float(tile.y) * TILE_SIZE - TILE_SIZE * 0.5
	return Rect2(min_x, min_z, TILE_SIZE, TILE_SIZE)


func is_valid_tile(tile: Vector2i) -> bool:
	return abs(tile.x) <= GRID_HALF and abs(tile.y) <= GRID_HALF


func is_tile_owned(tile: Vector2i) -> bool:
	return _owned_tiles.has(tile)


func is_world_owned(x: float, z: float) -> bool:
	if not is_in_bounds(x, z):
		return false
	return _owned_tiles.has(tile_from_world(x, z))


func is_tile_adjacent_to_owned(tile: Vector2i) -> bool:
	if not is_valid_tile(tile) or _owned_tiles.has(tile):
		return false
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _owned_tiles.has(tile + d):
			return true
	return false


func get_tile_cost(tile: Vector2i) -> int:
	var ring: int = maxi(abs(tile.x), abs(tile.y))
	if ring <= 0:
		return 0
	return 35000 + (ring - 1) * 20000


func get_tile_name(tile: Vector2i) -> String:
	if tile == Vector2i.ZERO:
		return "Centro Inicial"
	var rect: Rect2 = tile_bounds(tile)
	if rect.has_point(Vector2(300.0, -280.0)):
		return "Lago Norte"
	if rect.has_point(Vector2(-320.0, -240.0)):
		return "Lago Oeste"
	var ns := ""
	if tile.y < 0:
		ns = "Norte"
	elif tile.y > 0:
		ns = "Sul"
	var ew := ""
	if tile.x < 0:
		ew = "Oeste"
	elif tile.x > 0:
		ew = "Leste"
	var dir_lbl := (ns + " " + ew).strip_edges()
	var ring: int = maxi(abs(tile.x), abs(tile.y))
	var prefix := "Serra" if ring >= 3 else ("Vale" if ring == 2 else "Setor")
	return "%s %s (%d,%d)" % [prefix, dir_lbl, tile.x, tile.y]


func get_tile_info(tile: Vector2i) -> Dictionary:
	var owned: bool = is_tile_owned(tile)
	var adj: bool = is_tile_adjacent_to_owned(tile)
	var r: Rect2 = tile_bounds(tile)
	return {
		"tile": tile,
		"name": get_tile_name(tile),
		"owned": owned,
		"adjacent": adj,
		"can_buy": (not owned and adj),
		"cost": get_tile_cost(tile),
		"center": r.position + r.size * 0.5,
	}


func purchase_tile(tile: Vector2i) -> bool:
	if not is_tile_adjacent_to_owned(tile):
		return false
	_owned_tiles[tile] = true
	_generate_chunk(tile)
	_rebuild_territory_overlay()
	_rebuild_hover_overlay()
	tile_purchased.emit(tile)
	return true


func get_owned_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in _owned_tiles.keys():
		out.append(k as Vector2i)
	return out


func serialize_owned_tiles() -> Array:
	var out: Array = []
	for k in _owned_tiles.keys():
		var t: Vector2i = k as Vector2i
		out.append([t.x, t.y])
	return out


func load_owned_tiles(saved: Array) -> void:
	_owned_tiles.clear()
	_owned_tiles[Vector2i(0, 0)] = true
	for item in saved:
		if item is Array and (item as Array).size() >= 2:
			var t := Vector2i(int(item[0]), int(item[1]))
			if is_valid_tile(t):
				_owned_tiles[t] = true
	_rebuild_all_chunks()
	_rebuild_territory_overlay()
	_rebuild_hover_overlay()


func set_expand_mode(enabled: bool) -> void:
	_expand_mode = enabled
	if not enabled:
		_hovered_tile = Vector2i(999, 999)
	if _expand_grid_mi != null:
		_expand_grid_mi.visible = enabled and not _xray_enabled
	if _hover_tile_mi != null:
		_hover_tile_mi.visible = enabled and not _xray_enabled and is_valid_tile(_hovered_tile)
	if enabled:
		_rebuild_territory_overlay()


func set_hovered_tile(tile: Vector2i) -> void:
	if tile == _hovered_tile:
		return
	_hovered_tile = tile
	_rebuild_hover_overlay()


func set_xray_mode(enabled: bool) -> void:
	_xray_enabled = enabled
	for k in _chunk_nodes.keys():
		var pair: Dictionary = _chunk_nodes[k]
		var mi: MeshInstance3D = pair.get("mesh", null) as MeshInstance3D
		if mi != null:
			mi.material_override = _xray_material if enabled else null
	if _trim_root != null:
		_trim_root.visible = not enabled
	if _territory_root != null:
		_territory_root.visible = not enabled


func set_road_profiles(profiles: Array[Dictionary]) -> void:
	var dirty: Dictionary = {}
	_mark_dirty_roads(_road_profiles, dirty)
	_road_profiles = profiles.duplicate(true)
	_mark_dirty_roads(_road_profiles, dirty)
	_rebuild_dirty_chunks(dirty)


func set_lot_profiles(profiles: Array[Dictionary]) -> void:
	var dirty: Dictionary = {}
	_mark_dirty_lots(_lot_profiles, dirty)
	_lot_profiles = profiles.duplicate(true)
	_mark_dirty_lots(_lot_profiles, dirty)
	_rebuild_dirty_chunks(dirty)


func _mark_dirty_rect(rect: Rect2, dirty: Dictionary) -> void:
	var min_t: Vector2i = tile_from_world(rect.position.x, rect.position.y)
	var max_t: Vector2i = tile_from_world(rect.end.x, rect.end.y)
	for tz in range(min_t.y, max_t.y + 1):
		for tx in range(min_t.x, max_t.x + 1):
			dirty[Vector2i(tx, tz)] = true


func _mark_dirty_roads(profiles: Array[Dictionary], dirty: Dictionary) -> void:
	for road in profiles:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var min_x: float = minf(a.x, b.x) - 14.0
		var max_x: float = maxf(a.x, b.x) + 14.0
		var min_z: float = minf(a.z, b.z) - 14.0
		var max_z: float = maxf(a.z, b.z) + 14.0
		_mark_dirty_rect(Rect2(min_x, min_z, max_x - min_x, max_z - min_z), dirty)


func _mark_dirty_lots(profiles: Array[Dictionary], dirty: Dictionary) -> void:
	for lot in profiles:
		var c: Vector2 = lot["center"]
		var hw: float = float(lot["width"]) * 0.5 + 8.0
		var hd: float = float(lot["depth"]) * 0.5 + 8.0
		_mark_dirty_rect(Rect2(c.x - hw, c.y - hd, hw * 2.0, hd * 2.0), dirty)


func _rebuild_dirty_chunks(dirty: Dictionary) -> void:
	if dirty.is_empty():
		return
	for k in dirty.keys():
		var t: Vector2i = k as Vector2i
		if is_valid_tile(t):
			_generate_chunk(t)
	if _expand_mode:
		_rebuild_territory_overlay()


func _rebuild_all_chunks() -> void:
	for tz in range(-GRID_HALF, GRID_HALF + 1):
		for tx in range(-GRID_HALF, GRID_HALF + 1):
			_generate_chunk(Vector2i(tx, tz))


func lot_height_at(x: float, z: float) -> float:
	return _sample_lot_filtered(x, z, _lot_profiles).x


func graded_height_at(x: float, z: float) -> float:
	return _sample_vertex_filtered(x, z, _road_profiles, _lot_profiles).x


func _sample_lot_filtered(x: float, z: float, lots: Array[Dictionary]) -> Vector2:
	var natural: float = height_at(x, z)
	if lots.is_empty():
		return Vector2(natural, 0.0)
	var closest_weight: float = 0.0
	var target: float = natural
	for lot in lots:
		var center: Vector2 = lot["center"]
		var half_width: float = float(lot["width"]) * 0.5
		var half_depth: float = float(lot["depth"]) * 0.5
		var dx: float = maxf(absf(x - center.x) - half_width, 0.0)
		var dz: float = maxf(absf(z - center.y) - half_depth, 0.0)
		var outside_distance: float = Vector2(dx, dz).length()
		var weight: float = 1.0 - smoothstep(0.0, 4.5, outside_distance)
		if weight > closest_weight:
			closest_weight = weight
			target = float(lot["level"])
	return Vector2(lerpf(natural, target, closest_weight), closest_weight)


## Retorna (altura_final, mascara_acostamento_via, mascara_gramado_lote).
func _sample_vertex_filtered(x: float, z: float, roads: Array[Dictionary], lots: Array[Dictionary]) -> Vector3:
	var lot_sample: Vector2 = _sample_lot_filtered(x, z, lots)
	var natural: float = lot_sample.x
	var lot_mask: float = lot_sample.y
	if roads.is_empty():
		return Vector3(natural, 0.0, lot_mask)
	var closest: float = INF
	var grade: float = natural
	var point := Vector2(x, z)
	for road in roads:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var from := Vector2(a.x, a.z)
		var vector := Vector2(b.x - a.x, b.z - a.z)
		var squared: float = vector.length_squared()
		if squared < 0.0001:
			continue
		var t: float = clampf((point - from).dot(vector) / squared, 0.0, 1.0)
		var separation: float = point.distance_to(from + vector * t)
		if separation < closest:
			closest = separation
			grade = lerpf(float(road["y0"]), float(road["y1"]), t)
	if closest >= 12.5:
		return Vector3(natural, 0.0, lot_mask)
	var blend: float = 1.0 - smoothstep(6.4, 12.5, closest)
	var road_mask: float = 1.0 - smoothstep(5.4, 9.6, closest)
	return Vector3(lerpf(natural, grade - 0.08, blend), road_mask, lot_mask * (1.0 - road_mask * 0.7))


func mesh_height_at(x: float, z: float) -> float:
	var tile: Vector2i = tile_from_world(x, z)
	var rect: Rect2 = tile_bounds(tile)
	var step: float = OWNED_STEP if is_tile_owned(tile) else LOCKED_STEP
	var cells: float = TILE_SIZE / step
	var fx: float = clampf((x - rect.position.x) / step, 0.0, cells - 0.0001)
	var fz: float = clampf((z - rect.position.y) / step, 0.0, cells - 0.0001)
	var ix: int = int(floorf(fx))
	var iz: int = int(floorf(fz))
	var tx: float = fx - float(ix)
	var tz: float = fz - float(iz)
	var x0: float = rect.position.x + float(ix) * step
	var z0: float = rect.position.y + float(iz) * step
	var y00: float = graded_height_at(x0, z0)
	var y10: float = graded_height_at(x0 + step, z0)
	var y01: float = graded_height_at(x0, z0 + step)
	var y11: float = graded_height_at(x0 + step, z0 + step)
	if tx + tz <= 1.0:
		return y00 * (1.0 - tx - tz) + y10 * tx + y01 * tz
	return y11 * (tx + tz - 1.0) + y10 * (1.0 - tz) + y01 * (1.0 - tx)


func _build_terrain_material() -> ShaderMaterial:
	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = SEED + 77
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail_noise.frequency = 0.06
	detail_noise.fractal_octaves = 3
	var img: Image = detail_noise.get_seamless_image(128, 128)
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float water_level = -1.2;
uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_masks;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_masks = COLOR.rgb;
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	float slope = clamp(1.0 - n.y, 0.0, 1.0);
	float h = v_world_pos.y;

	vec2 p = v_world_pos.xz;
	float macro = texture(detail_noise, p * 0.017).r;
	float mid   = texture(detail_noise, p * 0.071 + vec2(0.37, 0.19)).r;
	float micro = texture(detail_noise, p * 0.31  + vec2(0.11, 0.73)).r;
	float grain = macro * 0.45 + mid * 0.35 + micro * 0.20;

	vec3 grass_lush = vec3(0.18, 0.33, 0.11);
	vec3 grass_warm = vec3(0.33, 0.41, 0.18);
	vec3 lawn_col   = vec3(0.22, 0.38, 0.15);
	vec3 dirt_col   = vec3(0.38, 0.34, 0.26);
	vec3 rock_col   = vec3(0.33, 0.34, 0.32);
	vec3 sand_col   = vec3(0.56, 0.50, 0.36);
	vec3 mud_col    = vec3(0.18, 0.16, 0.11);

	vec3 albedo = mix(grass_lush, grass_warm, smoothstep(0.32, 0.72, macro * 0.7 + mid * 0.3));
	albedo *= mix(0.84, 1.15, grain);

	// Altitude mais alta ganha tom seco e rochoso (e topo claro nas serras externas)
	float alpine_w = smoothstep(5.5, 16.0, h);
	albedo = mix(albedo, vec3(0.36, 0.39, 0.25) * mix(0.88, 1.12, mid), alpine_w * 0.55);
	float peak_w = smoothstep(32.0, 56.0, h);
	albedo = mix(albedo, vec3(0.56, 0.58, 0.56) * mix(0.85, 1.10, mid), peak_w * 0.75);

	// Gramado cuidado ao redor dos lotes construidos
	float lot_w = smoothstep(0.12, 0.85, v_masks.g);
	float stripe = 0.94 + 0.06 * sin(p.x * 0.9 + p.y * 0.9);
	albedo = mix(albedo, lawn_col * stripe * mix(0.92, 1.07, micro), lot_w * 0.82);

	// Rocha estratificada nas encostas
	float rock_w = smoothstep(0.16, 0.44, slope + (mid - 0.5) * 0.12);
	float strata = sin(h * 2.3 + mid * 4.5) * 0.5 + 0.5;
	albedo = mix(albedo, rock_col * mix(0.76, 1.18, strata), rock_w);

	// Terra/cascalho suave no acostamento das ruas
	float road_w = smoothstep(0.12, 0.92, v_masks.r);
	albedo = mix(albedo, dirt_col * mix(0.86, 1.12, micro), road_w * 0.72);

	// Orla arenosa e margem umida dos lagos
	float shore_w = 1.0 - smoothstep(water_level - 0.25, water_level + 1.5, h);
	albedo = mix(albedo, sand_col * mix(0.88, 1.08, mid), shore_w * (1.0 - rock_w * 0.5));

	float wet_w = 1.0 - smoothstep(water_level - 0.5, water_level + 0.15, h);
	albedo = mix(albedo, mix(albedo * 0.62, mud_col, 0.42), wet_w);

	// Areas ainda nao compradas ficam levemente frias/dessaturadas
	float owned_w = clamp(v_masks.b, 0.0, 1.0);
	float lum = dot(albedo, vec3(0.299, 0.587, 0.114));
	vec3 locked_tint = mix(vec3(lum), albedo, 0.82) * vec3(0.92, 0.95, 0.98);
	albedo = mix(locked_tint, albedo, owned_w);

	ALBEDO = albedo;
	ROUGHNESS = mix(0.93, 0.26, wet_w * 0.88);
	SPECULAR = mix(0.16, 0.55, wet_w);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("water_level", WATER_LEVEL)
	mat.set_shader_parameter("detail_noise", tex)
	return mat


func _filter_roads_for_rect(rect: Rect2) -> Array[Dictionary]:
	var expanded: Rect2 = rect.grow(14.0)
	var out: Array[Dictionary] = []
	for road in _road_profiles:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var min_x: float = minf(a.x, b.x)
		var max_x: float = maxf(a.x, b.x)
		var min_z: float = minf(a.z, b.z)
		var max_z: float = maxf(a.z, b.z)
		var r_rect := Rect2(min_x, min_z, max_x - min_x, max_z - min_z)
		if expanded.intersects(r_rect, true):
			out.append(road)
	return out


func _filter_lots_for_rect(rect: Rect2) -> Array[Dictionary]:
	var expanded: Rect2 = rect.grow(10.0)
	var out: Array[Dictionary] = []
	for lot in _lot_profiles:
		var c: Vector2 = lot["center"]
		if expanded.has_point(c):
			out.append(lot)
	return out


func _add_skirt_quad(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	nrm: Vector3,
	c0: Color,
	c1: Color,
	flip: bool
) -> void:
	var b0 := Vector3(p0.x, p0.y - SKIRT_DEPTH, p0.z)
	var b1 := Vector3(p1.x, p1.y - SKIRT_DEPTH, p1.z)
	var uv0 := Vector2(p0.x / 25.0, p0.z / 25.0)
	var uv1 := Vector2(p1.x / 25.0, p1.z / 25.0)
	if not flip:
		st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
		st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(b0)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)
		st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(b0)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(b1)
	else:
		st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)
		st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(b0)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(b1)
		st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(b0)


func _generate_chunk(tile: Vector2i) -> void:
	var is_center: bool = (tile == Vector2i.ZERO)
	var parent: Node = self if is_center else _chunks_root
	var mesh_name: String = "Landscape" if is_center else "Landscape_%d_%d" % [tile.x, tile.y]
	var skirt_name: String = "LandscapeSkirt" if is_center else "LandscapeSkirt_%d_%d" % [tile.x, tile.y]
	var col_name: String = "LandscapeCollision" if is_center else "LandscapeCollision_%d_%d" % [tile.x, tile.y]

	if _chunk_nodes.has(tile):
		var old_pair: Dictionary = _chunk_nodes[tile]
		for key in ["mesh", "skirt", "col"]:
			var old_n: Node = old_pair.get(key, null) as Node
			if old_n != null and is_instance_valid(old_n) and old_n.get_parent() != null:
				old_n.get_parent().remove_child(old_n)
				old_n.queue_free()

	var owned: bool = is_tile_owned(tile)
	var owned_f: float = 1.0 if owned else 0.0
	var step: float = OWNED_STEP if owned else LOCKED_STEP
	var cells: int = int(roundf(TILE_SIZE / step))
	var stride: int = cells + 1
	var rect: Rect2 = tile_bounds(tile)
	var local_roads: Array[Dictionary] = _filter_roads_for_rect(rect)
	var local_lots: Array[Dictionary] = _filter_lots_for_rect(rect)

	var heights := PackedFloat32Array()
	heights.resize(stride * stride)
	var colors: Array[Color] = []
	colors.resize(stride * stride)

	for zi in range(stride):
		var z: float = rect.position.y + float(zi) * step
		for xi in range(stride):
			var x: float = rect.position.x + float(xi) * step
			var sample: Vector3 = _sample_vertex_filtered(x, z, local_roads, local_lots)
			var idx: int = zi * stride + xi
			heights[idx] = sample.x
			colors[idx] = Color(sample.y, sample.z, owned_f, 1.0)

	# Superficie superior do chunk (todas as normais com y > 0.0 -> preserva M02).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zi in range(stride):
		var z: float = rect.position.y + float(zi) * step
		var zm: int = maxi(zi - 1, 0)
		var zp: int = mini(zi + 1, cells)
		var dz_span: float = float(zp - zm) * step
		for xi in range(stride):
			var x: float = rect.position.x + float(xi) * step
			var xm: int = maxi(xi - 1, 0)
			var xp: int = mini(xi + 1, cells)
			var dx_span: float = float(xp - xm) * step
			var idx: int = zi * stride + xi
			var hL: float = heights[zi * stride + xm]
			var hR: float = heights[zi * stride + xp]
			var hU: float = heights[zm * stride + xi]
			var hD: float = heights[zp * stride + xi]
			var nrm := Vector3((hL - hR) / dx_span, 1.0, (hU - hD) / dz_span).normalized()
			st.set_normal(nrm)
			st.set_color(colors[idx])
			st.set_uv(Vector2(x / 25.0, z / 25.0))
			st.add_vertex(Vector3(x, heights[idx], z))

	for zi in range(cells):
		for xi in range(cells):
			var i: int = zi * stride + xi
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + stride)
			st.add_index(i + 1)
			st.add_index(i + stride + 1)
			st.add_index(i + stride)

	var terrain_mesh: ArrayMesh = st.commit()
	terrain_mesh.surface_set_material(0, _terrain_material)

	var visible_mesh := MeshInstance3D.new()
	visible_mesh.name = mesh_name
	visible_mesh.mesh = terrain_mesh
	if _xray_enabled and _xray_material != null:
		visible_mesh.material_override = _xray_material
	parent.add_child(visible_mesh)

	var skirt_mi: MeshInstance3D = null
	if owned:
		# Saias verticais em SurfaceTool proprio (isoladas em TerrainVerticalTrim).
		var st_skirt := SurfaceTool.new()
		st_skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
		for xi in range(cells):
			var x0: float = rect.position.x + float(xi) * step
			var x1: float = x0 + step
			var i_n0: int = xi
			var i_n1: int = xi + 1
			_add_skirt_quad(st_skirt, Vector3(x0, heights[i_n0], rect.position.y), Vector3(x1, heights[i_n1], rect.position.y), Vector3(0.0, 0.0, -1.0), colors[i_n0], colors[i_n1], false)
			var i_s0: int = cells * stride + xi
			var i_s1: int = i_s0 + 1
			_add_skirt_quad(st_skirt, Vector3(x0, heights[i_s0], rect.end.y), Vector3(x1, heights[i_s1], rect.end.y), Vector3(0.0, 0.0, 1.0), colors[i_s0], colors[i_s1], true)

		for zi in range(cells):
			var z0: float = rect.position.y + float(zi) * step
			var z1: float = z0 + step
			var i_w0: int = zi * stride
			var i_w1: int = (zi + 1) * stride
			_add_skirt_quad(st_skirt, Vector3(rect.position.x, heights[i_w0], z0), Vector3(rect.position.x, heights[i_w1], z1), Vector3(-1.0, 0.0, 0.0), colors[i_w0], colors[i_w1], true)
			var i_e0: int = zi * stride + cells
			var i_e1: int = (zi + 1) * stride + cells
			_add_skirt_quad(st_skirt, Vector3(rect.end.x, heights[i_e0], z0), Vector3(rect.end.x, heights[i_e1], z1), Vector3(1.0, 0.0, 0.0), colors[i_e0], colors[i_e1], false)

		var skirt_mesh: ArrayMesh = st_skirt.commit()
		skirt_mesh.surface_set_material(0, _terrain_material)

		skirt_mi = MeshInstance3D.new()
		skirt_mi.name = skirt_name
		skirt_mi.mesh = skirt_mesh
		skirt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trim_root.add_child(skirt_mi)

	var collision := CollisionShape3D.new()
	collision.name = col_name
	collision.shape = terrain_mesh.create_trimesh_shape()
	parent.add_child(collision)

	_chunk_nodes[tile] = {"mesh": visible_mesh, "skirt": skirt_mi, "col": collision}


func _append_border_ribbon(st: SurfaceTool, p0: Vector2, p1: Vector2, half_w: float, lift: float, col: Color, segs: int = 20) -> void:
	var dir: Vector2 = (p1 - p0).normalized()
	var perp := Vector2(-dir.y, dir.x) * half_w
	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var q0: Vector2 = p0.lerp(p1, t0)
		var q1: Vector2 = p0.lerp(p1, t1)
		var y0: float = maxf(mesh_height_at(q0.x, q0.y), WATER_LEVEL) + lift
		var y1: float = maxf(mesh_height_at(q1.x, q1.y), WATER_LEVEL) + lift
		var l0 := Vector3(q0.x - perp.x, y0, q0.y - perp.y)
		var r0 := Vector3(q0.x + perp.x, y0, q0.y + perp.y)
		var l1 := Vector3(q1.x - perp.x, y1, q1.y - perp.y)
		var r1 := Vector3(q1.x + perp.x, y1, q1.y + perp.y)
		st.set_color(col); st.add_vertex(l0)
		st.set_color(col); st.add_vertex(l1)
		st.set_color(col); st.add_vertex(r0)
		st.set_color(col); st.add_vertex(r0)
		st.set_color(col); st.add_vertex(l1)
		st.set_color(col); st.add_vertex(r1)


func _append_tile_fill(st: SurfaceTool, tile: Vector2i, col: Color, lift: float, divs: int = 6) -> void:
	var rect: Rect2 = tile_bounds(tile)
	var dx: float = rect.size.x / float(divs)
	var dz: float = rect.size.y / float(divs)
	for iz in range(divs):
		var z0: float = rect.position.y + float(iz) * dz
		var z1: float = z0 + dz
		for ix in range(divs):
			var x0: float = rect.position.x + float(ix) * dx
			var x1: float = x0 + dx
			var v00 := Vector3(x0, maxf(mesh_height_at(x0, z0), WATER_LEVEL) + lift, z0)
			var v10 := Vector3(x1, maxf(mesh_height_at(x1, z0), WATER_LEVEL) + lift, z0)
			var v01 := Vector3(x0, maxf(mesh_height_at(x0, z1), WATER_LEVEL) + lift, z1)
			var v11 := Vector3(x1, maxf(mesh_height_at(x1, z1), WATER_LEVEL) + lift, z1)
			st.set_color(col); st.add_vertex(v00)
			st.set_color(col); st.add_vertex(v10)
			st.set_color(col); st.add_vertex(v01)
			st.set_color(col); st.add_vertex(v10)
			st.set_color(col); st.add_vertex(v11)
			st.set_color(col); st.add_vertex(v01)


func _append_tile_outline(st: SurfaceTool, tile: Vector2i, half_w: float, lift: float, col: Color) -> void:
	var r: Rect2 = tile_bounds(tile)
	var tl := Vector2(r.position.x, r.position.y)
	var tr := Vector2(r.end.x, r.position.y)
	var bl := Vector2(r.position.x, r.end.y)
	var br := Vector2(r.end.x, r.end.y)
	_append_border_ribbon(st, tl, tr, half_w, lift, col, 16)
	_append_border_ribbon(st, tr, br, half_w, lift, col, 16)
	_append_border_ribbon(st, br, bl, half_w, lift, col, 16)
	_append_border_ribbon(st, bl, tl, half_w, lift, col, 16)


func _rebuild_territory_overlay() -> void:
	if _owned_border_mi == null or _expand_grid_mi == null:
		return
	var st_own := SurfaceTool.new()
	st_own.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in _owned_tiles.keys():
		var t: Vector2i = k as Vector2i
		var r: Rect2 = tile_bounds(t)
		var tl := Vector2(r.position.x, r.position.y)
		var tr := Vector2(r.end.x, r.position.y)
		var bl := Vector2(r.position.x, r.end.y)
		var br := Vector2(r.end.x, r.end.y)
		if not _owned_tiles.has(t + Vector2i(0, -1)):
			_append_border_ribbon(st_own, tl, tr, 0.95, 0.45, Color.WHITE, 20)
		if not _owned_tiles.has(t + Vector2i(0, 1)):
			_append_border_ribbon(st_own, bl, br, 0.95, 0.45, Color.WHITE, 20)
		if not _owned_tiles.has(t + Vector2i(-1, 0)):
			_append_border_ribbon(st_own, tl, bl, 0.95, 0.45, Color.WHITE, 20)
		if not _owned_tiles.has(t + Vector2i(1, 0)):
			_append_border_ribbon(st_own, tr, br, 0.95, 0.45, Color.WHITE, 20)
	_owned_border_mi.mesh = st_own.commit()

	var st_grid := SurfaceTool.new()
	st_grid.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tz in range(-GRID_HALF, GRID_HALF + 1):
		for tx in range(-GRID_HALF, GRID_HALF + 1):
			var t := Vector2i(tx, tz)
			if is_tile_owned(t):
				_append_tile_outline(st_grid, t, 1.0, 0.50, Color(0.24, 0.90, 0.68, 0.52))
			elif is_tile_adjacent_to_owned(t):
				_append_tile_fill(st_grid, t, Color(0.22, 0.88, 0.62, 0.14), 0.60, 6)
				_append_tile_outline(st_grid, t, 1.5, 0.68, Color(0.28, 0.96, 0.70, 0.92))
			else:
				_append_tile_outline(st_grid, t, 0.9, 0.52, Color(0.75, 0.82, 0.90, 0.28))
	_expand_grid_mi.mesh = st_grid.commit()
	_expand_grid_mi.visible = _expand_mode and not _xray_enabled


func _rebuild_hover_overlay() -> void:
	if _hover_tile_mi == null:
		return
	if not _expand_mode or not is_valid_tile(_hovered_tile) or _xray_enabled:
		_hover_tile_mi.visible = false
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fill_col := Color(0.95, 0.35, 0.32, 0.16)
	var line_col := Color(0.98, 0.45, 0.42, 0.92)
	if is_tile_owned(_hovered_tile):
		fill_col = Color(0.32, 0.78, 1.0, 0.14)
		line_col = Color(0.45, 0.86, 1.0, 0.95)
	elif is_tile_adjacent_to_owned(_hovered_tile):
		fill_col = Color(0.24, 0.95, 0.62, 0.26)
		line_col = Color(0.65, 1.0, 0.82, 1.0)
	_append_tile_fill(st, _hovered_tile, fill_col, 0.78, 6)
	_append_tile_outline(st, _hovered_tile, 2.2, 0.88, line_col)
	_hover_tile_mi.mesh = st.commit()
	_hover_tile_mi.visible = true