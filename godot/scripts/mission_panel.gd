extends CanvasLayer
## Diário do Prefeito — painel responsivo, focado em objetivos e recompensas.
signal claim_requested(mission_id: String)

const BG := Color("#101a27")
const CARD := Color("#1c3040")
const ACCENT := Color("#62d0aa")
const MUTED := Color("#a7b7c7")
const GOLD := Color("#e9c782")
var _board: Array[Dictionary] = []
var _future: Array[Dictionary] = []
var _launcher: Button
var _modal: Control
var _list: VBoxContainer
var _scroll: ScrollContainer
var _header: Label
var _counter: Label
var _tabs: Dictionary = {}
var _tab := "active"
var _signature := ""

func _style(bg: Color, border: Color = Color("#385467"), r: int = 12) -> StyleBoxFlat:
	var x := StyleBoxFlat.new()
	x.bg_color = bg
	x.border_color = border
	x.set_border_width_all(1)
	x.set_corner_radius_all(r)
	x.content_margin_left = 12.0
	x.content_margin_right = 12.0
	x.content_margin_top = 11.0
	x.content_margin_bottom = 11.0
	return x

func _label(t: String, px: int = 12, color: Color = Color.WHITE) -> Label:
	var x := Label.new()
	x.text = t
	x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	x.add_theme_font_size_override("font_size", px)
	x.add_theme_color_override("font_color", color)
	return x

func _ready() -> void:
	layer = 30
	var root_ui := Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)

	_launcher = Button.new()
	_launcher.text = "Diário [J]"
	_launcher.position = Vector2(18, 96)
	_launcher.custom_minimum_size = Vector2(142, 36)
	_launcher.add_theme_stylebox_override("normal", _style(BG, ACCENT, 9))
	_launcher.add_theme_color_override("font_color", Color("#f0fbf7"))
	_launcher.pressed.connect(toggle_panel)
	root_ui.add_child(_launcher)
	_launcher.visible = get_viewport().get_visible_rect().size.x < 1000.0 or get_viewport().get_visible_rect().size.y < 580.0

	_modal = Control.new()
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.visible = false
	root_ui.add_child(_modal)
	var shadow := ColorRect.new()
	shadow.color = Color(0.01, 0.02, 0.03, 0.83)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(shadow)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(center)
	var panel := PanelContainer.new()
	var size: Vector2 = get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(minf(820.0, maxf(280.0, size.x - 20)),
			minf(625.0, maxf(260.0, size.y - 20)))
	panel.add_theme_stylebox_override("panel", _style(BG, Color("#466479"), 14))
	center.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var heading := HBoxContainer.new()
	layout.add_child(heading)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(titles)
	titles.add_child(_label("URBARYS / PROGRESSÃO", 10, ACCENT))
	_header = _label("Diário do Prefeito", 23)
	titles.add_child(_header)
	_counter = _label("", 11, MUTED)
	titles.add_child(_counter)
	var close := Button.new()
	close.text = "Fechar ×"
	close.pressed.connect(toggle_panel)
	heading.add_child(close)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	layout.add_child(tabs)
	for item in [
		{"id": "active", "title": "Em andamento"},
		{"id": "claimed", "title": "Concluídas"},
		{"id": "future", "title": "Desbloqueios"}
	]:
		var tab_button := Button.new()
		tab_button.text = String(item["title"])
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.pressed.connect(_select_tab.bind(String(item["id"])))
		tabs.add_child(tab_button)
		_tabs[String(item["id"])] = tab_button

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 9)
	_scroll.add_child(_list)
	layout.add_child(_label("Recompensas únicas • progresso salvo localmente • obras só contam após conclusão.", 10, MUTED))
	_refresh_launcher()
	_refresh_tabs()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J or (event.keycode == KEY_ESCAPE and _modal.visible):
			toggle_panel()
			get_viewport().set_input_as_handled()

func toggle_panel() -> void:
	_modal.visible = not _modal.visible
	if _modal.visible:
		_render()

func _select_tab(next: String) -> void:
	if _tab == next:
		return
	_tab = next
	_refresh_tabs()
	_render()
	_scroll.scroll_vertical = 0

func _refresh_tabs() -> void:
	for name in _tabs:
		var button: Button = _tabs[name]
		button.add_theme_stylebox_override("normal",
			_style(Color("#214438") if name == _tab else CARD,
			ACCENT if name == _tab else Color("#40566a"), 8))
		button.add_theme_color_override("font_color",
			Color.WHITE if name == _tab else MUTED)

func update_board(board: Array[Dictionary], future: Array[Dictionary]) -> void:
	_board = board
	_future = future
	_refresh_launcher()
	var signature := JSON.stringify([board, future])
	if signature != _signature:
		_signature = signature
		if _modal != null and _modal.visible:
			_render()

func _refresh_launcher() -> void:
	if _launcher == null:
		return
	var ready := 0
	for mission in _board:
		if String(mission["state"]) == "ready":
			ready += 1
	_launcher.text = "Diário [J]" if ready == 0 else "Diário [J] • %d" % ready

func _clear() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

func _render() -> void:
	if _list == null:
		return
	_clear()
	var done := 0
	for mission in _board:
		if String(mission["state"]) == "claimed":
			done += 1
	_counter.text = "%d de %d missões concluídas  •  %d capítulos" % [done, _board.size(), 4]
	if _tab == "future":
		_render_future()
		return
	var shown := 0
	for mission in _board:
		var state: String = String(mission["state"])
		if (_tab == "claimed" and state != "claimed") or (_tab == "active" and state == "claimed"):
			continue
		shown += 1
		_render_mission(mission)
	if shown == 0:
		_list.add_child(_label("Nenhuma missão nesta categoria.", 14, MUTED))

func _render_mission(mission: Dictionary) -> void:
	var state: String = String(mission["state"])
	var active: bool = state == "ready"
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _style(CARD,
			ACCENT if active else Color("#3a6470") if state == "claimed" else Color("#354858")))
	_list.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	frame.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(texts)
	texts.add_child(_label("CAPÍTULO %d  •  %s" % [int(mission["chapter"]),
			"PRONTA" if active else "CONCLUÍDA" if state == "claimed" else "BLOQUEADA" if state == "locked" else "EM ANDAMENTO"], 10, ACCENT if active else MUTED))
	texts.add_child(_label(String(mission["title"]), 16))
	var reward := int(mission["reward"])
	head.add_child(_label("+R$ %d" % reward, 12, GOLD))
	v.add_child(_label(String(mission["desc"]), 12, MUTED))
	var goals: Array = mission["progress"]
	for goal in goals:
		var value: int = int(goal["current"])
		var target: int = maxi(int(goal["target"]), 1)
		var line := HBoxContainer.new()
		v.add_child(line)
		var caption := _label(String(goal["label"]), 11, MUTED)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(caption)
		line.add_child(_label("%d / %d" % [mini(value, target), target], 11))
		var progress := ProgressBar.new()
		progress.custom_minimum_size.y = 8
		progress.max_value = target
		progress.value = mini(value, target)
		progress.show_percentage = false
		v.add_child(progress)
	if active:
		var claim := Button.new()
		claim.text = "Resgatar recompensa  •  R$ %d" % reward
		claim.custom_minimum_size.y = 38
		claim.pressed.connect(_claim.bind(String(mission["id"])))
		v.add_child(claim)
	elif state == "locked":
		v.add_child(_label("Conclua os objetivos anteriores para desbloquear.", 10, GOLD))

func _render_future() -> void:
	for future in _future:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", _style(CARD, Color("#7a6547")))
		_list.add_child(panel)
		var v := VBoxContainer.new()
		panel.add_child(v)
		v.add_child(_label(("DISPONÍVEL  •  " if bool(future["implemented"]) else "EM DESENVOLVIMENTO  •  ") + String(future["title"]), 15, GOLD))
		v.add_child(_label(String(future["detail"]), 12, MUTED))
		v.add_child(_label("Requisitos atendidos" if bool(future["requirements_met"]) else "Requisitos pendentes", 11, ACCENT if bool(future["requirements_met"]) else MUTED))
	_list.add_child(_label("O aeroporto regional está em Vias. Avenidas, metrô e aeroporto internacional continuam planejados.", 11, MUTED))

func _claim(mission_id: String) -> void:
	claim_requested.emit(mission_id)
