extends Node3D
## Canteiro de obras leve (GL Compatibility / GT 730):
## - Obra nova: 3 estagios (Fundacao -> Estrutura -> Acabamento) partindo do 0.
## - Evolucao: cerca o predio existente, sobe andaimes/lajes e revela o novo nivel.

signal stage_changed(stage: int)
signal construction_finished()

const STAGE_STRUCTURE := 0.35
const STAGE_FINISH := 0.85
const BAR_WIDTH := 5.6

static var _mats: Dictionary = {}

var duration := 12.0
var elapsed := 0.0
var progress := 0.0
var stage := 1
var finished := false
var auto_tick := false
var zone_label := ""
var is_upgrade := false

var _lot_size := Vector2(10.0, 11.0)
var _target_height := 9.0
var _existing_height := 0.0
var _anim_time := 0.0
var _base_jib_yaw := 0.0

var _slab_base: MeshInstance3D
var _fence_root: Node3D
var _materials_root: Node3D
var _structure_root: Node3D
var _core_mesh: MeshInstance3D
var _columns: Array[MeshInstance3D] = []
var _slabs: Array[MeshInstance3D] = []

var _crane_root: Node3D
var _crane_mast: MeshInstance3D
var _crane_pivot: Node3D
var _trolley_root: Node3D
var _cable_mesh: MeshInstance3D
var _hook_mesh: MeshInstance3D

var _hud_anchor: Node3D
var _bar_fill: MeshInstance3D
var _timer_label: Label3D


static func _get_mat(key: String, col: Color, unshaded: bool = false, rough: float = 0.88, metal: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = rough
		m.metallic = metal
	_mats[key] = m
	return m


func setup(
	lot_size: Vector2,
	target_height: float,
	build_seconds: float,
	label: String = "",
	upgrade_mode: bool = false,
	existing_height: float = 0.0
) -> void:
	_lot_size = Vector2(maxf(lot_size.x, 6.0), maxf(lot_size.y, 6.0))
	_target_height = maxf(target_height, 5.0)
	_existing_height = clampf(existing_height, 0.0, _target_height) if upgrade_mode else 0.0
	is_upgrade = upgrade_mode
	duration = maxf(build_seconds, 2.0)
	zone_label = label
	elapsed = 0.0
	progress = 0.0
	stage = 1
	finished = false
	_anim_time = randf() * TAU

	_build_geometry()
	_apply_progress_visuals()


func restore_elapsed(saved_elapsed: float) -> void:
	elapsed = clampf(saved_elapsed, 0.0, duration)
	progress = clampf(elapsed / duration, 0.0, 1.0)
	if progress >= STAGE_FINISH:
		stage = 3
	elif progress >= STAGE_STRUCTURE:
		stage = 2
	else:
		stage = 1
	finished = progress >= 1.0
	_apply_progress_visuals()


func _make_box(parent: Node, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool = false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	if not cast_sh:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_geometry() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_columns.clear()
	_slabs.clear()

	var concrete_mat := _get_mat("concrete", Color("#8a8f92"), false, 0.94, 0.0)
	var fence_col: Color = Color("#d98b26") if is_upgrade else Color("#2c6294")
	var fence_key: String = "fence_up" if is_upgrade else "fence"
	var fence_mat := _get_mat(fence_key, fence_col, false, 0.85, 0.0)
	var post_mat := _get_mat("post", Color("#564838"), false, 0.92, 0.0)
	var crane_mat := _get_mat("crane", Color("#e5b126"), false, 0.45, 0.35)
	var dark_mat := _get_mat("dark_metal", Color("#2b3138"), false, 0.55, 0.55)
	var scaffold_mat := _get_mat("scaffold", Color("#6c7782"), false, 0.62, 0.45)
	var brick_mat := _get_mat("bricks", Color("#b85d40"), false, 0.95, 0.0)
	var wood_mat := _get_mat("wood", Color("#b08652"), false, 0.92, 0.0)
	var bar_bg_mat := _get_mat("bar_bg", Color("#182028"), true)
	var bar_fill_mat := _get_mat("bar_fill_up" if is_upgrade else "bar_fill", Color("#ffd15c") if is_upgrade else Color("#34d996"), true)

	var pad_margin: float = 0.48 if is_upgrade else 0.12
	var hx: float = _lot_size.x * 0.5 + pad_margin
	var hz: float = _lot_size.y * 0.5 + pad_margin

	# Laje de fundacao (na evolucao fica bem baixa para nao cobrir o predio antigo)
	if not is_upgrade:
		_slab_base = _make_box(self, Vector3(_lot_size.x - 0.6, 0.28, _lot_size.y - 0.6), Vector3(0.0, 0.14, 0.0), concrete_mat, false)

	# Tapumes ao redor do lote
	_fence_root = Node3D.new()
	_fence_root.name = "SiteFence"
	add_child(_fence_root)
	var fw: float = hx * 2.0
	var fd: float = hz * 2.0
	_make_box(_fence_root, Vector3(fw, 1.4, 0.16), Vector3(0.0, 0.70, -hz), fence_mat)
	_make_box(_fence_root, Vector3(fw, 1.4, 0.16), Vector3(0.0, 0.70, hz), fence_mat)
	_make_box(_fence_root, Vector3(0.16, 1.4, fd), Vector3(-hx, 0.70, 0.0), fence_mat)
	_make_box(_fence_root, Vector3(0.16, 1.4, fd), Vector3(hx, 0.70, 0.0), fence_mat)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_make_box(_fence_root, Vector3(0.28, 1.65, 0.28), Vector3(sx * hx, 0.82, sz * hz), post_mat)

	# Pilha de materiais (tijolos + madeira)
	_materials_root = Node3D.new()
	_materials_root.name = "MaterialPiles"
	add_child(_materials_root)
	var mat_pos := Vector3(-hx * 0.58, 0.24, hz * 0.68 if is_upgrade else hz * 0.45)
	_make_box(_materials_root, Vector3(1.5, 0.85, 1.1), mat_pos + Vector3(0.0, 0.42, 0.0), brick_mat)
	_make_box(_materials_root, Vector3(1.8, 0.55, 0.85), mat_pos + Vector3(1.9, 0.28, 0.08), wood_mat)

	# Estrutura subindo (obra nova: nucleo + pilares + lajes; evolucao: andaimes externos + lajes acima)
	_structure_root = Node3D.new()
	_structure_root.name = "Structure"
	add_child(_structure_root)
	var core_w: float = _lot_size.x * (0.86 if is_upgrade else 0.68)
	var core_d: float = _lot_size.y * (0.82 if is_upgrade else 0.68)
	_core_mesh = _make_box(_structure_root, Vector3(core_w, 1.0, core_d), Vector3(0.0, 0.5, 0.0), concrete_mat, not is_upgrade)
	if is_upgrade:
		_core_mesh.visible = false
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var col_mi := _make_box(
				_structure_root,
				Vector3(0.38, 1.0, 0.38),
				Vector3(sx * core_w * 0.52, 0.5, sz * core_d * 0.52),
				scaffold_mat if is_upgrade else dark_mat,
				false
			)
			_columns.append(col_mi)
	for i in range(3):
		var slab := _make_box(
			_structure_root,
			Vector3(core_w + 0.55, 0.28, core_d + 0.55),
			Vector3(0.0, 1.0, 0.0),
			concrete_mat,
			false
		)
		slab.visible = false
		_slabs.append(slab)

	# Guindaste de torre (posicionado na borda do lote)
	_crane_root = Node3D.new()
	_crane_root.name = "TowerCrane"
	var cx: float = hx * (0.86 if is_upgrade else 0.72)
	var cz: float = -hz * (0.76 if is_upgrade else 0.60)
	_crane_root.position = Vector3(cx, 0.0, cz)
	add_child(_crane_root)
	_base_jib_yaw = atan2(-cx, -cz)

	_make_box(_crane_root, Vector3(2.0, 0.45, 2.0), Vector3(0.0, 0.22, 0.0), concrete_mat)
	_crane_mast = _make_box(_crane_root, Vector3(0.82, 1.0, 0.82), Vector3(0.0, 0.5, 0.0), crane_mat, true)

	_crane_pivot = Node3D.new()
	_crane_pivot.name = "JibPivot"
	_crane_root.add_child(_crane_pivot)

	_make_box(_crane_pivot, Vector3(0.60, 0.60, 11.4), Vector3(0.0, 0.30, 2.7), crane_mat)
	_make_box(_crane_pivot, Vector3(1.05, 0.85, 1.55), Vector3(0.0, 0.24, -2.5), dark_mat)
	_make_box(_crane_pivot, Vector3(0.92, 1.05, 1.15), Vector3(0.42, -0.35, 0.72), dark_mat)
	_make_box(_crane_pivot, Vector3(0.42, 1.65, 0.42), Vector3(0.0, 1.12, 0.0), crane_mat)

	_trolley_root = Node3D.new()
	_trolley_root.position = Vector3(0.0, 0.0, 5.2)
	_crane_pivot.add_child(_trolley_root)
	_make_box(_trolley_root, Vector3(0.48, 0.28, 0.68), Vector3(0.0, -0.1, 0.0), dark_mat)

	var cable_cyl := CylinderMesh.new()
	cable_cyl.top_radius = 0.04
	cable_cyl.bottom_radius = 0.04
	cable_cyl.height = 1.0
	cable_cyl.radial_segments = 4
	_cable_mesh = MeshInstance3D.new()
	_cable_mesh.mesh = cable_cyl
	_cable_mesh.material_override = dark_mat
	_cable_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trolley_root.add_child(_cable_mesh)

	_hook_mesh = _make_box(_trolley_root, Vector3(0.54, 0.34, 0.54), Vector3(0.0, -2.0, 0.0), crane_mat)

	# Barra e timer billboard
	_hud_anchor = Node3D.new()
	_hud_anchor.name = "ProgressBillboard"
	_hud_anchor.position = Vector3(0.0, _target_height + 5.8, 0.0)
	add_child(_hud_anchor)
	_make_box(_hud_anchor, Vector3(BAR_WIDTH + 0.24, 0.62, 0.06), Vector3.ZERO, bar_bg_mat)
	_bar_fill = _make_box(_hud_anchor, Vector3(BAR_WIDTH, 0.42, 0.08), Vector3.ZERO, bar_fill_mat)

	_timer_label = Label3D.new()
	_timer_label.position = Vector3(0.0, 0.95, 0.0)
	_timer_label.font_size = 38
	_timer_label.outline_size = 9
	_timer_label.pixel_size = 0.048
	_timer_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_timer_label.no_depth_test = true
	_timer_label.modulate = Color("#f4faf8")
	_timer_label.outline_modulate = Color("#101820")
	_hud_anchor.add_child(_timer_label)


func advance(sim_delta: float) -> void:
	if finished or sim_delta <= 0.0:
		return
	_anim_time += sim_delta
	elapsed = minf(elapsed + sim_delta, duration)
	progress = clampf(elapsed / duration, 0.0, 1.0)

	var new_stage := 1
	if progress >= STAGE_FINISH:
		new_stage = 3
	elif progress >= STAGE_STRUCTURE:
		new_stage = 2
	if new_stage != stage:
		stage = new_stage
		stage_changed.emit(stage)

	_apply_progress_visuals()

	if progress >= 1.0:
		finished = true
		construction_finished.emit()


func get_building_reveal() -> float:
	if progress < STAGE_FINISH:
		return 0.0
	return clampf((progress - STAGE_FINISH) / (1.0 - STAGE_FINISH), 0.0, 1.0)


func _apply_progress_visuals() -> void:
	if _crane_mast == null or _bar_fill == null:
		return

	var struct_h := 0.5
	if stage == 1:
		var t1: float = progress / STAGE_STRUCTURE
		if is_upgrade:
			struct_h = lerpf(_existing_height * 0.65, _existing_height + 0.8, t1)
		else:
			struct_h = lerpf(0.35, 1.6, t1)
		_core_mesh.visible = false
		_materials_root.visible = true
		_crane_root.visible = true
		for slab in _slabs:
			slab.visible = false
	elif stage == 2:
		var t2: float = (progress - STAGE_STRUCTURE) / (STAGE_FINISH - STAGE_STRUCTURE)
		if is_upgrade:
			struct_h = lerpf(_existing_height + 0.8, _target_height * 0.94, t2)
			_core_mesh.visible = false
			for i in range(_slabs.size()):
				var frac_u: float = float(i + 1) / float(_slabs.size())
				_slabs[i].visible = t2 >= (frac_u - 0.16)
				_slabs[i].position.y = lerpf(_existing_height + 0.4, _target_height * 0.90, frac_u)
		else:
			struct_h = lerpf(1.6, _target_height * 0.92, t2)
			_core_mesh.visible = true
			_core_mesh.scale = Vector3(1.0, struct_h, 1.0)
			_core_mesh.position.y = struct_h * 0.5
			for i in range(_slabs.size()):
				var frac: float = float(i + 1) / float(_slabs.size())
				_slabs[i].visible = t2 >= (frac - 0.18)
				_slabs[i].position.y = _target_height * frac * 0.88
		_materials_root.visible = true
		_crane_root.visible = true
	else:
		struct_h = _target_height * 0.92
		_core_mesh.visible = false
		_materials_root.visible = false
		for slab in _slabs:
			slab.visible = false
		_crane_root.visible = progress < 0.94

	for col in _columns:
		col.visible = stage <= 2
		col.scale = Vector3(1.0, struct_h, 1.0)
		col.position.y = struct_h * 0.5

	var mast_h: float = maxf(maxf(_target_height, _existing_height) * 0.72 + 4.8, struct_h + 4.2)
	_crane_mast.scale = Vector3(1.0, mast_h, 1.0)
	_crane_mast.position.y = mast_h * 0.5
	_crane_pivot.position.y = mast_h

	_crane_pivot.rotation.y = _base_jib_yaw + sin(_anim_time * 0.65) * 0.95
	_trolley_root.position.z = 4.8 + sin(_anim_time * 0.42) * 2.1
	var max_cable: float = maxf(mast_h - struct_h - 1.4, 1.2)
	var cable_len: float = clampf(2.0 + (sin(_anim_time * 0.9) * 0.5 + 0.5) * (max_cable - 2.0), 1.0, max_cable)
	_cable_mesh.scale = Vector3(1.0, cable_len, 1.0)
	_cable_mesh.position.y = -cable_len * 0.5 - 0.1
	_hook_mesh.position.y = -cable_len - 0.2

	var p: float = maxf(progress, 0.005)
	_bar_fill.scale = Vector3(p, 1.0, 1.0)
	_bar_fill.position.x = -BAR_WIDTH * 0.5 * (1.0 - p)
	_hud_anchor.position.y = mast_h + 2.6

	var stage_name := ""
	if is_upgrade:
		stage_name = "Preparação" if stage == 1 else ("Reforma" if stage == 2 else "Acabamento")
	else:
		stage_name = "Fundação" if stage == 1 else ("Estrutura" if stage == 2 else "Acabamento")
	var rem_s: int = maxi(0, int(ceilf(duration - elapsed)))
	var prefix: String = (zone_label + " • ") if not zone_label.is_empty() else ""
	_timer_label.text = "%s%s • %d%% • %ds" % [prefix, stage_name, int(roundf(progress * 100.0)), rem_s]


func _process(delta: float) -> void:
	if auto_tick and not finished:
		advance(delta)
	if not is_inside_tree() or _hud_anchor == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_squared_to(_hud_anchor.global_position) > 0.01:
		_hud_anchor.look_at(cam.global_position, Vector3.UP, true)