extends CanvasLayer
## Painel de missões PC/Android. Não concede recompensas: emite intenção.
signal claim_requested(mission_id: String)

var _board: Array[Dictionary] = []
var _future: Array[Dictionary] = []
var _launcher: Button
var _modal: Control
var _list: VBoxContainer
var _future_label: Label
var _header_label: Label


func _style(bg: Color, border: Color, radius: int = 9) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style


func _label(value: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = value
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


func _ready() -> void:
	layer = 30
	var root_control := Control.new()
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	_launcher = Button.new()
	_launcher.text = "Missões [J]"
	_launcher.position = Vector2(18.0, 96.0)
	_launcher.custom_minimum_size = Vector2(132.0, 34.0)
	_launcher.add_theme_stylebox_override("normal", _style(Color("#10222c"), Color("#428f91")))
	_launcher.add_theme_stylebox_override("hover", _style(Color("#1b3641"), Color("#75b7b1")))
	_launcher.add_theme_color_override("font_color", Color("#edf8ef"))
	_launcher.add_theme_font_size_override("font_size", 12)
	_launcher.pressed.connect(toggle_panel)
	root_control.add_child(_launcher)

	_modal = Control.new()
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.visible = false
	root_control.add_child(_modal)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.015, 0.025, 0.04, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(backdrop)

	var centered := CenterContainer.new()
	centered.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centered.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(centered)

	var panel := PanelContainer.new()
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(minf(640.0, maxf(260.0, viewport_size.x - 24.0)),
		minf(520.0, maxf(250.0, viewport_size.y - 24.0)))
	panel.add_theme_stylebox_override("panel", _style(Color("#14212c"), Color("#4c7782"), 12))
	centered.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	panel.add_child(layout)

	var heading := HBoxContainer.new()
	layout.add_child(heading)
	_header_label = _label("MISSÕES DA CIDADE", 17, Color("#f0f6f5"))
	_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_header_label)
	var close := Button.new()
	close.text = "Fechar [Esc]"
	close.pressed.connect(toggle_panel)
	heading.add_child(close)

	layout.add_child(_label("Objetivos concluídos liberam recompensas únicas. Só prédios operacionais contam.", 11, Color("#a4bfc7")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_list)
	var separator := HSeparator.new()
	layout.add_child(separator)
	layout.add_child(_label("INFRAESTRUTURA FUTURA — PRÉ-REQUISITOS", 11, Color("#e7c18c")))
	_future_label = _label("", 11, Color("#b5cbd0"))
	layout.add_child(_future_label)
	_refresh_launcher()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J or (event.keycode == KEY_ESCAPE and _modal.visible):
			toggle_panel()
			get_viewport().set_input_as_handled()


func toggle_panel() -> void:
	_modal.visible = not _modal.visible
	if _modal.visible:
		_render_board()


func update_board(board: Array[Dictionary], future: Array[Dictionary]) -> void:
	_board = board
	_future = future
	_refresh_launcher()
	if _modal != null and _modal.visible:
		_render_board()


func _refresh_launcher() -> void:
	if _launcher == null:
		return
	var ready := 0
	for mission in _board:
		if String(mission["state"]) == "ready":
			ready += 1
	_launcher.text = "Missões [J]" if ready == 0 else "Missões [J] • %d" % ready


func _render_board() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var claimed_count := 0
	for mission in _board:
		if String(mission["state"]) == "claimed":
			claimed_count += 1
	_header_label.text = "MISSÕES DA CIDADE • %d/%d" % [claimed_count, _board.size()]
	for mission in _board:
		_add_mission_row(mission)
	var future_text := ""
	for feature in _future:
		var met: bool = bool(feature["requirements_met"])
		var state := "requisitos atendidos; em desenvolvimento" if met else "requisitos pendentes"
		future_text += "%s: %s\n%s\n" % [String(feature["title"]), state, String(feature["detail"])]
	_future_label.text = future_text.strip_edges()


func _add_mission_row(mission: Dictionary) -> void:
	var state: String = String(mission["state"])
	var edge: Color = Color("#487169") if state == "claimed" else Color("#579b75") if state == "ready" else Color("#46596a")
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color("#1c2a35"), edge, 7))
	_list.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	panel.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)
	var tag: String = "RESGATADA" if state == "claimed" else "PRONTA" if state == "ready" else "BLOQUEADA" if state == "locked" else "EM ANDAMENTO"
	left.add_child(_label("CAPÍTULO %d  •  %s  •  %s" % [int(mission["chapter"]), String(mission["title"]), tag],
		12, Color("#8be6b2") if state == "ready" else Color("#d6e3e5")))
	left.add_child(_label(String(mission["desc"]), 10, Color("#b5c6c9")))
	var summary: String = ""
	var goals: Array = mission["progress"]
	for goal in goals:
		if not summary.is_empty():
			summary += "  |  "
		summary += "%s %d/%d" % [String(goal["label"]), int(goal["current"]), int(goal["target"])]
	if state == "locked":
		summary = "Complete as missões anteriores.  " + summary
	left.add_child(_label(summary, 10, Color("#89b7c5")))
	var reward_k: int = int(mission["reward"]) / 1000
	if state == "ready":
		var claim_btn := Button.new()
		claim_btn.text = "Resgatar\nR$ %d mil" % reward_k
		claim_btn.custom_minimum_size = Vector2(110.0, 52.0)
		claim_btn.pressed.connect(_claim.bind(String(mission["id"])))
		row.add_child(claim_btn)
	else:
		var reward_lbl := _label("R$ %d mil" % reward_k, 10, Color("#b6a77f"))
		row.add_child(reward_lbl)


func _claim(mission_id: String) -> void:
	claim_requested.emit(mission_id)
