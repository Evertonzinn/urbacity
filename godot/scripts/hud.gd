extends CanvasLayer
## HUD nativo com alvos grandes de toque, sem plugins e sem fontes remotas.

signal tool_changed(tool: String)
signal zoom_requested(amount: float)
signal rotate_requested(motion: Vector2)

var _status: Label
var _fps: Label
var _help: Label
var _buttons: Dictionary = {}
var _active_tool := "inspect"
var _accumulated := 0.0


func _ready() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var header := PanelContainer.new()
	header.name = "HudHeader"
	header.position = Vector2(16, 14)
	header.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(header)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	header.add_child(layout)

	var title := Label.new()
	title.text = "URBARYS   /   WORLD BUILDER"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#f1f7fa"))
	layout.add_child(title)

	var subheading := Label.new()
	subheading.text = "M05  •  Bairros detalhados • PC / Android"
	subheading.add_theme_font_size_override("font_size", 12)
	subheading.add_theme_color_override("font_color", Color("#98c4d5"))
	layout.add_child(subheading)

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 5)
	layout.add_child(tools)
	_button(tools, "Explorar", "inspect")
	_button(tools, "Construir rua", "road")
	_button(tools, "Construir casa", "house")

	var info_panel := PanelContainer.new()
	info_panel.anchor_top = 1.0
	info_panel.anchor_bottom = 1.0
	info_panel.offset_top = -85
	info_panel.offset_bottom = -15
	info_panel.offset_left = 16
	info_panel.offset_right = 370
	info_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(info_panel)
	var info := VBoxContainer.new()
	info_panel.add_child(info)
	_status = Label.new()
	_status.text = "Cidade inicial carregada"
	_status.add_theme_font_size_override("font_size", 13)
	info.add_child(_status)
	_fps = Label.new()
	_fps.text = "Desempenho: medindo..."
	_fps.add_theme_font_size_override("font_size", 12)
	_fps.add_theme_color_override("font_color", Color("#a7d4c1"))
	info.add_child(_fps)

	var instructions := PanelContainer.new()
	instructions.anchor_left = 1.0
	instructions.anchor_right = 1.0
	instructions.offset_left = -330
	instructions.offset_right = -15
	instructions.offset_top = 14
	instructions.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(instructions)
	_help = Label.new()
	_help.text = "PC: arrastar = mover • botão direito = girar\nRoda = zoom • WASD = mover\nAndroid: 1 dedo = mover • pinça = zoom"
	_help.add_theme_font_size_override("font_size", 12)
	instructions.add_child(_help)

	var actions := VBoxContainer.new()
	actions.anchor_left = 1.0
	actions.anchor_right = 1.0
	actions.anchor_top = 1.0
	actions.anchor_bottom = 1.0
	actions.offset_left = -75
	actions.offset_right = -15
	actions.offset_top = -245
	actions.offset_bottom = -14
	actions.add_theme_constant_override("separation", 6)
	root.add_child(actions)
	_action_button(actions, "+", func() -> void: zoom_requested.emit(-12.0))
	_action_button(actions, "-", func() -> void: zoom_requested.emit(12.0))
	_action_button(actions, "<", func() -> void: rotate_requested.emit(Vector2(65, 0)))
	_action_button(actions, ">", func() -> void: rotate_requested.emit(Vector2(-65, 0)))

	_select("inspect")


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.085, 0.12, 0.91)
	style.border_color = Color(0.25, 0.44, 0.5, 0.74)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(12)
	return style


func _button(container: Node, text: String, key: String) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(104, 38)
	b.pressed.connect(_select.bind(key))
	container.add_child(b)
	_buttons[key] = b


func _action_button(container: Node, text: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(54, 45)
	b.pressed.connect(callback)
	container.add_child(b)


func _select(tool: String) -> void:
	_active_tool = tool
	for key in _buttons.keys():
		var b: Button = _buttons[key]
		b.modulate = Color("#a9efff") if key == tool else Color.WHITE
	tool_changed.emit(tool)


func set_status(message: String) -> void:
	if _status != null:
		_status.text = message


func _process(delta: float) -> void:
	_accumulated += delta
	if _accumulated > 0.6:
		_accumulated = 0.0
		if _fps != null:
			var calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			_fps.text = "FPS: %d  |  Draws: %d  |  Primitivas: %d" % [Engine.get_frames_per_second(), calls, primitives]
