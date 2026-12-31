extends Node3D
## Textos flutuantes 3D leves (-R$ 10 mil, Concluido!, Nivel 2!, Nova Area!).

var _items: Array[Dictionary] = []


func spawn(world_pos: Vector3, text: String, color: Color, rise: float = 4.5, duration: float = 1.45) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 42
	lbl.outline_size = 10
	lbl.pixel_size = 0.052
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = color
	lbl.outline_modulate = Color(0.06, 0.09, 0.12, 0.95)
	lbl.position = world_pos
	lbl.scale = Vector3.ONE * 0.72
	add_child(lbl)

	_items.append({
		"node": lbl,
		"start_y": world_pos.y,
		"rise": rise,
		"age": 0.0,
		"dur": maxf(duration, 0.4),
		"base_color": color,
	})


func clear_all() -> void:
	for item in _items:
		var lbl: Node = item.get("node", null) as Node
		if lbl != null and is_instance_valid(lbl):
			lbl.queue_free()
	_items.clear()


func _process(delta: float) -> void:
	var i: int = _items.size() - 1
	while i >= 0:
		var item: Dictionary = _items[i]
		var lbl: Label3D = item["node"] as Label3D
		if lbl == null or not is_instance_valid(lbl):
			_items.remove_at(i)
			i -= 1
			continue
		var age: float = float(item["age"]) + delta
		var dur: float = float(item["dur"])
		item["age"] = age
		var t: float = clampf(age / dur, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 2.0)
		lbl.position.y = float(item["start_y"]) + float(item["rise"]) * eased

		var s := 1.0
		if t < 0.14:
			s = lerpf(0.72, 1.10, t / 0.14)
		elif t < 0.28:
			s = lerpf(1.10, 1.0, (t - 0.14) / 0.14)
		lbl.scale = Vector3.ONE * s

		var alpha: float = 1.0 if t < 0.55 else clampf(1.0 - (t - 0.55) / 0.45, 0.0, 1.0)
		var col: Color = item["base_color"]
		lbl.modulate = Color(col.r, col.g, col.b, alpha)
		lbl.outline_modulate = Color(0.06, 0.09, 0.12, alpha * 0.95)

		if t >= 1.0:
			lbl.queue_free()
			_items.remove_at(i)
		i -= 1