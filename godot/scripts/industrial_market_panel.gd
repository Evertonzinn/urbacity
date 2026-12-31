extends CanvasLayer
## Mercado local de madeira, concreto e aço. Resgate tratado pela simulação.
signal trade_requested(kind: String, amount: int)
var _dialog: Control
var _list: VBoxContainer
var _board: Array[Dictionary] = []
var _signature := ""

func _label(t: String, size: int = 12) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("#e4eef2"))
	return l

func _ready() -> void:
	layer = 32
	var root_ui := Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)
	var button := Button.new()
	button.text = "Mercado [I]"
	button.position = Vector2(18, 184)
	button.custom_minimum_size = Vector2(142, 35)
	button.pressed.connect(toggle)
	root_ui.add_child(button)
	button.visible = get_viewport().get_visible_rect().size.x < 1000.0 or get_viewport().get_visible_rect().size.y < 580.0
	_dialog = Control.new()
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog.visible = false
	root_ui.add_child(_dialog)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var panel := PanelContainer.new()
	var size := get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(minf(710.0, maxf(290.0, size.x - 20)),
			minf(465.0, maxf(260.0, size.y - 20)))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("INDÚSTRIA E COMÉRCIO", 19)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "Fechar"
	close.pressed.connect(toggle)
	head.add_child(close)
	col.add_child(_label("A fábrica produz madeira (Nv1), concreto (Nv2) e aço (Nv3). Os materiais são utilizados em obras e evoluções.", 11))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I or (event.keycode == KEY_ESCAPE and _dialog.visible):
			toggle()
			get_viewport().set_input_as_handled()

func toggle() -> void:
	_dialog.visible = not _dialog.visible
	if _dialog.visible:
		_render()

func update_market(board: Array[Dictionary]) -> void:
	_board = board
	var updated := JSON.stringify(board)
	if updated != _signature:
		_signature = updated
		if _dialog != null and _dialog.visible:
			_render()

func _render() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for item in _board:
		var card := PanelContainer.new()
		_list.add_child(card)
		var content := HBoxContainer.new()
		content.add_theme_constant_override("separation", 12)
		card.add_child(content)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(details)
		details.add_child(_label("%s • %d em estoque (+%d/mês)" % [
			String(item["title"]), int(item["stock"]), int(item["production"])], 14))
		details.add_child(_label("Compra R$ %d / un. • Venda R$ %d / un." % [
			int(item["buy"]), int(item["sell"])], 11))
		var buy := Button.new()
		buy.text = "Comprar 5"
		buy.pressed.connect(_trade.bind(String(item["id"]), 5))
		content.add_child(buy)
		var sell := Button.new()
		sell.text = "Vender 5"
		sell.pressed.connect(_trade.bind(String(item["id"]), -5))
		content.add_child(sell)

func _trade(kind: String, amount: int) -> void:
	trade_requested.emit(kind, amount)
