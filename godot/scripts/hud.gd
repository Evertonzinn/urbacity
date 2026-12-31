extends CanvasLayer
## HUD estilo Cities: Skylines para PC: barra superior fina, dock inferior centralizada,
## submenus flutuantes (Vias, Zonas e Camadas), barras R/C/I verticais e tema dark glass.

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

const COL_PANEL_BG := Color(0.055, 0.082, 0.118, 0.88)
const COL_SUBMENU_BG := Color(0.062, 0.094, 0.135, 0.94)
const COL_BORDER := Color(0.36, 0.52, 0.66, 0.34)
const COL_BTN_BG := Color(0.11, 0.16, 0.22, 0.82)
const COL_BTN_HOVER := Color(0.16, 0.24, 0.32, 0.96)
const COL_BTN_BORDER := Color(0.38, 0.54, 0.68, 0.28)
const COL_ACTIVE_BG := Color(0.10, 0.30, 0.32, 0.96)
const COL_ACTIVE_BORDER := Color(0.22, 0.84, 0.64, 0.92)
const COL_DANGER_BG := Color(0.38, 0.12, 0.13, 0.96)
const COL_DANGER_BORDER := Color(0.95, 0.36, 0.34, 0.94)
const COL_TEXT := Color("#eef6fb")
const COL_MUTED := Color("#9ab4c6")
const COL_GOOD := Color("#5ae6a2")
const COL_WARN := Color("#ffd27a")
const COL_BAD := Color("#ff7b72")

const TOOL_CATEGORY := {
	"road": "roads",
	"residential": "zones",
	"commercial": "zones",
	"industrial": "zones",
}

const MENU_TITLES := {
	"roads": "VIAS E TRÂNSITO",
	"zones": "ZONEAMENTO E SERVIÇOS",
	"layers": "CAMADAS E AMBIENTE",
}

var _status: Label
var _fps: Label
var _pop_lbl: Label
var _emp_lbl: Label
var _mw_lbl: Label
var _h2o_lbl: Label
var _happy_lbl: Label
var _funds_lbl: Label
var _net_lbl: Label
var _date_lbl: Label

var _r_bar: ProgressBar
var _c_bar: ProgressBar
var _i_bar: ProgressBar

var _time_top_btn: Button
var _qual_top_btn: Button
var _xray_card_btn: Button
var _xray_card_sub: Label
var _time_card_sub: Label
var _qual_card_sub: Label

var _speed_btns: Array[Button] = []
var _tool_btns: Dictionary = {}
var _tool_accents: Dictionary = {}
var _cat_btns: Dictionary = {}
var _cat_labels: Dictionary = {}

var _submenu_panel: PanelContainer
var _submenu_title: Label
var _submenu_pages: Dictionary = {}
var _open_menu := ""
var _current_tool := "inspect"

var _inspector_panel: PanelContainer
var _insp_title: Label
var _insp_body: Label
var _insp_lot_idx := -1
var _accumulated := 0.0

var _style_btn_normal: StyleBoxFlat
var _style_btn_hover: StyleBoxFlat
var _style_btn_active: StyleBoxFlat
var _style_btn_danger: StyleBoxFlat
var _style_btn_danger_hover: StyleBoxFlat


func _ready() -> void:
	_init_button_styles()

	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_build_bottom_dock(root)
	_build_inspector(root)
	_build_camera_controls(root)

	_select("inspect")


func _init_button_styles() -> void:
	_style_btn_normal = _make_btn_style(COL_BTN_BG, COL_BTN_BORDER, 7)
	_style_btn_hover = _make_btn_style(COL_BTN_HOVER, Color(0.45, 0.72, 0.84, 0.58), 7)
	_style_btn_active = _make_btn_style(COL_ACTIVE_BG, COL_ACTIVE_BORDER, 7)
	_style_btn_danger = _make_btn_style(COL_DANGER_BG, COL_DANGER_BORDER, 7)
	_style_btn_danger_hover = _make_btn_style(Color(0.46, 0.15, 0.16, 0.96), Color(1.0, 0.44, 0.42, 0.95), 7)


func _make_panel_style(bg: Color, border: Color, radius: int, pad_h: int, pad_v: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	s.shadow_size = 7
	s.shadow_offset = Vector2(0, 2)
	return s


func _make_btn_style(bg: Color, border: Color, radius: int, pad_h: int = 10, pad_v: int = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


func _apply_btn_style(btn: Button, normal: StyleBoxFlat, hover: StyleBoxFlat, font_col: Color) -> void:
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT)


func _make_vsep(height: float = 20.0) -> VSeparator:
	var sep := VSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(0.50, 0.68, 0.80, 0.24)
	line.thickness = 1
	line.vertical = true
	sep.add_theme_stylebox_override("separator", line)
	sep.custom_minimum_size = Vector2(8, height)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sep


func _make_label(parent: Node, text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _make_text_btn(parent: Node, text: String, min_size: Vector2, font_size: int, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	_apply_btn_style(b, _style_btn_normal, _style_btn_hover, Color("#d9e7f0"))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _build_top_bar(root: Control) -> void:
	var header := PanelContainer.new()
	header.name = "HudHeader"
	header.anchor_left = 0.0
	header.anchor_right = 1.0
	header.anchor_top = 0.0
	header.anchor_bottom = 0.0
	header.offset_left = 12.0
	header.offset_right = -12.0
	header.offset_top = 10.0
	header.offset_bottom = 48.0
	header.grow_vertical = Control.GROW_DIRECTION_END
	header.add_theme_stylebox_override("panel", _make_panel_style(COL_PANEL_BG, COL_BORDER, 9, 14, 5))
	root.add_child(header)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	header.add_child(row)

	var brand := _make_label(row, "URBARYS", 15, Color("#f4f9fd"))
	brand.custom_minimum_size = Vector2(74, 0)
	row.add_child(_make_vsep(18.0))

	_pop_lbl = _make_label(row, "Pop 0", 12, COL_TEXT)
	_emp_lbl = _make_label(row, "Emp 0", 12, Color("#b9d2e2"))
	row.add_child(_make_vsep(18.0))
	_mw_lbl = _make_label(row, "MW 0/0", 12, COL_WARN)
	_h2o_lbl = _make_label(row, "H2O 0/0", 12, Color("#8ed6ff"))
	_happy_lbl = _make_label(row, "100%", 12, COL_GOOD)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var compact_norm := _make_btn_style(Color(0.10, 0.145, 0.20, 0.72), Color(0.36, 0.52, 0.66, 0.24), 6, 8, 3)
	var compact_hov := _make_btn_style(COL_BTN_HOVER, Color(0.45, 0.72, 0.84, 0.58), 6, 8, 3)

	_time_top_btn = _make_text_btn(row, "Tarde [T]", Vector2(72, 26), 11, time_requested.emit)
	_apply_btn_style(_time_top_btn, compact_norm, compact_hov, Color("#d9e7f0"))
	_qual_top_btn = _make_text_btn(row, "GT730 [F3]", Vector2(76, 26), 11, quality_requested.emit)
	_apply_btn_style(_qual_top_btn, compact_norm, compact_hov, Color("#d9e7f0"))
	var save_btn := _make_text_btn(row, "Salvar [F5]", Vector2(76, 26), 11, save_requested.emit)
	_apply_btn_style(save_btn, compact_norm, compact_hov, Color("#d9e7f0"))
	var load_btn := _make_text_btn(row, "Abrir [F9]", Vector2(72, 26), 11, load_requested.emit)
	_apply_btn_style(load_btn, compact_norm, compact_hov, Color("#d9e7f0"))

	row.add_child(_make_vsep(18.0))
	_fps = _make_label(row, "-- FPS • -- draws", 11, Color("#99bfd0"))
	_fps.custom_minimum_size = Vector2(150, 0)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_bottom_dock(root: Control) -> void:
	var bottom_margin := MarginContainer.new()
	bottom_margin.name = "BottomDockAnchor"
	bottom_margin.anchor_left = 0.0
	bottom_margin.anchor_right = 1.0
	bottom_margin.anchor_top = 1.0
	bottom_margin.anchor_bottom = 1.0
	bottom_margin.offset_left = 0.0
	bottom_margin.offset_right = 0.0
	bottom_margin.offset_top = 0.0
	bottom_margin.offset_bottom = 0.0
	bottom_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_margin.add_theme_constant_override("margin_bottom", 12)
	bottom_margin.add_theme_constant_override("margin_left", 12)
	bottom_margin.add_theme_constant_override("margin_right", 12)
	root.add_child(bottom_margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_margin.add_child(stack)

	# 1) Submenu flutuante (acima da pílula de status)
	var submenu_center := CenterContainer.new()
	submenu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(submenu_center)

	_submenu_panel = PanelContainer.new()
	_submenu_panel.name = "SubmenuPanel"
	_submenu_panel.visible = false
	_submenu_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SUBMENU_BG, Color(0.32, 0.62, 0.72, 0.45), 11, 14, 10))
	submenu_center.add_child(_submenu_panel)

	var sub_vbox := VBoxContainer.new()
	sub_vbox.add_theme_constant_override("separation", 8)
	_submenu_panel.add_child(sub_vbox)

	var sub_hdr := HBoxContainer.new()
	sub_vbox.add_child(sub_hdr)
	_submenu_title = _make_label(sub_hdr, "SUBMENU", 11, Color("#8ccae0"))
	_submenu_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_btn := _make_text_btn(sub_hdr, "×", Vector2(24, 22), 13, func() -> void: _set_open_menu(""))
	_apply_btn_style(close_btn, _make_btn_style(Color(0.12, 0.17, 0.23, 0.7), Color(0.38, 0.54, 0.68, 0.2), 5, 4, 0), _style_btn_hover, COL_MUTED)

	var roads_page := HBoxContainer.new()
	roads_page.add_theme_constant_override("separation", 8)
	roads_page.visible = false
	sub_vbox.add_child(roads_page)
	_add_tool_card(roads_page, "road", "Rua Urbana [2]", "R$ 5 mil", "Snap automático • máx. 5%", Color("#6db7ff"), 215.0)
	_submenu_pages["roads"] = roads_page

	var zones_page := HBoxContainer.new()
	zones_page.add_theme_constant_override("separation", 8)
	zones_page.visible = false
	sub_vbox.add_child(zones_page)
	_add_tool_card(zones_page, "residential", "Residencial [3]", "R$ 10 mil", "Moradia e população", Color("#4cd964"), 156.0)
	_add_tool_card(zones_page, "commercial", "Comercial [4]", "R$ 14 mil", "Empregos e receita", Color("#3ba8ff"), 156.0)
	_add_tool_card(zones_page, "industrial", "Infra / Serv. [5]", "R$ 18 mil", "Energia e água", Color("#f5a623"), 156.0)
	_submenu_pages["zones"] = zones_page

	var layers_page := HBoxContainer.new()
	layers_page.add_theme_constant_override("separation", 8)
	layers_page.visible = false
	sub_vbox.add_child(layers_page)
	var xray_pair: Array = _add_action_card(layers_page, "Raio-X Subsolo [U]", "Inativo", "Exibe redes subterrâneas", Color("#45d9f2"), 166.0, xray_requested.emit)
	_xray_card_btn = xray_pair[0]
	_xray_card_sub = xray_pair[1]
	var time_pair: Array = _add_action_card(layers_page, "Período [T]", "Tarde", "Alterna luz e clima", Color("#ffd27a"), 150.0, time_requested.emit)
	_time_card_sub = time_pair[1]
	var qual_pair: Array = _add_action_card(layers_page, "Qualidade [F3]", "GT730", "Sombras e bloom HDR", Color("#9be0b5"), 150.0, quality_requested.emit)
	_qual_card_sub = qual_pair[1]
	_submenu_pages["layers"] = layers_page

	# 2) Pílula discreta de status (logo acima da dock)
	var status_center := CenterContainer.new()
	status_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(status_center)

	var status_pill := PanelContainer.new()
	status_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.072, 0.105, 0.78), Color(0.36, 0.52, 0.66, 0.25), 12, 14, 3))
	status_center.add_child(status_pill)

	_status = _make_label(status_pill, "Cidade inicial carregada", 12, Color("#deedf6"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# 3) Dock principal centralizada
	var dock_center := CenterContainer.new()
	dock_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(dock_center)

	var dock := PanelContainer.new()
	dock.name = "BottomDock"
	dock.add_theme_stylebox_override("panel", _make_panel_style(COL_PANEL_BG, COL_BORDER, 12, 12, 8))
	dock_center.add_child(dock)

	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 10)
	dock.add_child(dock_row)

	# Bloco esquerdo: Data + velocidade + barras R/C/I verticais
	var time_box := VBoxContainer.new()
	time_box.add_theme_constant_override("separation", 3)
	time_box.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_child(time_box)

	_date_lbl = _make_label(time_box, "01/2026", 11, COL_MUTED)
	_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 3)
	time_box.add_child(spd_row)
	for s_pair in [["||", 0], ["1x", 1], ["2x", 2], ["3x", 3]]:
		var sb := _make_text_btn(spd_row, String(s_pair[0]), Vector2(28, 24), 11, _on_speed_btn.bind(int(s_pair[1])))
		_speed_btns.append(sb)

	var rci_row := HBoxContainer.new()
	rci_row.add_theme_constant_override("separation", 5)
	rci_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_child(rci_row)
	_r_bar = _build_vertical_rci(rci_row, "R", Color("#4cd964"), "Demanda Residencial")
	_c_bar = _build_vertical_rci(rci_row, "C", Color("#3ba8ff"), "Demanda Comercial")
	_i_bar = _build_vertical_rci(rci_row, "I", Color("#f5a623"), "Demanda Industrial / Serviços")

	dock_row.add_child(_make_vsep(36.0))

	# Bloco central: Explorar + abas de submenu
	var inspect_btn := _make_text_btn(dock_row, "Explorar [1]", Vector2(96, 38), 12, func() -> void: _select("inspect"))
	_tool_btns["inspect"] = inspect_btn

	_add_cat_button(dock_row, "roads", "Vias", 74.0)
	_add_cat_button(dock_row, "zones", "Zonas", 78.0)
	_add_cat_button(dock_row, "layers", "Camadas", 96.0)

	dock_row.add_child(_make_vsep(36.0))

	# Bloco direito: Caixa + Demolir
	var cash_box := VBoxContainer.new()
	cash_box.add_theme_constant_override("separation", 0)
	cash_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cash_box.custom_minimum_size = Vector2(96, 0)
	dock_row.add_child(cash_box)

	_funds_lbl = _make_label(cash_box, "R$ 0 mil", 14, COL_TEXT)
	_funds_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_net_lbl = _make_label(cash_box, "+0", 11, COL_GOOD)
	_net_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var bulldoze_btn := _make_text_btn(dock_row, "Demolir [6]", Vector2(92, 38), 12, func() -> void: _select("bulldoze"))
	_tool_btns["bulldoze"] = bulldoze_btn


func _build_vertical_rci(parent: Node, tag: String, col: Color, tip: String) -> ProgressBar:
	var col_box := VBoxContainer.new()
	col_box.add_theme_constant_override("separation", 1)
	col_box.alignment = BoxContainer.ALIGNMENT_END
	col_box.tooltip_text = tip
	parent.add_child(col_box)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 50.0
	bar.show_percentage = false
	bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	bar.custom_minimum_size = Vector2(10, 28)
	bar.tooltip_text = tip

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.20, 0.26, 0.92)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	col_box.add_child(bar)

	var lbl := _make_label(col_box, tag, 10, col)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bar


func _add_cat_button(parent: Node, menu_id: String, base_label: String, width: float) -> void:
	var b := _make_text_btn(parent, "%s ▴" % base_label, Vector2(width, 38), 12, _toggle_menu.bind(menu_id))
	_cat_btns[menu_id] = b
	_cat_labels[menu_id] = base_label


func _build_card_shell(parent: Node, title: String, subtitle: String, desc: String, accent: Color, width: float, callback: Callable) -> Array:
	var btn := Button.new()
	btn.text = ""
	btn.custom_minimum_size = Vector2(width, 72)
	btn.focus_mode = Control.FOCUS_NONE
	_apply_btn_style(btn, _style_btn_normal, _style_btn_hover, COL_TEXT)
	btn.pressed.connect(callback)
	parent.add_child(btn)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 0)
	btn.add_child(inner)

	var stripe := ColorRect.new()
	stripe.color = accent
	stripe.custom_minimum_size = Vector2(0, 4)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(stripe)

	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	inner.add_child(pad)

	var txt := VBoxContainer.new()
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt.add_theme_constant_override("separation", 2)
	pad.add_child(txt)

	var t_lbl := _make_label(txt, title, 12, COL_TEXT)
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var s_lbl := _make_label(txt, subtitle, 11, accent.lightened(0.25))
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var d_lbl := _make_label(txt, desc, 10, COL_MUTED)
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	return [btn, s_lbl]


func _add_tool_card(parent: Node, tool_id: String, title: String, cost_txt: String, desc: String, accent: Color, width: float) -> void:
	var pair: Array = _build_card_shell(parent, title, cost_txt, desc, accent, width, func() -> void: _select(tool_id))
	_tool_btns[tool_id] = pair[0]
	_tool_accents[tool_id] = accent


func _add_action_card(parent: Node, title: String, status_txt: String, desc: String, accent: Color, width: float, callback: Callable) -> Array:
	return _build_card_shell(parent, title, status_txt, desc, accent, width, callback)


func _build_inspector(root: Control) -> void:
	_inspector_panel = PanelContainer.new()
	_inspector_panel.name = "InspectorPanel"
	_inspector_panel.anchor_left = 1.0
	_inspector_panel.anchor_right = 1.0
	_inspector_panel.offset_left = -280.0
	_inspector_panel.offset_right = -12.0
	_inspector_panel.offset_top = 58.0
	_inspector_panel.visible = false
	_inspector_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SUBMENU_BG, Color(0.26, 0.72, 0.62, 0.48), 10, 14, 12))
	root.add_child(_inspector_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 8)
	_inspector_panel.add_child(iv)

	var hdr := HBoxContainer.new()
	iv.add_child(hdr)
	_insp_title = _make_label(hdr, "Lote", 14, COL_TEXT)
	_insp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_btn := _make_text_btn(hdr, "×", Vector2(26, 24), 13, hide_inspector)
	_apply_btn_style(close_btn, _make_btn_style(Color(0.12, 0.17, 0.23, 0.7), Color(0.38, 0.54, 0.68, 0.2), 5, 4, 0), _style_btn_hover, COL_MUTED)

	_insp_body = _make_label(iv, "", 12, Color("#bdd3e1"))

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	iv.add_child(btn_row)

	var up_btn := _make_text_btn(btn_row, "Evoluir", Vector2(106, 30), 12, _on_insp_upgrade)
	up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn_style(up_btn, _style_btn_active, _make_btn_style(Color(0.14, 0.39, 0.40, 0.96), COL_ACTIVE_BORDER, 7), COL_TEXT)

	var del_btn := _make_text_btn(btn_row, "Demolir", Vector2(106, 30), 12, _on_insp_demolish)
	del_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn_style(del_btn, _style_btn_danger, _style_btn_danger_hover, Color("#ffd7d4"))


func _build_camera_controls(root: Control) -> void:
	var cam_panel := PanelContainer.new()
	cam_panel.name = "CameraControls"
	cam_panel.anchor_left = 1.0
	cam_panel.anchor_right = 1.0
	cam_panel.anchor_top = 1.0
	cam_panel.anchor_bottom = 1.0
	cam_panel.offset_left = -56.0
	cam_panel.offset_right = -12.0
	cam_panel.offset_top = -170.0
	cam_panel.offset_bottom = -12.0
	cam_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.082, 0.118, 0.78), COL_BORDER, 10, 5, 5))
	root.add_child(cam_panel)

	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_panel.add_child(actions)

	_make_text_btn(actions, "+", Vector2(34, 34), 15, func() -> void: zoom_requested.emit(-14.0))
	_make_text_btn(actions, "-", Vector2(34, 34), 15, func() -> void: zoom_requested.emit(14.0))
	_make_text_btn(actions, "<", Vector2(34, 34), 13, func() -> void: rotate_requested.emit(Vector2(65, 0)))
	_make_text_btn(actions, ">", Vector2(34, 34), 13, func() -> void: rotate_requested.emit(Vector2(-65, 0)))


func _toggle_menu(menu_id: String) -> void:
	_set_open_menu("" if _open_menu == menu_id else menu_id)


func _set_open_menu(menu_id: String) -> void:
	_open_menu = menu_id
	if _submenu_panel != null:
		_submenu_panel.visible = (menu_id != "")
	if _submenu_title != null and MENU_TITLES.has(menu_id):
		_submenu_title.text = String(MENU_TITLES[menu_id])
	for key in _submenu_pages.keys():
		var page: Control = _submenu_pages[key]
		page.visible = (String(key) == menu_id)
	_refresh_nav_styles()


func _refresh_nav_styles() -> void:
	for key in _tool_btns.keys():
		var tool_id: String = String(key)
		var btn: Button = _tool_btns[tool_id]
		var is_active: bool = (tool_id == _current_tool)
		if tool_id == "bulldoze":
			if is_active:
				_apply_btn_style(btn, _style_btn_danger, _style_btn_danger_hover, Color("#fff0ef"))
			else:
				_apply_btn_style(btn, _style_btn_normal, _style_btn_danger_hover, Color("#f2b4b0"))
		elif is_active:
			var accent: Color = _tool_accents[tool_id] if _tool_accents.has(tool_id) else COL_ACTIVE_BORDER
			var active_style := _make_btn_style(COL_ACTIVE_BG, accent, 7)
			_apply_btn_style(btn, active_style, active_style, COL_TEXT)
		else:
			_apply_btn_style(btn, _style_btn_normal, _style_btn_hover, Color("#d9e7f0"))

	var active_cat: String = String(TOOL_CATEGORY[_current_tool]) if TOOL_CATEGORY.has(_current_tool) else ""
	for m_key in _cat_btns.keys():
		var m_id: String = String(m_key)
		var cat_btn: Button = _cat_btns[m_id]
		var base_lbl: String = String(_cat_labels[m_id])
		var is_open: bool = (m_id == _open_menu)
		var is_selected: bool = (m_id == active_cat)
		cat_btn.text = "%s %s" % [base_lbl, "▾" if is_open else "▴"]
		if is_open or is_selected:
			_apply_btn_style(cat_btn, _style_btn_active, _style_btn_active, COL_TEXT)
		else:
			_apply_btn_style(cat_btn, _style_btn_normal, _style_btn_hover, Color("#d9e7f0"))


func _on_speed_btn(spd_val: int) -> void:
	speed_requested.emit(spd_val)


func _on_insp_upgrade() -> void:
	if _insp_lot_idx >= 0:
		upgrade_requested.emit(_insp_lot_idx)


func _on_insp_demolish() -> void:
	if _insp_lot_idx >= 0:
		demolish_requested.emit(_insp_lot_idx)


func select_tool(tool: String) -> void:
	_select(tool)


func _select(tool: String) -> void:
	_current_tool = tool
	if tool == "inspect" or tool == "bulldoze":
		_set_open_menu("")
	elif TOOL_CATEGORY.has(tool):
		_set_open_menu(String(TOOL_CATEGORY[tool]))
	else:
		_refresh_nav_styles()
	tool_changed.emit(tool)


func set_status(message: String) -> void:
	if _status != null:
		_status.text = message


func update_simulation(snap: Dictionary, time_label: String, high_quality: bool, xray: bool) -> void:
	if _pop_lbl != null:
		_pop_lbl.text = "Pop %d" % int(snap["population"])
	if _emp_lbl != null:
		_emp_lbl.text = "Emp %d" % int(snap["jobs"])
	if _mw_lbl != null:
		var mw_d: int = int(snap["power_demand"])
		var mw_s: int = int(snap["power_supply"])
		_mw_lbl.text = "MW %d/%d" % [mw_d, mw_s]
		_mw_lbl.add_theme_color_override("font_color", COL_BAD if mw_d > mw_s else COL_WARN)
	if _h2o_lbl != null:
		var h2o_d: int = int(snap["water_demand"])
		var h2o_s: int = int(snap["water_supply"])
		_h2o_lbl.text = "H2O %d/%d" % [h2o_d, h2o_s]
		_h2o_lbl.add_theme_color_override("font_color", COL_BAD if h2o_d > h2o_s else Color("#8ed6ff"))
	if _happy_lbl != null:
		var hap: int = int(snap["happiness"])
		_happy_lbl.text = "%d%%" % hap
		var hap_col: Color = COL_GOOD if hap >= 75 else (COL_WARN if hap >= 45 else COL_BAD)
		_happy_lbl.add_theme_color_override("font_color", hap_col)
	if _funds_lbl != null:
		_funds_lbl.text = "R$ %d mil" % int(int(snap["funds"]) / 1000)
	if _net_lbl != null:
		var net: int = int(snap["net"])
		var sign_s: String = "+" if net >= 0 else ""
		_net_lbl.text = "%s%d" % [sign_s, net]
		_net_lbl.add_theme_color_override("font_color", COL_GOOD if net >= 0 else COL_BAD)
	if _date_lbl != null:
		_date_lbl.text = "%02d/%d" % [int(snap["month"]), int(snap["year"])]
	if _r_bar != null:
		var dr: float = float(snap["demand_r"]) * 100.0
		var dc: float = float(snap["demand_c"]) * 100.0
		var di: float = float(snap["demand_i"]) * 100.0
		_r_bar.value = dr
		_c_bar.value = dc
		_i_bar.value = di
		_r_bar.tooltip_text = "Demanda Residencial: %d%%" % int(roundf(dr))
		_c_bar.tooltip_text = "Demanda Comercial: %d%%" % int(roundf(dc))
		_i_bar.tooltip_text = "Demanda Infra / Serviços: %d%%" % int(roundf(di))

	var qual_name: String = "Alta" if high_quality else "GT730"
	if _time_top_btn != null:
		_time_top_btn.text = "%s [T]" % time_label
	if _qual_top_btn != null:
		_qual_top_btn.text = "%s [F3]" % qual_name
	if _time_card_sub != null:
		_time_card_sub.text = time_label
	if _qual_card_sub != null:
		_qual_card_sub.text = qual_name
	if _xray_card_sub != null:
		_xray_card_sub.text = "Ativo" if xray else "Inativo"
	if _xray_card_btn != null:
		if xray:
			_apply_btn_style(_xray_card_btn, _style_btn_active, _style_btn_active, COL_TEXT)
		else:
			_apply_btn_style(_xray_card_btn, _style_btn_normal, _style_btn_hover, COL_TEXT)

	var spd: int = int(snap["speed"])
	for i in range(_speed_btns.size()):
		var sb: Button = _speed_btns[i]
		if i == spd:
			_apply_btn_style(sb, _style_btn_active, _style_btn_active, COL_GOOD)
		else:
			_apply_btn_style(sb, _style_btn_normal, _style_btn_hover, Color("#cfe0ec"))


func show_inspector(lot_idx: int, title: String, details: String) -> void:
	_insp_lot_idx = lot_idx
	if _insp_title != null:
		_insp_title.text = title
	if _insp_body != null:
		_insp_body.text = details
	if _inspector_panel != null:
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
			_fps.text = "%d FPS • %d drw • %.0fk tri" % [Engine.get_frames_per_second(), calls, float(primitives) / 1000.0]
			_fps.tooltip_text = "FPS: %d | Draws: %d | Primitivas: %d" % [Engine.get_frames_per_second(), calls, primitives]