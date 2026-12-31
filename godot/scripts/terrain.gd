extends StaticBody3D
## Terreno determinístico com shader multi-bioma leve (GL Compatibility).
## Geometria e colisão continuam sendo reconstruídas apenas ao alterar vias/lotes.

const HALF_SIZE := 120.0
const GRID_STEP := 3.0
const SEED := 314159
const WATER_LEVEL := -1.2

var _noise: FastNoiseLite
var _road_profiles: Array[Dictionary] = []
var _lot_profiles: Array[Dictionary] = []
var _terrain_material: ShaderMaterial
var _xray_material: StandardMaterial3D
var _xray_enabled := false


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
	_generate()


func height_at(x: float, z: float) -> float:
	var radius: float = Vector2(x, z).length()
	var slope: float = smoothstep(16.0, 80.0, radius)
	var hills: float = _noise.get_noise_2d(x, z) * 14.0 * (0.17 + 0.83 * slope)
	var detail: float = _noise.get_noise_2d(x * 3.1 + 170.0, z * 3.1) * 1.2
	var lake_dist: float = Vector2(x + 76.0, z - 57.0).length()
	var basin: float = (1.0 - smoothstep(15.0, 34.0, lake_dist)) * 11.0
	return hills + detail - basin


func get_water_level() -> float:
	return WATER_LEVEL


func set_xray_mode(enabled: bool) -> void:
	_xray_enabled = enabled
	var mesh_node: MeshInstance3D = get_node_or_null("Landscape") as MeshInstance3D
	if mesh_node != null:
		mesh_node.material_override = _xray_material if enabled else null


func set_road_profiles(profiles: Array[Dictionary]) -> void:
	_road_profiles = profiles.duplicate(true)
	_generate()


func set_lot_profiles(profiles: Array[Dictionary]) -> void:
	_lot_profiles = profiles.duplicate(true)
	_generate()


func lot_height_at(x: float, z: float) -> float:
	return _sample_lot(x, z).x


func graded_height_at(x: float, z: float) -> float:
	return _sample_vertex(x, z).x


func _sample_lot(x: float, z: float) -> Vector2:
	var natural: float = height_at(x, z)
	var closest_weight: float = 0.0
	var target: float = natural
	for lot in _lot_profiles:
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
func _sample_vertex(x: float, z: float) -> Vector3:
	var lot_sample: Vector2 = _sample_lot(x, z)
	var natural: float = lot_sample.x
	var lot_mask: float = lot_sample.y
	var closest: float = INF
	var grade: float = natural
	var point := Vector2(x, z)
	for road in _road_profiles:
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
	var fx: float = clampf((x + HALF_SIZE) / GRID_STEP, 0.0, (HALF_SIZE * 2.0 / GRID_STEP) - 0.0001)
	var fz: float = clampf((z + HALF_SIZE) / GRID_STEP, 0.0, (HALF_SIZE * 2.0 / GRID_STEP) - 0.0001)
	var ix: int = int(floorf(fx))
	var iz: int = int(floorf(fz))
	var tx: float = fx - float(ix)
	var tz: float = fz - float(iz)
	var x0: float = -HALF_SIZE + float(ix) * GRID_STEP
	var z0: float = -HALF_SIZE + float(iz) * GRID_STEP
	var y00: float = graded_height_at(x0, z0)
	var y10: float = graded_height_at(x0 + GRID_STEP, z0)
	var y01: float = graded_height_at(x0, z0 + GRID_STEP)
	var y11: float = graded_height_at(x0 + GRID_STEP, z0 + GRID_STEP)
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
varying vec2 v_masks;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_masks = COLOR.rg;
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

	// Altitude mais alta ganha tom ligeiramente mais seco e rochoso
	float alpine_w = smoothstep(5.5, 11.5, h);
	albedo = mix(albedo, vec3(0.36, 0.39, 0.25) * mix(0.88, 1.12, mid), alpine_w * 0.55);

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

	// Orla arenosa e margem umida do lago
	float shore_w = 1.0 - smoothstep(water_level - 0.25, water_level + 1.5, h);
	albedo = mix(albedo, sand_col * mix(0.88, 1.08, mid), shore_w * (1.0 - rock_w * 0.5));

	float wet_w = 1.0 - smoothstep(water_level - 0.9, water_level + 0.35, h);
	albedo = mix(albedo, mix(albedo * 0.62, mud_col, 0.42), wet_w);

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


func _generate() -> void:
	for old in get_children():
		if old is MeshInstance3D or old is CollisionShape3D:
			remove_child(old)
			old.queue_free()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := int(round(HALF_SIZE * 2.0 / GRID_STEP))
	for zi in range(cells + 1):
		for xi in range(cells + 1):
			var x: float = -HALF_SIZE + xi * GRID_STEP
			var z: float = -HALF_SIZE + zi * GRID_STEP
			var sample: Vector3 = _sample_vertex(x, z)
			st.set_color(Color(sample.y, sample.z, 0.0, 1.0))
			st.set_uv(Vector2(x / 25.0, z / 25.0))
			st.add_vertex(Vector3(x, sample.x, z))

	for zi in range(cells):
		for xi in range(cells):
			var i: int = zi * (cells + 1) + xi
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + cells + 1)
			st.add_index(i + 1)
			st.add_index(i + cells + 2)
			st.add_index(i + cells + 1)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()
	terrain_mesh.surface_set_material(0, _terrain_material)

	var visible_mesh := MeshInstance3D.new()
	visible_mesh.name = "Landscape"
	visible_mesh.mesh = terrain_mesh
	if _xray_enabled and _xray_material != null:
		visible_mesh.material_override = _xray_material
	add_child(visible_mesh)

	var collision := CollisionShape3D.new()
	collision.name = "LandscapeCollision"
	collision.shape = terrain_mesh.create_trimesh_shape()
	add_child(collision)