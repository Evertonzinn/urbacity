extends CanvasLayer
## Notificacoes de cidade isoladas do controlador principal.
const TOAST_HOLD_SECONDS := 4.4
var _toast_panel: PanelContainer
var _toast_title: Label
var _toast_sub: Label
var _toast_age := 99.0

func _ready() -> void:
	name = "ToastLayer"
	layer = 20
	_create_toast_ui()

func _process(delta: float) -> void:
	_update_toast(delta)

func show_message(title: String, subtitle: String, accent: Color = Color("#56f0a5")) -> void:
	_show_toast(title, subtitle, accent)

func _create_toast_ui() -> void:
	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_TOP_WIDE)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 66.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.13, 0.17, 0.94)
	style.border_color = Color(0.24, 0.88, 0.62, 0.95)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_toast_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_toast_panel)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	_toast_panel.add_child(box)

	_toast_title = Label.new()
	_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_title.add_theme_font_size_override("font_size", 14)
	_toast_title.add_theme_color_override("font_color", Color("#56f0a5"))
	box.add_child(_toast_title)

	_toast_sub = Label.new()
	_toast_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_sub.add_theme_font_size_override("font_size", 15)
	_toast_sub.add_theme_color_override("font_color", Color("#f2f7f5"))
	box.add_child(_toast_sub)


func _show_toast(title: String, subtitle: String, accent: Color = Color("#56f0a5")) -> void:
	if _toast_panel == null:
		return
	_toast_title.text = title
	_toast_title.add_theme_color_override("font_color", accent)
	_toast_sub.text = subtitle
	var style: StyleBoxFlat = _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = Color(accent.r, accent.g, accent.b, 0.95)
	_toast_age = 0.0
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0


func _update_toast(delta: float) -> void:
	if _toast_panel == null or not _toast_panel.visible:
		return
	_toast_age += delta
	if _toast_age < 0.22:
		_toast_panel.modulate.a = _toast_age / 0.22
	elif _toast_age < TOAST_HOLD_SECONDS - 0.65:
		_toast_panel.modulate.a = 1.0
	elif _toast_age < TOAST_HOLD_SECONDS:
		_toast_panel.modulate.a = clampf((TOAST_HOLD_SECONDS - _toast_age) / 0.65, 0.0, 1.0)
	else:
		_toast_panel.visible = false


