extends StaticBody3D
## Terreno determinístico: a mesma seed recria o mesmo relevo.
## Geometria e colisão são construídas uma vez, não a cada frame.

const HALF_SIZE := 120.0
const GRID_STEP := 3.0
const SEED := 314159

var _noise: FastNoiseLite


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = SEED
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.012
	_generate()


func height_at(x: float, z: float) -> float:
	var radius: float = Vector2(x, z).length()
	var slope: float = smoothstep(16.0, 80.0, radius)
	var hills: float = _noise.get_noise_2d(x, z) * 14.0 * (0.17 + 0.83 * slope)
	var detail: float = _noise.get_noise_2d(x * 3.1 + 170.0, z * 3.1) * 1.2
	var lake_dist: float = Vector2(x + 76.0, z - 57.0).length()
	var basin: float = (1.0 - smoothstep(15.0, 34.0, lake_dist)) * 11.0
	return hills + detail - basin


func _generate() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := int(round(HALF_SIZE * 2.0 / GRID_STEP))
	for zi in range(cells + 1):
		for xi in range(cells + 1):
			var x: float = -HALF_SIZE + xi * GRID_STEP
			var z: float = -HALF_SIZE + zi * GRID_STEP
			var h: float = height_at(x, z)
			var color := Color(0.255, 0.36, 0.19)
			if h > 7.0:
				color = Color(0.36, 0.38, 0.27)
			elif h < -2.2:
				color = Color(0.47, 0.42, 0.3)
			elif h > 2.0:
				color = Color(0.32, 0.42, 0.22)
			st.set_color(color)
			st.set_uv(Vector2(x / 25.0, z / 25.0))
			st.add_vertex(Vector3(x, h, z))

	for zi in range(cells):
		for xi in range(cells):
			var i: int = zi * (cells + 1) + xi
			st.add_index(i)
			st.add_index(i + cells + 1)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + cells + 1)
			st.add_index(i + cells + 2)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.98
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain_mesh.surface_set_material(0, mat)

	var visible_mesh := MeshInstance3D.new()
	visible_mesh.name = "Landscape"
	visible_mesh.mesh = terrain_mesh
	add_child(visible_mesh)

	var collision := CollisionShape3D.new()
	collision.name = "LandscapeCollision"
	collision.shape = terrain_mesh.create_trimesh_shape()
	add_child(collision)
