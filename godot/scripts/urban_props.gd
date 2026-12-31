extends Node3D
## Mobiliário urbano PBR do Quaternius em MultiMesh:
## bueiros (Prop_ManholeCover), drenos (Prop_Drain), floreiras e balizadores.

const BASE := "res://assets/quaternius/downtown/Exports/glTF (Godot)/"
const FILES := {
	"planter": "Prop_Planter_Single.gltf",
	"bollard": "Prop_Bollard.gltf",
	"manhole": "Prop_ManholeCover.gltf",
	"drain": "Prop_Drain.gltf",
}

var terrain
var roads
var prop_count := 0
var imported_prop_count := 0
var _templates: Dictionary = {}


func _ready() -> void:
	for key in FILES.keys():
		var path: String = BASE + String(FILES[key])
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is PackedScene:
				var tpl: Dictionary = _extract_template(res as PackedScene)
				if not tpl.is_empty():
					_templates[key] = tpl
	rebuild()


func _collect(node: Node, xf: Transform3D, out: Array[Dictionary]) -> void:
	var cur: Transform3D = xf
	if node is Node3D:
		cur = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append({"mesh": (node as MeshInstance3D).mesh, "xf": cur})
	for child in node.get_children():
		_collect(child, cur, out)


func _extract_template(scene: PackedScene) -> Dictionary:
	var root: Node = scene.instantiate()
	if not (root is Node3D):
		root.free()
		return {}
	var parts: Array[Dictionary] = []
	_collect(root, Transform3D.IDENTITY, parts)
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for p in parts:
		var m: Mesh = p["mesh"]
		var xf: Transform3D = p["xf"]
		var b: AABB = m.get_aabb()
		for i in range(8):
			var c: Vector3 = xf * (b.position + Vector3(b.size.x * float(i & 1), b.size.y * float((i >> 1) & 1), b.size.z * float((i >> 2) & 1)))
			min_v = min_v.min(c)
			max_v = max_v.max(c)
	root.free()
	if parts.is_empty():
		return {}
	return {"parts": parts, "min": min_v, "max": max_v, "size": max_v - min_v}


func _normalize_xf(tpl: Dictionary, target_width: float, world_pos: Vector3, yaw: float) -> Transform3D:
	var sz: Vector3 = tpl["size"]
	var min_v: Vector3 = tpl["min"]
	var max_v: Vector3 = tpl["max"]
	var fp: float = maxf(sz.x, sz.z)
	if fp < 0.0001:
		fp = 1.0
	var s: float = target_width / fp
	var pivot_fix := Vector3(-(min_v.x + max_v.x) * 0.5 * s, -min_v.y * s, -(min_v.z + max_v.z) * 0.5 * s)
	var basis := Basis(Vector3.UP, yaw)
	return Transform3D(basis.scaled(Vector3.ONE * s), world_pos + basis * pivot_fix)


func _emit_prop_batch(label: String, key: String, xfs: Array[Transform3D]) -> void:
	if xfs.is_empty() or not _templates.has(key):
		return
	var tpl: Dictionary = _templates[key]
	var parts: Array[Dictionary] = tpl["parts"]
	for p_i in range(parts.size()):
		var part: Dictionary = parts[p_i]
		var mesh: Mesh = part["mesh"]
		var local_xf: Transform3D = part["xf"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i] * local_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [label, p_i]
		mmi.multimesh = mm
		add_child(mmi)


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	prop_count = 0
	imported_prop_count = 0
	if roads == null or terrain == null:
		return

	var planters: Array[Transform3D] = []
	var bollards: Array[Transform3D] = []
	var manholes: Array[Transform3D] = []
	var drains: Array[Transform3D] = []

	for junction in roads.get_junctions():
		var pt: Vector2 = junction["point"]
		var g: float = float(junction["grade"])
		if _templates.has("manhole"):
			manholes.append(_normalize_xf(_templates["manhole"], 0.92, Vector3(pt.x, g + 0.125, pt.y), 0.0))
			imported_prop_count += 1
			prop_count += 1
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var loc := Vector3(pt.x + sx * 7.3, 0.0, pt.y + sz * 7.3)
				loc.y = terrain.mesh_height_at(loc.x, loc.z) + 0.22
				if sx == sz and _templates.has("planter"):
					planters.append(_normalize_xf(_templates["planter"], 1.65, loc, 0.0))
					imported_prop_count += 1
				elif _templates.has("bollard"):
					bollards.append(_normalize_xf(_templates["bollard"], 0.58, loc, 0.0))
					imported_prop_count += 1
				prop_count += 1

	for p in roads.get_profiles():
		var a: Vector3 = p["from"]
		var b: Vector3 = p["to"]
		var seg := Vector2(b.x - a.x, b.z - a.z)
		var length: float = seg.length()
		if length < 14.0:
			continue
		var fwd := Vector3(seg.x / length, 0.0, seg.y / length)
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var yaw: float = atan2(fwd.x, fwd.z)
		var dist := 12.0
		var idx := 0
		while dist < length - 12.0:
			var t: float = dist / length
			var y: float = lerpf(float(p["y0"]), float(p["y1"]), t)
			var mid: Vector3 = a.lerp(b, t)
			if _templates.has("manhole"):
				var lane_off: float = 1.9 if idx % 2 == 0 else -1.9
				manholes.append(_normalize_xf(_templates["manhole"], 0.88, Vector3(mid.x, y + 0.106, mid.z) + right * lane_off, yaw))
				imported_prop_count += 1
				prop_count += 1
			if _templates.has("drain"):
				for s_dir_raw in [-1.0, 1.0]:
					var s_dir: float = float(s_dir_raw)
					var d_pos: Vector3 = Vector3(mid.x, y + 0.095, mid.z) + right * (s_dir * 4.02)
					drains.append(_normalize_xf(_templates["drain"], 0.72, d_pos, yaw + (0.0 if s_dir > 0.0 else PI)))
					imported_prop_count += 1
					prop_count += 1
			dist += 24.0
			idx += 1

	_emit_prop_batch("Planters", "planter", planters)
	_emit_prop_batch("Bollards", "bollard", bollards)
	_emit_prop_batch("Manholes", "manhole", manholes)
	_emit_prop_batch("Drains", "drain", drains)