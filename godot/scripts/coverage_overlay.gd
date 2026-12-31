extends Node3D
## Visualizacao de areas de cobertura separada do controlador do jogo.
var _terrain
var _mats: Dictionary = {}
var _plane_mesh: PlaneMesh

func configure(terrain, ring_texture: Texture2D, colors: Dictionary) -> void:
	_terrain = terrain
	_plane_mesh = PlaneMesh.new()
	_plane_mesh.size = Vector2(2.0, 2.0)
	for key_raw in colors.keys():
		var key: String = String(key_raw)
		var col: Color = colors[key]
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ring_texture
		mat.albedo_color = Color(col.r, col.g, col.b, 0.42)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mats[key] = mat


func rebuild(sim, mode: String, xray_enabled: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	visible = not xray_enabled and not mode.is_empty()
	if mode.is_empty() or sim == null or _terrain == null:
		return
	var sources: Dictionary = sim.get_coverage_sources(mode)
	var y_bias := 0.55
	for key_raw in sources.keys():
		var z_key: String = String(key_raw)
		var mat: StandardMaterial3D = _mats.get(z_key)
		if mat == null:
			continue
		var list: Array = sources[z_key]
		for entry in list:
			var pos: Vector2 = entry["pos"]
			var radius: float = float(entry["radius"])
			if radius <= 0.1:
				continue
			var ring := MeshInstance3D.new()
			ring.mesh = _plane_mesh
			ring.material_override = mat
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.position = Vector3(pos.x, _terrain.mesh_height_at(pos.x, pos.y) + y_bias, pos.y)
			ring.scale = Vector3(radius, 1.0, radius)
			add_child(ring)
		y_bias += 0.08
