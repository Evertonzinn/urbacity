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


func mesh_height_at(x: float, z: float) -> float:
	# Altura da malha renderizada, interpolada pelos mesmos triângulos do terreno.
	# Não confundir com height_at(), que usa ruído contínuo entre os vértices.
	var fx: float = clampf((x + HALF_SIZE) / GRID_STEP, 0.0, (HALF_SIZE * 2.0 / GRID_STEP) - 0.0001)
	var fz: float = clampf((z + HALF_SIZE) / GRID_STEP, 0.0, (HALF_SIZE * 2.0 / GRID_STEP) - 0.0001)
	var ix: int = int(floorf(fx))
	var iz: int = int(floorf(fz))
	var tx: float = fx - float(ix)
	var tz: float = fz - float(iz)
	var x0: float = -HALF_SIZE + float(ix) * GRID_STEP
	var z0: float = -HALF_SIZE + float(iz) * GRID_STEP
	var y00: float = height_at(x0, z0)
	var y10: float = height_at(x0 + GRID_STEP, z0)
	var y01: float = height_at(x0, z0 + GRID_STEP)
	var y11: float = height_at(x0 + GRID_STEP, z0 + GRID_STEP)
	if tx + tz <= 1.0:
		return y00 * (1.0 - tx - tz) + y10 * tx + y01 * tz
	return y11 * (tx + tz - 1.0) + y10 * (1.0 - tz) + y01 * (1.0 - tx)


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
			# Face frontal orientada para +Y, consistente com as vias.
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + cells + 1)
			st.add_index(i + 1)
			st.add_index(i + cells + 2)
			st.add_index(i + cells + 1)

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
