extends CanvasLayer
## Gabinete do Prefeito: escolhas de políticas sem lógica financeira na UI.
signal decision_requested(decision_id: String, option_id: String)

var _board: Array[Dictionary] = []
var _panel: Control
var _rows: VBoxContainer
var _signature := ""

func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _label(text_value: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text_value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _ready() -> void:
	layer = 31
	var root_ui := Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)
	var opener := Button.new()
	opener.text = "Governo [G]"
	opener.position = Vector2(18, 140)
	opener.custom_minimum_size = Vector2(142, 35)
	opener.add_theme_stylebox_override("normal", _style(Color("#14242c"), Color("#bf995b")))
	opener.pressed.connect(toggle)
	root_ui.add_child(opener)
	opener.visible = get_viewport().get_visible_rect().size.x < 1000.0 or get_viewport().get_visible_rect().size.y < 580.0
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	root_ui.add_child(_panel)
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.02, 0.03, 0.82)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dark)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var main := PanelContainer.new()
	var screen := get_viewport().get_visible_rect().size
	main.custom_minimum_size = Vector2(minf(770.0, maxf(280.0, screen.x - 20)),
			minf(590.0, maxf(260.0, screen.y - 20)))
	main.add_theme_stylebox_override("panel", _style(Color("#111d29"), Color("#8e7651")))
	center.add_child(main)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	main.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("GABINETE DO PREFEITO", 21, Color("#efd7a1"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "Fechar"
	close.pressed.connect(toggle)
	head.add_child(close)
	col.add_child(_label("Cada política tem um custo inicial e consequências permanentes. A decisão é única.", 11, Color("#a9b9c4")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_G or (event.keycode == KEY_ESCAPE and _panel.visible):
			toggle()
			get_viewport().set_input_as_handled()

func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_render()

func update_board(board: Array[Dictionary]) -> void:
	_board = board
	var next := JSON.stringify(board)
	if next != _signature:
		_signature = next
		if _panel != null and _panel.visible:
			_render()

func _render() -> void:
	if _rows == null:
		return
	for item in _rows.get_children():
		_rows.remove_child(item)
		item.queue_free()
	for decision in _board:
		var container := PanelContainer.new()
		container.add_theme_stylebox_override("panel", _style(Color("#1e3040"), Color("#455e6b")))
		_rows.add_child(container)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		container.add_child(inner)
		inner.add_child(_label(String(decision["title"]) + "  •  Nível " + str(decision["level"]), 15, Color("#f0eadb")))
		inner.add_child(_label(String(decision["description"]), 11, Color("#abbdc8")))
		var chosen: String = String(decision["choice"])
		if not chosen.is_empty():
			for option in decision["options"]:
				if String(option["id"]) == chosen:
					inner.add_child(_label("DEFINIDO: " + String(option["title"]), 12, Color("#76dfaa")))
			continue
		if not bool(decision["unlocked"]):
			inner.add_child(_label("Bloqueado até o nível urbano " + str(decision["level"]), 11, Color("#e6be7a")))
			continue
		for option in decision["options"]:
			var item := HBoxContainer.new()
			item.add_theme_constant_override("separation", 10)
			inner.add_child(item)
			var desc := _label("%s  •  R$ %d\nReceita %+d%%  •  Manutenção %+d/mês  •  Felicidade %+d" % [
				String(option["title"]), int(option["cost"]), int(option["income_pct"]),
				int(option["upkeep"]), int(option["happiness"])
			], 11, Color("#c5d8df"))
			desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			item.add_child(desc)
			var btn := Button.new()
			btn.text = "Decidir"
			btn.custom_minimum_size = Vector2(78, 34)
			btn.pressed.connect(_choose.bind(String(decision["id"]), String(option["id"])))
			item.add_child(btn)

func _choose(decision_id: String, option_id: String) -> void:
	decision_requested.emit(decision_id, option_id)
