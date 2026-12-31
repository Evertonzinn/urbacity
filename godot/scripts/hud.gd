extends CanvasLayer
## HUD completo estilo Cities: Skylines, leve e responsivo (PC / Android).

signal tool_changed(tool: String)
signal zoom_requested(amount: float)
signal rotate_requested(motion: Vector2)
signal time_requested()
signal quality_requested()
signal xray_requested()
signal speed_requested(speed: int)
signal save_requested()
signal load_requested()
signal upgrade_requested(lot_index: int)
signal demolish_requested(lot_index: int)

var _status: Label
var _fps: Label
var _pop_lbl: Label
var _funds_lbl: Label
var _util_lbl: Label
var _date_lbl: Label
var _r_bar: ProgressBar
var _c_bar: ProgressBar
var _i_bar: ProgressBar
var _time_btn: Button
var _qual_btn: Button
var _xray_btn: Button
var _speed_btns: Array[Button] = []
var _buttons: Dictionary = {}

var _inspector_panel: PanelContainer
var _insp_title: Label
var _insp_body: Label
var _insp_lot_idx := -1
var _accumulated := 0.0


func _ready() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var header := PanelContainer.new()
	header.name = "HudHeader"
	header.position = Vector2(14, 12)
	header.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(header)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	header.add_child(layout)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	layout.add_child(top_row)

	var title := Label.new()
	title.text = "URBARYS"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#f3f8fc"))
	top_row.add_child(title)

	_pop_lbl = _metric_lbl(top_row, "Pop: 0", Color("#d7ecf5"))
	_funds_lbl = _metric_lbl(top_row, "R$ 0", Color("#8ad4b8"))
	_util_lbl = _metric_lbl(top_row, "MW 0/0  •  H2O 0/0  •  80%", Color("#ffd27a"))
	_date_lbl = _metric_lbl(top_row, "01/2026", Color("#a9c0d1"))

	var rci := HBoxContainer.new()
	rci.add_theme_constant_override("separation", 8)
	top_row.add_child(rci)
	_r_bar = _rci_bar(rci, "R", Color("#4cd964"))
	_c_bar = _rci_bar(rci, "C", Color("#3ba8ff"))
	_i_bar = _rci_bar(rci, "I", Color("#f5a623"))

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 5)
	layout.add_child(tools)
	_button(tools, "Explorar [1]", "inspect")
	_button(tools, "Rua [2]", "road")
	_button(tools, "Res. [3]", "residential")
	_button(tools, "Com. [4]", "commercial")
	_button(tools, "Infra [5]", "industrial")
	_button(tools, "Demolir [6]", "bulldoze")

	var sys_row := HBoxContainer.new()
	sys_row.add_theme_constant_override("separation", 5)
	layout.add_child(sys_row)
	_xray_btn = _chip_button(sys_row, "Subsolo [U]", xray_requested.emit)
	_time_btn = _chip_button(sys_row, "Tarde [T]", time_requested.emit)
	_qual_btn = _chip_button(sys_row, "GT730 [F3]", quality_requested.emit)
	_chip_button(sys_row, "Salvar [F5]", save_requested.emit)
	_chip_button(sys_row, "Abrir [F9]", load_requested.emit)
	for s_pair in [["||", 0], ["1x", 1], ["2x", 2], ["3x", 3]]:
		var sb := _small_button(sys_row, String(s_pair[0]), _on_speed_btn.bind(int(s_pair[1])))
		_speed_btns.append(sb)

	var info_panel := PanelContainer.new()
	info_panel.anchor_top = 1.0
	info_panel.anchor_bottom = 1.0
	info_panel.offset_top = -76
	info_panel.offset_bottom = -14
	info_panel.offset_left = 14
	info_panel.offset_right = 490
	info_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(info_panel)

	var info := VBoxContainer.new()
	info_panel.add_child(info)
	_status = Label.new()
	_status.text = "Cidade inicial carregada"
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color("#eaf4fa"))
	info.add_child(_status)

	_fps = Label.new()
	_fps.text = "FPS: --"
	_fps.add_theme_font_size_override("font_size", 12)
	_fps.add_theme_color_override("font_color", Color("#9ec8d8"))
	info.add_child(_fps)

	_inspector_panel = PanelContainer.new()
	_inspector_panel.anchor_left = 1.0
	_inspector_panel.anchor_right = 1.0
	_inspector_panel.offset_left = -265
	_inspector_panel.offset_right = -14
	_inspector_panel.offset_top = 12
	_inspector_panel.visible = false
	_inspector_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_inspector_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	_inspector_panel.add_child(iv)
	_insp_title = Label.new()
	_insp_title.add_theme_font_size_override("font_size", 15)
	_insp_title.add_theme_color_override("font_color", Color("#f2f9fc"))
	iv.add_child(_insp_title)
	_insp_body = Label.new()
	_insp_body.add_theme_font_size_override("font_size", 12)
	_insp_body.add_theme_color_override("font_color", Color("#b8d0dd"))
	iv.add_child(_insp_body)
	var ib_row := HBoxContainer.new()
	ib_row.add_theme_constant_override("separation", 6)
	iv.add_child(ib_row)
	_chip_button(ib_row, "Evoluir", _on_insp_upgrade)
	_chip_button(ib_row, "Demolir", _on_insp_demolish)
	_small_button(ib_row, "X", hide_inspector)

	var actions := VBoxContainer.new()
	actions.anchor_left = 1.0
	actions.anchor_right = 1.0
	actions.anchor_top = 1.0
	actions.anchor_bottom = 1.0
	actions.offset_left = -66
	actions.offset_right = -14
	actions.offset_top = -220
	actions.offset_bottom = -14
	actions.add_theme_constant_override("separation", 6)
	root.add_child(actions)
	_action_button(actions, "+", func() -> void: zoom_requested.emit(-14.0))
	_action_button(actions, "-", func() -> void: zoom_requested.emit(14.0))
	_action_button(actions, "<", func() -> void: rotate_requested.emit(Vector2(65, 0)))
	_action_button(actions, ">", func() -> void: rotate_requested.emit(Vector2(-65, 0)))

	_select("inspect")


func _on_speed_btn(spd_val: int) -> void:
	speed_requested.emit(spd_val)


func _on_insp_upgrade() -> void:
	if _insp_lot_idx >= 0:
		upgrade_requested.emit(_insp_lot_idx)


func _on_insp_demolish() -> void:
	if _insp_lot_idx >= 0:
		demolish_requested.emit(_insp_lot_idx)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.085, 0.125, 0.87)
	style.border_color = Color(0.28, 0.49, 0.58, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(10)
	return style


func _metric_lbl(parent: Node, text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _rci_bar(parent: Node, tag: String, col: Color) -> ProgressBar:
	var l := Label.new()
	l.text = tag
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 50.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(34, 12)
	bar.modulate = col
	parent.add_child(bar)
	return bar


func _button(container: Node, text: String, key: String) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(88, 32)
	b.pressed.connect(_select.bind(key))
	container.add_child(b)
	_buttons[key] = b


func _chip_button(container: Node, text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(84, 30)
	b.pressed.connect(callback)
	container.add_child(b)
	return b


func _small_button(container: Node, text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(34, 30)
	b.pressed.connect(callback)
	container.add_child(b)
	return b


func _action_button(container: Node, text: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(48, 42)
	b.pressed.connect(callback)
	container.add_child(b)


func select_tool(tool: String) -> void:
	_select(tool)


func _select(tool: String) -> void:
	for key in _buttons.keys():
		var b: Button = _buttons[key]
		b.modulate = Color("#7ce8ff") if key == tool else Color(0.88, 0.92, 0.95)
	tool_changed.emit(tool)


func set_status(message: String) -> void:
	if _status != null:
		_status.text = message


func update_simulation(snap: Dictionary, time_label: String, high_quality: bool, xray: bool) -> void:
	if _pop_lbl != null:
		_pop_lbl.text = "Pop: %d  |  Emp: %d" % [int(snap["population"]), int(snap["jobs"])]
	if _funds_lbl != null:
		var net: int = int(snap["net"])
		var sign_s: String = "+" if net >= 0 else ""
		_funds_lbl.text = "R$ %d mil (%s%d)" % [int(int(snap["funds"]) / 1000), sign_s, net]
		_funds_lbl.add_theme_color_override("font_color", Color("#8ad4b8") if net >= 0 else Color("#ff8a7a"))
	if _util_lbl != null:
		_util_lbl.text = "MW %d/%d  •  H2O %d/%d  •  %d%%" % [
			int(snap["power_demand"]), int(snap["power_supply"]),
			int(snap["water_demand"]), int(snap["water_supply"]),
			int(snap["happiness"])
		]
	if _date_lbl != null:
		_date_lbl.text = "%02d/%d" % [int(snap["month"]), int(snap["year"])]
	if _r_bar != null:
		_r_bar.value = float(snap["demand_r"]) * 100.0
		_c_bar.value = float(snap["demand_c"]) * 100.0
		_i_bar.value = float(snap["demand_i"]) * 100.0
	if _time_btn != null:
		_time_btn.text = "%s [T]" % time_label
	if _qual_btn != null:
		_qual_btn.text = "%s [F3]" % ("Alta" if high_quality else "GT730")
	if _xray_btn != null:
		_xray_btn.modulate = Color("#6be4ff") if xray else Color.WHITE
	var spd: int = int(snap["speed"])
	for i in range(_speed_btns.size()):
		_speed_btns[i].modulate = Color("#8ef0a8") if i == spd else Color(0.85, 0.89, 0.92)


func show_inspector(lot_idx: int, title: String, details: String) -> void:
	_insp_lot_idx = lot_idx
	_insp_title.text = title
	_insp_body.text = details
	_inspector_panel.visible = true


func hide_inspector() -> void:
	_insp_lot_idx = -1
	if _inspector_panel != null:
		_inspector_panel.visible = false


func _process(delta: float) -> void:
	_accumulated += delta
	if _accumulated > 0.6:
		_accumulated = 0.0
		if _fps != null:
			var calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			_fps.text = "FPS: %d  |  Draws: %d  |  Primitivas: %d" % [Engine.get_frames_per_second(), calls, primitives]