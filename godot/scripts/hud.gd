extends CanvasLayer
## HUD estilo Cities: Skylines para PC: barra superior fina (com Materiais e Orçamento [B]),
## dock inferior centralizada, submenus (Vias, Zonas, Materiais, Servicos e Camadas + Overlay),
## painel de Orçamento/Serviços com slider de impostos, alertas de assalto/incendio,
## mercado de materiais no inspetor (sem overflow na borda direita) e expansao [7].

signal tool_changed(tool: String)
signal zoom_requested(amount: float)
signal rotate_requested(motion: Vector2)
signal time_requested()
signal quality_requested()
signal xray_requested()
signal mute_requested()
signal speed_requested(speed: int)
signal save_requested()
signal load_requested()
signal upgrade_requested(lot_index: int)
signal demolish_requested(lot_index: int)
signal buy_tile_requested()
signal buy_materials_requested(qty: int)
signal sell_materials_requested(qty: int)
signal dispatch_incident_requested(incident_id: int)
signal tax_rate_changed(rate: int)
signal coverage_overlay_requested(overlay_mode: String)
signal missions_requested()
signal government_requested()
signal industrial_market_requested()

const CITY_COMMAND_SCRIPT = preload("res://scripts/city_command_dashboard.gd")
const COL_PANEL_BG := Color(0.028, 0.074, 0.096, 0.93)
const COL_SUBMENU_BG := Color(0.037, 0.107, 0.132, 0.97)
const COL_BORDER := Color(0.16, 0.72, 0.62, 0.58)
const COL_BTN_BG := Color(0.06, 0.16, 0.20, 0.94)
const COL_BTN_HOVER := Color(0.16, 0.24, 0.32, 0.96)
const COL_BTN_BORDER := Color(0.38, 0.54, 0.68, 0.28)
const COL_ACTIVE_BG := Color(0.035, 0.31, 0.29, 0.98)
const COL_ACTIVE_BORDER := Color(0.22, 0.84, 0.64, 0.92)
const COL_DANGER_BG := Color(0.38, 0.12, 0.13, 0.96)
const COL_DANGER_BORDER := Color(0.95, 0.36, 0.34, 0.94)
const COL_WARN_BG := Color(0.35, 0.24, 0.08, 0.94)
const COL_WARN_BORDER := Color(0.95, 0.72, 0.26, 0.92)
const COL_TEXT := Color("#eef6fb")
const COL_MUTED := Color("#9ab4c6")
const COL_GOOD := Color("#5ae6a2")
const COL_WARN := Color("#ffd27a")
const COL_BAD := Color("#ff7b72")

const TOOL_CATEGORY := {
	"road": "roads",
	"bus_stop": "roads",
	"residential": "zones",
	"commercial": "zones",
	"industrial": "zones",
	"factory": "industry",
	"sawmill": "industry",
	"concrete_plant": "industry",
	"steelworks": "industry",
	"materials_depot": "industry",
	"power_plant": "industry",
	"water_plant": "industry",
	"sewage_plant": "networks",
	"power_line": "networks",
	"water_pipe": "networks",
	"sewer_pipe": "networks",
	"telecom_5g": "industry",
	"police": "services",
	"fire_station": "services",
	"school": "services",
	"city_hall": "services",
	"park": "services",
}

const MENU_TITLES := {
	"roads": "VIAS E TRANSPORTE",
	"zones": "ZONEAMENTO R / C / I",
	"industry": "MATERIAIS, ENERGIA E 5G",
	"networks": "REDES URBANAS — ENERGIA, ÁGUA E ESGOTO",
	"services": "SERVIÇOS PÚBLICOS E LAZER",
	"layers": "CAMADAS, COBERTURA, AMBIENTE E ÁUDIO",
}

const OVERLAY_ITEMS := [
	{"id": "", "label": "Desl.", "color": Color("#9ab4c6")},
	{"id": "police", "label": "Polícia", "color": Color("#4e8cff")},
	{"id": "fire_station", "label": "Bombeiros", "color": Color("#ff5b4a")},
	{"id": "telecom_5g", "label": "5G", "color": Color("#38e8ff")},
	{"id": "bus_stop", "label": "Ônibus", "color": Color("#3aa8e8")},
	{"id": "school", "label": "Escola", "color": Color("#64d68c")},
	{"id": "health_center", "label": "Saúde", "color": Color("#df6b75")},
	{"id": "park", "label": "Parques", "color": Color("#56cf6e")},
	{"id": "all", "label": "Todas", "color": Color("#ffd27a")},
]

const SERVICE_BAR_DEFS := [
	{"key": "education_pct", "zone": "school", "label": "Educação (Escola)", "color": Color("#64d68c")},
	{"key": "health_pct", "zone": "health_center", "label": "Saúde (Hospital)", "color": Color("#df6b75")},
	{"key": "safety_pct", "zone": "police", "label": "Segurança (Polícia)", "color": Color("#4e8cff")},
	{"key": "fire_cov_pct", "zone": "fire_station", "label": "Bombeiros", "color": Color("#ff5b4a")},
	{"key": "telecom_pct", "zone": "telecom_5g", "label": "Sinal 5G", "color": Color("#38e8ff")},
	{"key": "transit_pct", "zone": "bus_stop", "label": "Transporte (Ônibus)", "color": Color("#3aa8e8")},
	{"key": "park_pct", "zone": "park", "label": "Lazer (Parques)", "color": Color("#56cf6e")},
]

var _command_ui
var _status: Label
var _fps: Label
var _pop_lbl: Label
var _emp_lbl: Label
var _mw_lbl: Label
var _h2o_lbl: Label
var _mat_lbl: Label
var _happy_lbl: Label
var _funds_lbl: Label
var _net_lbl: Label
var _date_lbl: Label

var _r_bar: ProgressBar
var _c_bar: ProgressBar
var _i_bar: ProgressBar

var _budget_top_btn: Button
var _time_top_btn: Button
var _qual_top_btn: Button
var _xray_card_btn: Button
var _xray_card_sub: Label
var _time_card_sub: Label
var _qual_card_sub: Label
var _mute_card_btn: Button
var _mute_card_sub: Label

var _speed_btns: Array[Button] = []
var _tool_btns: Dictionary = {}
var _tool_accents: Dictionary = {}
var _cat_btns: Dictionary = {}
var _cat_labels: Dictionary = {}
var _overlay_btns: Dictionary = {}
var _overlay_colors: Dictionary = {}
var _current_overlay := ""

var _submenu_panel: PanelContainer
var _submenu_title: Label
var _submenu_pages: Dictionary = {}
var _open_menu := ""
var _current_tool := "inspect"

var _alerts_box: VBoxContainer

var _budget_panel: PanelContainer
var _b_inc_labels: Dictionary = {}
var _b_up_labels: Dictionary = {}
var _b_inc_total: Label
var _b_up_total: Label
var _b_net_lbl: Label
var _b_tax_lbl: Label
var _b_tax_effect_lbl: Label
var _b_tax_slider: HSlider
var _b_footer_lbl: Label
var _b_srv_bars: Dictionary = {}
var _b_srv_pcts: Dictionary = {}
var _b_srv_cnts: Dictionary = {}
var _b_srv_btns: Dictionary = {}
var _updating_tax_ui := false

var _inspector_panel: PanelContainer
var _insp_title: Label
var _insp_body: Label
var _insp_lot_row: HBoxContainer
var _insp_up_btn: Button
var _insp_buy_btn: Button
var _insp_market_box: VBoxContainer
var _insp_market_lbl: Label
var _insp_buy25_btn: Button
var _insp_buy100_btn: Button
var _insp_sell25_btn: Button
var _insp_sell100_btn: Button
var _insp_incident_box: VBoxContainer
var _insp_incident_lbl: Label
var _insp_dispatch_btn: Button
var _insp_incident_id := -1
var _insp_lot_idx := -1
var _accumulated := 0.0

var _style_btn_normal: StyleBoxFlat
var _style_btn_hover: StyleBoxFlat
var _style_btn_active: StyleBoxFlat
var _style_btn_disabled: StyleBoxFlat
var _style_btn_danger: StyleBoxFlat
var _style_btn_danger_hover: StyleBoxFlat
var _style_btn_warn: StyleBoxFlat
var _style_btn_warn_hover: StyleBoxFlat
var _style_compact_norm: StyleBoxFlat
var _style_compact_hov: StyleBoxFlat


func _ready() -> void:
	_init_button_styles()

	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_command_ui = CITY_COMMAND_SCRIPT.new()
	_command_ui.name = "CityCommandDashboard"
	_command_ui.missions_requested.connect(func() -> void: missions_requested.emit())
	_command_ui.government_requested.connect(func() -> void: government_requested.emit())
	_command_ui.market_requested.connect(func() -> void: industrial_market_requested.emit())
	root.add_child(_command_ui)
	_build_alerts_stack(root)
	_build_budget_panel(root)
	_build_bottom_dock(root)
	_build_inspector(root)
	_build_camera_controls(root)

	_refresh_overlay_styles()
	_select("inspect")


func _init_button_styles() -> void:
	_style_btn_normal = _make_btn_style(COL_BTN_BG, COL_BTN_BORDER, 7)
	_style_btn_hover = _make_btn_style(COL_BTN_HOVER, Color(0.45, 0.72, 0.84, 0.58), 7)
	_style_btn_active = _make_btn_style(COL_ACTIVE_BG, COL_ACTIVE_BORDER, 7)
	_style_btn_disabled = _make_btn_style(Color(0.09, 0.12, 0.16, 0.65), Color(0.28, 0.36, 0.44, 0.28), 7)
	_style_btn_danger = _make_btn_style(COL_DANGER_BG, COL_DANGER_BORDER, 7)
	_style_btn_danger_hover = _make_btn_style(Color(0.46, 0.15, 0.16, 0.96), Color(1.0, 0.44, 0.42, 0.95), 7)
	_style_btn_warn = _make_btn_style(COL_WARN_BG, COL_WARN_BORDER, 7)
	_style_btn_warn_hover = _make_btn_style(Color(0.46, 0.31, 0.10, 0.96), Color(1.0, 0.82, 0.36, 0.95), 7)
	_style_compact_norm = _make_btn_style(Color(0.10, 0.145, 0.20, 0.72), Color(0.36, 0.52, 0.66, 0.24), 6, 7, 3)
	_style_compact_hov = _make_btn_style(COL_BTN_HOVER, Color(0.45, 0.72, 0.84, 0.58), 6, 7, 3)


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


func _make_btn_style(bg: Color, border: Color, radius: int, pad_h: int = 8, pad_v: int = 5) -> StyleBoxFlat:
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
	btn.add_theme_stylebox_override("disabled", _style_btn_disabled)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT)
	btn.add_theme_color_override("font_disabled_color", Color("#6d8291"))


func _make_vsep(height: float = 20.0) -> VSeparator:
	var sep := VSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(0.50, 0.68, 0.80, 0.24)
	line.thickness = 1
	line.vertical = true
	sep.add_theme_stylebox_override("separator", line)
	sep.custom_minimum_size = Vector2(6, height)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sep


func _make_hsep() -> HSeparator:
	var sep := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(0.42, 0.60, 0.74, 0.22)
	line.thickness = 1
	sep.add_theme_stylebox_override("separator", line)
	sep.custom_minimum_size = Vector2(0, 6)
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


func _fmt_int(v: int) -> String:
	var neg := v < 0
	var s := str(abs(v))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "." + out
		out = s[i] + out
		count += 1
	return ("-" + out) if neg else out


func _fmt_signed_pct(v: int) -> String:
	return "%s%d%%" % ["+" if v > 0 else "", v]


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
	header.add_theme_stylebox_override("panel", _make_panel_style(COL_PANEL_BG, COL_BORDER, 9, 12, 5))
	root.add_child(header)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	header.add_child(row)

	var brand := _make_label(row, "▥ URBARYS", 15, Color("#f1cd7c"))
	brand.custom_minimum_size = Vector2(104, 0)
	row.add_child(_make_vsep(18.0))
	var viewport_w: float = get_viewport().get_visible_rect().size.x
	if viewport_w >= 1600.0:
		for nav in [
			["⌖ Mapa", "inspect"],
			["☑ Missões", "missions"],
			["▥ Cidade", "city"],
			["◉ Economia", "budget"],
			["▤ Governo", "government"]
		]:
			var destination: String = String(nav[1])
			var nav_btn := _make_text_btn(row, String(nav[0]), Vector2(82, 27), 11,
					_on_top_nav.bind(destination))
			_apply_btn_style(nav_btn, _style_compact_norm, _style_compact_hov, Color("#e4f1ef"))
		row.add_child(_make_vsep(18.0))
	elif viewport_w >= 1300.0:
		var nav_m := _make_text_btn(row, "Missões [J]", Vector2(88, 26), 11, missions_requested.emit)
		_apply_btn_style(nav_m, _style_compact_norm, _style_compact_hov, Color("#78e3bf"))

	_pop_lbl = _make_label(row, "Pop 0", 11, COL_TEXT)
	_emp_lbl = _make_label(row, "Emp 0", 11, Color("#b9d2e2"))
	row.add_child(_make_vsep(18.0))
	_mw_lbl = _make_label(row, "MW 0/0", 11, COL_WARN)
	_h2o_lbl = _make_label(row, "H2O 0/0", 11, Color("#8ed6ff"))
	_mat_lbl = _make_label(row, "Mat 140/250", 11, Color("#f6b26b"))
	_mat_lbl.tooltip_text = "Estoque de materiais de construção (Fábricas produzem; Depósito compra/vende)"
	_happy_lbl = _make_label(row, "84%", 11, COL_GOOD)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	_budget_top_btn = _make_text_btn(row, "Orçamento [B]", Vector2(92, 26), 11, toggle_budget_panel)
	_apply_btn_style(_budget_top_btn, _style_compact_norm, _style_compact_hov, Color("#f6d388"))
	_time_top_btn = _make_text_btn(row, "Tarde [T]", Vector2(66, 26), 11, time_requested.emit)
	_apply_btn_style(_time_top_btn, _style_compact_norm, _style_compact_hov, Color("#d9e7f0"))
	_qual_top_btn = _make_text_btn(row, "GT730 [F3]", Vector2(70, 26), 11, quality_requested.emit)
	_apply_btn_style(_qual_top_btn, _style_compact_norm, _style_compact_hov, Color("#d9e7f0"))
	var save_btn := _make_text_btn(row, "Salvar [F5]", Vector2(70, 26), 11, save_requested.emit)
	_apply_btn_style(save_btn, _style_compact_norm, _style_compact_hov, Color("#d9e7f0"))
	var load_btn := _make_text_btn(row, "Abrir [F9]", Vector2(64, 26), 11, load_requested.emit)
	_apply_btn_style(load_btn, _style_compact_norm, _style_compact_hov, Color("#d9e7f0"))

	row.add_child(_make_vsep(18.0))
	_fps = _make_label(row, "-- FPS • -- drw", 11, Color("#99bfd0"))
	_fps.custom_minimum_size = Vector2(134, 0)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_top_nav(destination: String) -> void:
	match destination:
		"inspect": select_tool("inspect")
		"missions": missions_requested.emit()
		"city": select_tool("inspect")
		"budget": toggle_budget_panel()
		"government": government_requested.emit()


func _build_alerts_stack(_root: Control) -> void:
	# Alertas apresentados no painel de comando; nao cobrem a cidade.
	_alerts_box = null


func _build_budget_panel(root: Control) -> void:
	_budget_panel = PanelContainer.new()
	_budget_panel.name = "BudgetPanel"
	_budget_panel.anchor_left = 0.5
	_budget_panel.anchor_right = 0.5
	_budget_panel.anchor_top = 0.0
	_budget_panel.anchor_bottom = 0.0
	_budget_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_budget_panel.offset_left = -290.0
	_budget_panel.offset_right = 290.0
	_budget_panel.offset_top = 58.0
	_budget_panel.visible = false
	_budget_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SUBMENU_BG, Color(0.95, 0.75, 0.34, 0.48), 11, 14, 12))
	root.add_child(_budget_panel)

	var main_v := VBoxContainer.new()
	main_v.custom_minimum_size = Vector2(552, 0)
	main_v.add_theme_constant_override("separation", 8)
	_budget_panel.add_child(main_v)

	var hdr := HBoxContainer.new()
	main_v.add_child(hdr)
	var title := _make_label(hdr, "ORÇAMENTO, IMPOSTOS E COBERTURA DE SERVIÇOS", 12, Color("#f6d388"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_btn := _make_text_btn(hdr, "×", Vector2(26, 22), 13, hide_budget_panel)
	_apply_btn_style(close_btn, _make_btn_style(Color(0.12, 0.17, 0.23, 0.7), Color(0.38, 0.54, 0.68, 0.2), 5, 4, 0), _style_btn_hover, COL_MUTED)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	main_v.add_child(cols)

	# Coluna esquerda: Receita x Despesa + Slider de impostos
	var fin_col := VBoxContainer.new()
	fin_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fin_col.custom_minimum_size = Vector2(260, 0)
	fin_col.add_theme_constant_override("separation", 3)
	cols.add_child(fin_col)

	_make_label(fin_col, "RECEITA MENSAL", 10, COL_GOOD)
	for pair in [
		["inc_res", "Residencial"],
		["inc_com", "Comercial"],
		["inc_ind", "Industrial / Fábricas"],
		["inc_5g", "Bônus 5G"],
		["inc_bus", "Bônus Ônibus"],
		["inc_park", "Bônus Parques"],
		["inc_airport", "Aeroporto / Cargas"],
	]:
		_b_inc_labels[String(pair[0])] = _make_kv_row(fin_col, String(pair[1]), "R$ 0", COL_TEXT)
	_b_inc_total = _make_kv_row(fin_col, "Total Receita", "R$ 0", COL_GOOD, true)

	fin_col.add_child(_make_hsep())

	_make_label(fin_col, "DESPESA MENSAL", 10, COL_BAD)
	for pair in [
		["up_roads", "Manutenção Vias"],
		["up_lots", "Infra Base Lotes"],
		["up_industry", "Operação industrial / centrais"],
		["up_power_contract", "Contrato de energia"],
		["up_water_contract", "Contrato de água"],
		["up_sewer_contract", "Contrato de esgoto"],
		["up_government", "Políticas públicas"],
		["up_airport", "Operação aeroportuária"],
		["up_infra", "Torre 5G / Ônibus"],
		["up_public", "Segurança / Ed. / Lazer"],
	]:
		_b_up_labels[String(pair[0])] = _make_kv_row(fin_col, String(pair[1]), "R$ 0", Color("#e5c4c2"))
	_b_up_total = _make_kv_row(fin_col, "Total Despesa", "R$ 0", COL_BAD, true)

	fin_col.add_child(_make_hsep())
	_b_net_lbl = _make_kv_row(fin_col, "Saldo Mensal", "R$ 0", COL_GOOD, true)

	fin_col.add_child(_make_hsep())

	# Controle de Impostos
	var tax_hdr := HBoxContainer.new()
	fin_col.add_child(tax_hdr)
	_b_tax_lbl = _make_label(tax_hdr, "IMPOSTOS: 9%", 11, COL_WARN)
	_b_tax_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var tax_ctrl := HBoxContainer.new()
	tax_ctrl.add_theme_constant_override("separation", 6)
	fin_col.add_child(tax_ctrl)

	var minus_btn := _make_text_btn(tax_ctrl, "-", Vector2(28, 24), 13, func() -> void: _nudge_tax(-1))
	_apply_btn_style(minus_btn, _style_compact_norm, _style_compact_hov, COL_TEXT)

	_b_tax_slider = HSlider.new()
	_b_tax_slider.min_value = 5.0
	_b_tax_slider.max_value = 16.0
	_b_tax_slider.step = 1.0
	_b_tax_slider.value = 9.0
	_b_tax_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_b_tax_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_b_tax_slider.focus_mode = Control.FOCUS_NONE
	_style_slider(_b_tax_slider)
	_b_tax_slider.value_changed.connect(_on_tax_slider_changed)
	tax_ctrl.add_child(_b_tax_slider)

	var plus_btn := _make_text_btn(tax_ctrl, "+", Vector2(28, 24), 13, func() -> void: _nudge_tax(1))
	_apply_btn_style(plus_btn, _style_compact_norm, _style_compact_hov, COL_TEXT)

	_b_tax_effect_lbl = _make_label(fin_col, "Receita +0% • Demanda +0% • Humor +0", 10, COL_MUTED)

	cols.add_child(_make_vsep(280.0))

	# Coluna direita: Cobertura de Serviços + botão Mapa
	var srv_col := VBoxContainer.new()
	srv_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_col.custom_minimum_size = Vector2(260, 0)
	srv_col.add_theme_constant_override("separation", 8)
	cols.add_child(srv_col)

	var srv_hdr := HBoxContainer.new()
	srv_col.add_child(srv_hdr)
	var srv_title := _make_label(srv_hdr, "COBERTURA DE SERVIÇOS", 10, Color("#8ccae0"))
	srv_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all_btn := _make_text_btn(srv_hdr, "Todas", Vector2(52, 20), 10, func() -> void: _on_overlay_btn_pressed("all"))
	_b_srv_btns["all"] = all_btn

	for def in SERVICE_BAR_DEFS:
		var key: String = String(def["key"])
		var zone: String = String(def["zone"])
		var lbl_txt: String = String(def["label"])
		var col: Color = def["color"]

		var item_v := VBoxContainer.new()
		item_v.add_theme_constant_override("separation", 3)
		srv_col.add_child(item_v)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		item_v.add_child(top_r)

		var name_l := _make_label(top_r, lbl_txt, 11, COL_TEXT)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cnt_l := _make_label(top_r, "x0", 10, COL_MUTED)
		var pct_l := _make_label(top_r, "0%", 11, col)
		pct_l.custom_minimum_size = Vector2(32, 0)
		pct_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

		var map_btn := _make_text_btn(top_r, "Mapa", Vector2(44, 20), 10, func() -> void: _on_overlay_btn_pressed(zone))
		_b_srv_btns[zone] = map_btn

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.13, 0.19, 0.25, 0.92)
		bg.set_corner_radius_all(4)
		var fill := StyleBoxFlat.new()
		fill.bg_color = col
		fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		item_v.add_child(bar)

		_b_srv_bars[key] = bar
		_b_srv_pcts[key] = pct_l
		_b_srv_cnts[zone] = cnt_l

	srv_col.add_child(_make_hsep())
	_b_footer_lbl = _make_label(srv_col, "Fábricas: 0 • Depósitos: 0 • Usinas: 0 • Pref.: 0\nMat: 0/0 (+0t/mês)", 10, COL_MUTED)
	_b_footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _make_kv_row(parent: Node, key_txt: String, val_txt: String, val_col: Color, bold: bool = false) -> Label:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var k := _make_label(row, key_txt, 11 if bold else 10, COL_TEXT if bold else COL_MUTED)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := _make_label(row, val_txt, 11 if bold else 10, val_col)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return v


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.14, 0.20, 0.27, 0.95)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.72, 0.26, 0.92)
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)


func _nudge_tax(delta: int) -> void:
	if _b_tax_slider == null:
		return
	_b_tax_slider.value = clampf(_b_tax_slider.value + float(delta), 5.0, 16.0)


func _on_tax_slider_changed(val: float) -> void:
	var rate: int = clampi(int(roundf(val)), 5, 16)
	if _b_tax_lbl != null:
		_b_tax_lbl.text = "IMPOSTOS: %d%%" % rate
	if _updating_tax_ui:
		return
	tax_rate_changed.emit(rate)


func toggle_budget_panel() -> void:
	if _budget_panel == null:
		return
	_budget_panel.visible = not _budget_panel.visible
	_refresh_budget_btn_style()


func hide_budget_panel() -> void:
	if _budget_panel == null:
		return
	_budget_panel.visible = false
	_refresh_budget_btn_style()


func _refresh_budget_btn_style() -> void:
	if _budget_top_btn == null or _budget_panel == null:
		return
	if _budget_panel.visible:
		_apply_btn_style(_budget_top_btn, _style_btn_active, _style_btn_active, Color("#ffe39a"))
	else:
		_apply_btn_style(_budget_top_btn, _style_compact_norm, _style_compact_hov, Color("#f6d388"))


func _build_bottom_dock(root: Control) -> void:
	var bottom_margin := MarginContainer.new()
	bottom_margin.name = "BottomDockAnchor"
	bottom_margin.anchor_left = 0.0
	bottom_margin.anchor_right = 1.0
	bottom_margin.anchor_top = 1.0
	bottom_margin.anchor_bottom = 1.0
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
	_add_tool_card(roads_page, "road", "Rua Urbana [2]", "R$ 15 mil • 0t", "Snap automático • máx. 5%", Color("#6db7ff"), 186.0)
	_add_tool_card(roads_page, "bus_stop", "Parada de Ônibus", "R$ 18 mil • 5t", "+12% renda e humor no raio", Color("#3aa8e8"), 180.0)
	_add_tool_card(roads_page, "regional_airport", "Aeroporto Regional • Nv7", "R$ 900 mil • 90t", "Pista 600 m • +18 concreto, 8 aço", Color("#dbbf7a"), 188.0)
	_add_tool_card(roads_page, "cargo_terminal", "Terminal de Cargas • Nv8", "R$ 280 mil • 35t", "Depois do aeroporto • 12 concreto e 6 aço", Color("#a3c6bf"), 196.0)
	_submenu_pages["roads"] = roads_page

	var zones_page := HBoxContainer.new()
	zones_page.add_theme_constant_override("separation", 8)
	zones_page.visible = false
	sub_vbox.add_child(zones_page)
	_add_tool_card(zones_page, "residential", "Residencial [3]", "R$ 21 mil • 12t", "Moradia e população", Color("#4cd964"), 162.0)
	_add_tool_card(zones_page, "commercial", "Comercial [4]", "R$ 34 mil • 18t", "Empregos e receita", Color("#3ba8ff"), 162.0)
	_add_tool_card(zones_page, "industrial", "Indústria Leve [5]", "R$ 39 mil • 16t", "Consome recursos • +6t/mês", Color("#f5a623"), 162.0)
	_submenu_pages["zones"] = zones_page

	var industry_page := VBoxContainer.new()
	industry_page.add_theme_constant_override("separation", 8)
	industry_page.visible = false
	sub_vbox.add_child(industry_page)
	var industry_main := HBoxContainer.new()
	industry_main.add_theme_constant_override("separation", 8)
	industry_page.add_child(industry_main)
	_add_tool_card(industry_main, "factory", "Fábrica", "R$ 75 mil • 0t", "Produz +22t mat/mês", Color("#e08b46"), 158.0)
	_add_tool_card(industry_main, "materials_depot", "Depósito Mat.", "R$ 35 mil • 0t", "Compra/venda e +200t", Color("#f0b83e"), 158.0)
	_add_tool_card(industry_main, "power_plant", "Central Energia • Nv1", "R$ 110 mil • 22t", "380 MW • substitui contrato", Color("#ffd447"), 158.0)
	_add_tool_card(industry_main, "water_plant", "Estação de Água • Nv1", "R$ 85 mil • 16t", "360 un. • substitui contrato", Color("#64c8ec"), 158.0)
	_add_tool_card(industry_main, "telecom_5g", "Torre 5G • Nv4", "R$ 95 mil • 16t", "+30% comércio no raio", Color("#38e8ff"), 158.0)
	var industry_special := HBoxContainer.new()
	industry_special.add_theme_constant_override("separation", 8)
	industry_page.add_child(industry_special)
	_add_tool_card(industry_special, "sawmill", "Serraria • Nv1", "R$ 48 mil • 0t", "+9 madeira/mês (nível 1)", Color("#c99d69"), 158.0)
	_add_tool_card(industry_special, "concrete_plant", "Concreteira • Nv2", "R$ 90 mil • 0t", "+7 concreto/mês (nível 1)", Color("#9ac5ce"), 158.0)
	_add_tool_card(industry_special, "steelworks", "Siderúrgica • Nv3", "R$ 170 mil • 0t", "+5 aço/mês (nível 1)", Color("#de9677"), 158.0)
	_submenu_pages["industry"] = industry_page

	var network_page := HBoxContainer.new()
	network_page.add_theme_constant_override("separation", 8)
	network_page.visible = false
	sub_vbox.add_child(network_page)
	_add_tool_card(network_page, "power_line", "Dutos Elétricos", "R$ 35/m", "Clique numa via • conecta MW", Color("#ffd447"), 156.0)
	_add_tool_card(network_page, "water_pipe", "Rede de Água", "R$ 30/m", "Clique numa via • abastece", Color("#64c8ec"), 156.0)
	_add_tool_card(network_page, "sewer_pipe", "Rede de Esgoto", "R$ 25/m", "Clique numa via • saneia", Color("#76d99a"), 156.0)
	_add_tool_card(network_page, "sewage_plant", "Tratamento Esgoto", "R$ 68 mil • 12t", "320 un. • substitui contrato", Color("#82cab4"), 178.0)
	_submenu_pages["networks"] = network_page

	var services_page := HBoxContainer.new()
	services_page.add_theme_constant_override("separation", 8)
	services_page.visible = false
	sub_vbox.add_child(services_page)
	_add_tool_card(services_page, "police", "Polícia • Nv2", "R$ 90 mil • 18t", "Protege contra assaltos", Color("#4e8cff"), 148.0)
	_add_tool_card(services_page, "fire_station", "Bombeiros • Nv3", "R$ 115 mil • 18t", "Combate incêndios no raio", Color("#ff5b4a"), 148.0)
	_add_tool_card(services_page, "school", "Escola • Nv2", "R$ 100 mil • 20t", "Fund. → Médio → Campus", Color("#64d68c"), 148.0)
	_add_tool_card(services_page, "health_center", "Saúde • Nv3", "R$ 150 mil • 35t", "Posto → Clínica → Hospital", Color("#df6b75"), 148.0)
	_add_tool_card(services_page, "city_hall", "Sede Governo • Nv4", "R$ 200 mil • 35t", "Prefeitura • bônus global", Color("#e5be4f"), 152.0)
	_add_tool_card(services_page, "park", "Parque / Praça", "R$ 25 mil • 6t", "Humor e valorização", Color("#56cf6e"), 144.0)
	_submenu_pages["services"] = services_page

	var layers_page := VBoxContainer.new()
	layers_page.add_theme_constant_override("separation", 8)
	layers_page.visible = false
	sub_vbox.add_child(layers_page)

	var layers_cards := HBoxContainer.new()
	layers_cards.add_theme_constant_override("separation", 8)
	layers_page.add_child(layers_cards)
	var xray_pair: Array = _add_action_card(layers_cards, "Raio-X Subsolo [U]", "Inativo", "Exibe redes subterrâneas", Color("#45d9f2"), 158.0, xray_requested.emit)
	_xray_card_btn = xray_pair[0]
	_xray_card_sub = xray_pair[1]
	var time_pair: Array = _add_action_card(layers_cards, "Período [T]", "Tarde", "Alterna luz e clima", Color("#ffd27a"), 146.0, time_requested.emit)
	_time_card_sub = time_pair[1]
	var qual_pair: Array = _add_action_card(layers_cards, "Qualidade [F3]", "GT730", "Sombras e bloom HDR", Color("#9be0b5"), 146.0, quality_requested.emit)
	_qual_card_sub = qual_pair[1]
	var mute_pair: Array = _add_action_card(layers_cards, "Áudio [M]", "Ativo", "Efeitos sonoros do jogo", Color("#c6a4ff"), 146.0, mute_requested.emit)
	_mute_card_btn = mute_pair[0]
	_mute_card_sub = mute_pair[1]

	var ov_row := HBoxContainer.new()
	ov_row.add_theme_constant_override("separation", 5)
	layers_page.add_child(ov_row)
	_make_label(ov_row, "COBERTURA:", 10, Color("#8ccae0"))
	for item in OVERLAY_ITEMS:
		var ov_id: String = String(item["id"])
		var ov_lbl: String = String(item["label"])
		var ov_col: Color = item["color"]
		var ob := _make_text_btn(ov_row, ov_lbl, Vector2(0, 26), 10, func() -> void: _on_overlay_btn_pressed(ov_id))
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_overlay_btns[ov_id] = ob
		_overlay_colors[ov_id] = ov_col

	_submenu_pages["layers"] = layers_page

	var status_center := CenterContainer.new()
	status_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(status_center)

	var status_pill := PanelContainer.new()
	status_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.072, 0.105, 0.78), Color(0.36, 0.52, 0.66, 0.25), 12, 14, 3))
	status_center.add_child(status_pill)

	_status = _make_label(status_pill, "Cidade inicial carregada", 12, Color("#deedf6"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var dock_center := CenterContainer.new()
	dock_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(dock_center)

	var dock := PanelContainer.new()
	dock.name = "BottomDock"
	dock.add_theme_stylebox_override("panel", _make_panel_style(COL_PANEL_BG, COL_BORDER, 12, 10, 8))
	dock_center.add_child(dock)

	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 7)
	dock.add_child(dock_row)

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
		var sb := _make_text_btn(spd_row, String(s_pair[0]), Vector2(26, 24), 11, _on_speed_btn.bind(int(s_pair[1])))
		_speed_btns.append(sb)

	var rci_row := HBoxContainer.new()
	rci_row.add_theme_constant_override("separation", 5)
	rci_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_child(rci_row)
	_r_bar = _build_vertical_rci(rci_row, "R", Color("#4cd964"), "Demanda Residencial")
	_c_bar = _build_vertical_rci(rci_row, "C", Color("#3ba8ff"), "Demanda Comercial")
	_i_bar = _build_vertical_rci(rci_row, "I", Color("#f5a623"), "Demanda Industrial / Serviços")

	dock_row.add_child(_make_vsep(36.0))

	var inspect_btn := _make_text_btn(dock_row, "⌖ Explorar", Vector2(82, 38), 11, func() -> void: _select("inspect"))
	_tool_btns["inspect"] = inspect_btn

	_add_cat_button(dock_row, "roads", "Vias", 58.0)
	_add_cat_button(dock_row, "zones", "Zonas", 64.0)
	_add_cat_button(dock_row, "industry", "Materiais", 84.0)
	_add_cat_button(dock_row, "networks", "Redes", 64.0)
	_add_cat_button(dock_row, "services", "Serviços", 78.0)
	if get_viewport().get_visible_rect().size.x >= 1370.0:
		var gov_btn := _make_text_btn(dock_row, "▥ Governo", Vector2(88, 38), 11, government_requested.emit)
		_apply_btn_style(gov_btn, _style_compact_norm, _style_compact_hov, Color("#e5c987"))
	_add_cat_button(dock_row, "layers", "Camadas", 80.0)

	var expand_btn := _make_text_btn(dock_row, "Áreas [7]", Vector2(72, 38), 11, func() -> void: _select("expand"))
	_tool_btns["expand"] = expand_btn
	_tool_accents["expand"] = Color("#38d39f")

	dock_row.add_child(_make_vsep(36.0))

	var cash_box := VBoxContainer.new()
	cash_box.add_theme_constant_override("separation", 0)
	cash_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cash_box.custom_minimum_size = Vector2(92, 0)
	dock_row.add_child(cash_box)

	_funds_lbl = _make_label(cash_box, "R$ 0 mil", 13, COL_TEXT)
	_funds_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_net_lbl = _make_label(cash_box, "+0", 11, COL_GOOD)
	_net_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var bulldoze_btn := _make_text_btn(dock_row, "⌫ Demolir", Vector2(80, 38), 11, func() -> void: _select("bulldoze"))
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
	var b := _make_text_btn(parent, "%s ▴" % base_label, Vector2(width, 38), 11, _toggle_menu.bind(menu_id))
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
	pad.add_theme_constant_override("margin_left", 9)
	pad.add_theme_constant_override("margin_right", 9)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	inner.add_child(pad)

	var txt := VBoxContainer.new()
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt.add_theme_constant_override("separation", 2)
	pad.add_child(txt)

	var t_lbl := _make_label(txt, title, 12, COL_TEXT)
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s_lbl := _make_label(txt, subtitle, 10, accent.lightened(0.25))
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
	_inspector_panel.anchor_top = 0.0
	_inspector_panel.anchor_bottom = 0.0
	_inspector_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_inspector_panel.offset_left = -325.0
	_inspector_panel.offset_right = -12.0
	_inspector_panel.offset_top = 62.0
	_inspector_panel.visible = false
	_inspector_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SUBMENU_BG, Color(0.26, 0.72, 0.62, 0.48), 10, 14, 12))
	root.add_child(_inspector_panel)

	var iv := VBoxContainer.new()
	iv.custom_minimum_size = Vector2(280, 0)
	iv.add_theme_constant_override("separation", 8)
	_inspector_panel.add_child(iv)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	iv.add_child(hdr)
	_insp_title = _make_label(hdr, "Lote", 13, COL_TEXT)
	_insp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close_btn := _make_text_btn(hdr, "×", Vector2(26, 24), 13, hide_inspector)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_apply_btn_style(close_btn, _make_btn_style(Color(0.12, 0.17, 0.23, 0.7), Color(0.38, 0.54, 0.68, 0.2), 5, 4, 0), _style_btn_hover, COL_MUTED)

	_insp_body = _make_label(iv, "", 12, Color("#bdd3e1"))
	_insp_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Bloco de emergencia (assalto / incendio no lote inspecionado)
	_insp_incident_box = VBoxContainer.new()
	_insp_incident_box.visible = false
	_insp_incident_box.add_theme_constant_override("separation", 5)
	iv.add_child(_insp_incident_box)
	_insp_incident_lbl = _make_label(_insp_incident_box, "", 12, COL_WARN)
	_insp_incident_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_dispatch_btn = _make_text_btn(_insp_incident_box, "Despachar Equipe", Vector2(0, 30), 12, _on_insp_dispatch)
	_insp_dispatch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn_style(_insp_dispatch_btn, _style_btn_warn, _style_btn_warn_hover, Color("#fff5dc"))

	# Bloco do Mercado de Materiais (visivel no Deposito de Materiais)
	_insp_market_box = VBoxContainer.new()
	_insp_market_box.visible = false
	_insp_market_box.add_theme_constant_override("separation", 5)
	iv.add_child(_insp_market_box)
	_insp_market_lbl = _make_label(_insp_market_box, "MERCADO DE MATERIAIS", 11, Color("#f6c563"))
	_insp_market_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var buy_row := HBoxContainer.new()
	buy_row.add_theme_constant_override("separation", 6)
	_insp_market_box.add_child(buy_row)
	_insp_buy25_btn = _make_text_btn(buy_row, "Comprar +25t", Vector2(0, 28), 11, func() -> void: buy_materials_requested.emit(25))
	_insp_buy25_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_buy100_btn = _make_text_btn(buy_row, "Comprar +100t", Vector2(0, 28), 11, func() -> void: buy_materials_requested.emit(100))
	_insp_buy100_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var sell_row := HBoxContainer.new()
	sell_row.add_theme_constant_override("separation", 6)
	_insp_market_box.add_child(sell_row)
	_insp_sell25_btn = _make_text_btn(sell_row, "Vender -25t", Vector2(0, 28), 11, func() -> void: sell_materials_requested.emit(25))
	_insp_sell25_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn_style(_insp_sell25_btn, _style_btn_warn, _style_btn_warn_hover, Color("#fff2cc"))
	_insp_sell100_btn = _make_text_btn(sell_row, "Vender -100t", Vector2(0, 28), 11, func() -> void: sell_materials_requested.emit(100))
	_insp_sell100_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn_style(_insp_sell100_btn, _style_btn_warn, _style_btn_warn_hover, Color("#fff2cc"))

	_insp_lot_row = HBoxContainer.new()
	_insp_lot_row.add_theme_constant_override("separation", 8)
	iv.add_child(_insp_lot_row)

	_insp_up_btn = _make_text_btn(_insp_lot_row, "Evoluir", Vector2(0, 30), 11, _on_insp_upgrade)
	_insp_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn_style(_insp_up_btn, _style_btn_active, _make_btn_style(Color(0.14, 0.39, 0.40, 0.96), COL_ACTIVE_BORDER, 7), COL_TEXT)

	var del_btn := _make_text_btn(_insp_lot_row, "Demolir", Vector2(82, 30), 11, _on_insp_demolish)
	_apply_btn_style(del_btn, _style_btn_danger, _style_btn_danger_hover, Color("#ffd7d4"))

	_insp_buy_btn = _make_text_btn(iv, "Comprar Área", Vector2(0, 34), 12, func() -> void: buy_tile_requested.emit())
	_insp_buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_buy_btn.visible = false
	_apply_btn_style(_insp_buy_btn, _style_btn_active, _make_btn_style(Color(0.14, 0.39, 0.40, 0.96), COL_ACTIVE_BORDER, 7), COL_TEXT)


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
	if get_viewport().get_visible_rect().size.x >= 1330.0 and get_viewport().get_visible_rect().size.y >= 720.0:
		cam_panel.offset_left = -305.0
		cam_panel.offset_right = -262.0
		cam_panel.offset_top = -270.0
		cam_panel.offset_bottom = -95.0
	cam_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.082, 0.118, 0.89), COL_BORDER, 10, 5, 5))
	root.add_child(cam_panel)

	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_panel.add_child(actions)

	_make_text_btn(actions, "+", Vector2(34, 34), 15, func() -> void: zoom_requested.emit(-24.0))
	_make_text_btn(actions, "-", Vector2(34, 34), 15, func() -> void: zoom_requested.emit(24.0))
	_make_text_btn(actions, "<", Vector2(34, 34), 13, func() -> void: rotate_requested.emit(Vector2(65, 0)))
	_make_text_btn(actions, ">", Vector2(34, 34), 13, func() -> void: rotate_requested.emit(Vector2(-65, 0)))


func _on_overlay_btn_pressed(mode: String) -> void:
	var next_mode: String = "" if (not mode.is_empty() and mode == _current_overlay) else mode
	set_overlay_mode(next_mode)
	coverage_overlay_requested.emit(next_mode)


func set_overlay_mode(mode: String) -> void:
	_current_overlay = mode
	_refresh_overlay_styles()


func _refresh_overlay_styles() -> void:
	for key_raw in _overlay_btns.keys():
		var ov_id: String = String(key_raw)
		var btn: Button = _overlay_btns[ov_id]
		var col: Color = _overlay_colors[ov_id]
		if ov_id == _current_overlay and not ov_id.is_empty():
			var st := _make_btn_style(Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.94), col, 6, 6, 4)
			_apply_btn_style(btn, st, st, COL_TEXT)
		elif ov_id.is_empty() and _current_overlay.is_empty():
			_apply_btn_style(btn, _style_btn_active, _style_btn_active, COL_TEXT)
		else:
			_apply_btn_style(btn, _style_compact_norm, _style_compact_hov, col.lightened(0.2))

	for zone_raw in _b_srv_btns.keys():
		var z_id: String = String(zone_raw)
		var s_btn: Button = _b_srv_btns[z_id]
		var active: bool = (z_id == _current_overlay)
		if active:
			_apply_btn_style(s_btn, _style_btn_active, _style_btn_active, COL_GOOD)
		else:
			_apply_btn_style(s_btn, _style_compact_norm, _style_compact_hov, Color("#c8deea"))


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


func _on_insp_dispatch() -> void:
	if _insp_incident_id >= 0:
		dispatch_incident_requested.emit(_insp_incident_id)


func select_tool(tool: String) -> void:
	_select(tool)


func _select(tool: String) -> void:
	_current_tool = tool
	if tool == "inspect" or tool == "bulldoze" or tool == "expand":
		_set_open_menu("")
	elif TOOL_CATEGORY.has(tool):
		_set_open_menu(String(TOOL_CATEGORY[tool]))
	else:
		_refresh_nav_styles()
	tool_changed.emit(tool)


func update_mission_preview(board: Array[Dictionary]) -> void:
	if _command_ui != null:
		_command_ui.update_missions(board)


func update_city_minimap(profiles: Array[Dictionary], lots: Array[Dictionary]) -> void:
	if _command_ui != null:
		_command_ui.update_minimap(profiles, lots)


func set_status(message: String) -> void:
	if _status != null:
		_status.text = message


func update_incidents(incidents: Array[Dictionary]) -> void:
	if _command_ui != null:
		_command_ui.update_incidents(incidents)
	if _alerts_box == null:
		return
	for child in _alerts_box.get_children():
		_alerts_box.remove_child(child)
		child.queue_free()

	for inc in incidents:
		var is_fire: bool = String(inc.get("type", "fire")) == "fire"
		var covered: bool = bool(inc.get("covered", false))
		var inc_id: int = int(inc.get("id", -1))
		var cost_k: int = int(int(inc.get("resolve_cost", 2000)) / 1000)

		var panel := PanelContainer.new()
		var border_col: Color = Color("#ff5b4a") if is_fire else Color("#4e9bff")
		panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.08, 0.09, 0.92), border_col, 8, 10, 6))
		_alerts_box.add_child(panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel.add_child(row)

		var lbl_txt: String
		if covered:
			var rem_auto: int = maxi(1, int(ceilf(float(inc.get("auto_timer", 4.0)))))
			lbl_txt = "%s • equipe a caminho (%ds)" % [String(inc.get("title", "Ocorrência")), rem_auto]
		else:
			var rem: int = maxi(0, int(ceilf(float(inc.get("timer", 20.0)))))
			lbl_txt = "%s • SEM cobertura • %ds" % [String(inc.get("title", "Ocorrência")), rem]

		_make_label(row, lbl_txt, 11, Color("#ffe9d6") if not covered else COL_GOOD)

		if not covered:
			var act_btn := _make_text_btn(row, "Atender (R$ %dk)" % cost_k, Vector2(106, 24), 10, func() -> void: dispatch_incident_requested.emit(inc_id))
			_apply_btn_style(act_btn, _style_btn_danger if is_fire else _style_btn_warn, _style_btn_danger_hover if is_fire else _style_btn_warn_hover, COL_TEXT)


func update_simulation(snap: Dictionary, time_label: String, high_quality: bool, xray: bool, audio_muted: bool = false) -> void:
	if _command_ui != null:
		_command_ui.update_city(snap)
	if _pop_lbl != null:
		_pop_lbl.text = "Pop %d • Nv%d" % [int(snap.get("population", 0)), int(snap.get("city_level", 1))]
	if _emp_lbl != null:
		_emp_lbl.text = "Emp %d" % int(snap.get("jobs", 0))
	if _mw_lbl != null:
		var mw_d: int = int(snap.get("power_demand", 0))
		var mw_s: int = int(snap.get("power_supply", 0))
		_mw_lbl.text = "MW %d/%d" % [mw_d, mw_s]
		_mw_lbl.tooltip_text = "Energia: %s\nDemanda: %d / Oferta: %d MW" % [
			"Contrato mensal pago" if bool(snap.get("power_contracted", true)) else "Geração própria",
			mw_d, mw_s
		]
		_mw_lbl.add_theme_color_override("font_color", COL_BAD if mw_d > mw_s else COL_WARN)
	if _h2o_lbl != null:
		var h2o_d: int = int(snap.get("water_demand", 0))
		var h2o_s: int = int(snap.get("water_supply", 0))
		_h2o_lbl.text = "H2O %d/%d" % [h2o_d, h2o_s]
		_h2o_lbl.tooltip_text = "Água: %s\nDemanda: %d / Oferta: %d un.\nEsgoto: %d/%d un. (%.0f%% atendido)" % [
			"Contrato mensal pago" if bool(snap.get("water_contracted", true)) else "Tratamento próprio",
			h2o_d, h2o_s,
			int(snap.get("sewer_demand", 0)), int(snap.get("sewer_supply", 0)),
			float(snap.get("utility_coverage", {}).get("sewer", 1.0)) * 100.0
		]
		_h2o_lbl.add_theme_color_override("font_color", COL_BAD if h2o_d > h2o_s else Color("#8ed6ff"))
	if _mat_lbl != null:
		var mat_cur: int = int(snap.get("materials", 0))
		var mat_cap: int = int(snap.get("materials_cap", 250))
		var mat_prod: int = int(snap.get("materials_prod", 0))
		_mat_lbl.text = "Mat %d/%d" % [mat_cur, mat_cap]
		_mat_lbl.add_theme_color_override("font_color", COL_BAD if mat_cur < 20 else Color("#f6b26b"))
		_mat_lbl.tooltip_text = "Materiais: %d / %d t (+%dt/mês)\nEducação: %d%% • Saúde: %d%% • Segurança: %d%% • Bombeiros: %d%%\n5G: %d%% • Transporte: %d%% • Parques: %d%%\nImpostos: %d%%" % [
			mat_cur, mat_cap, mat_prod,
			int(snap.get("education_pct", 0)),
			int(snap.get("health_pct", 0)),
			int(snap.get("safety_pct", 0)),
			int(snap.get("fire_cov_pct", 0)),
			int(snap.get("telecom_pct", 0)),
			int(snap.get("transit_pct", 0)),
			int(snap.get("park_pct", 0)),
			int(snap.get("tax_rate", 9)),
		]
	if _happy_lbl != null:
		var hap: int = int(snap.get("happiness", 80))
		_happy_lbl.text = "%d%%" % hap
		var hap_col: Color = COL_GOOD if hap >= 75 else (COL_WARN if hap >= 45 else COL_BAD)
		_happy_lbl.add_theme_color_override("font_color", hap_col)
	if _funds_lbl != null:
		_funds_lbl.text = "R$ %d mil" % int(int(snap.get("funds", 0)) / 1000)
	if _net_lbl != null:
		var net: int = int(snap.get("net", 0))
		var sign_s: String = "+" if net >= 0 else ""
		_net_lbl.text = "%s%s" % [sign_s, _fmt_int(net)]
		_net_lbl.add_theme_color_override("font_color", COL_GOOD if net >= 0 else COL_BAD)
	if _date_lbl != null:
		_date_lbl.text = "%02d/%d" % [int(snap.get("month", 1)), int(snap.get("year", 2026))]
	if _r_bar != null:
		var dr: float = float(snap.get("demand_r", 0.5)) * 100.0
		var dc: float = float(snap.get("demand_c", 0.5)) * 100.0
		var di: float = float(snap.get("demand_i", 0.5)) * 100.0
		_r_bar.value = dr
		_c_bar.value = dc
		_i_bar.value = di
		_r_bar.tooltip_text = "Demanda Residencial: %d%%" % int(roundf(dr))
		_c_bar.tooltip_text = "Demanda Comercial: %d%%" % int(roundf(dc))
		_i_bar.tooltip_text = "Demanda Infra / Serviços: %d%%" % int(roundf(di))

	_update_budget_panel(snap)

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
		_apply_btn_style(_xray_card_btn, _style_btn_active if xray else _style_btn_normal, _style_btn_active if xray else _style_btn_hover, COL_TEXT)
	if _mute_card_sub != null:
		_mute_card_sub.text = "Mudo" if audio_muted else "Ativo"
	if _mute_card_btn != null:
		_apply_btn_style(_mute_card_btn, _style_btn_danger if audio_muted else _style_btn_normal, _style_btn_danger_hover if audio_muted else _style_btn_hover, COL_TEXT)

	var spd: int = int(snap.get("speed", 1))
	for i in range(_speed_btns.size()):
		var sb: Button = _speed_btns[i]
		if i == spd:
			_apply_btn_style(sb, _style_btn_active, _style_btn_active, COL_GOOD)
		else:
			_apply_btn_style(sb, _style_btn_normal, _style_btn_hover, Color("#cfe0ec"))


func _update_budget_panel(snap: Dictionary) -> void:
	if _budget_panel == null:
		return
	var budget: Dictionary = snap.get("budget", {})
	var counts: Dictionary = snap.get("service_counts", {})

	for key_raw in _b_inc_labels.keys():
		var k: String = String(key_raw)
		var lbl: Label = _b_inc_labels[k]
		lbl.text = "R$ %s" % _fmt_int(int(budget.get(k, 0)))

	for key_raw in _b_up_labels.keys():
		var k: String = String(key_raw)
		var lbl: Label = _b_up_labels[k]
		lbl.text = "-R$ %s" % _fmt_int(int(budget.get(k, 0)))

	var inc_tot: int = int(snap.get("income", 0))
	var up_tot: int = int(snap.get("upkeep", 0))
	var net_tot: int = int(snap.get("net", 0))
	_b_inc_total.text = "R$ %s" % _fmt_int(inc_tot)
	_b_up_total.text = "-R$ %s" % _fmt_int(up_tot)
	_b_net_lbl.text = "%sR$ %s" % ["+" if net_tot >= 0 else "", _fmt_int(net_tot)]
	_b_net_lbl.add_theme_color_override("font_color", COL_GOOD if net_tot >= 0 else COL_BAD)

	var tax: int = int(snap.get("tax_rate", 9))
	_updating_tax_ui = true
	_b_tax_slider.value = float(tax)
	_b_tax_lbl.text = "IMPOSTOS: %d%%" % tax
	_updating_tax_ui = false

	var hap_d: int = int(snap.get("tax_happiness_delta", 0))
	var hap_sign: String = "+" if hap_d > 0 else ""
	_b_tax_effect_lbl.text = "Receita %s • Demanda %s • Humor %s%d • Mult. global +%d%%" % [
		_fmt_signed_pct(int(snap.get("tax_income_pct", 0))),
		_fmt_signed_pct(int(snap.get("tax_demand_pct", 0))),
		hap_sign,
		hap_d,
		int(budget.get("global_mult_pct", 0)),
	]
	_b_tax_effect_lbl.add_theme_color_override("font_color", COL_GOOD if hap_d > 0 else (COL_MUTED if hap_d == 0 else COL_WARN))

	for def in SERVICE_BAR_DEFS:
		var k: String = String(def["key"])
		var z: String = String(def["zone"])
		var pct: int = int(snap.get(k, 0))
		var bar: ProgressBar = _b_srv_bars[k]
		var pct_l: Label = _b_srv_pcts[k]
		var cnt_l: Label = _b_srv_cnts[z]
		bar.value = float(pct)
		pct_l.text = "%d%%" % pct
		cnt_l.text = "x%d" % int(counts.get(z, 0))

	_b_footer_lbl.text = "Fábricas: %d • Depósitos: %d • Usinas: %d • ETA: %d • ETE: %d\nPref.: %d • Materiais: %d/%dt (+%dt/mês)" % [
		int(counts.get("factory", 0)),
		int(counts.get("materials_depot", 0)),
		int(counts.get("power_plant", 0)),
		int(counts.get("water_plant", 0)),
		int(counts.get("sewage_plant", 0)),
		int(counts.get("city_hall", 0)),
		int(snap.get("materials", 0)),
		int(snap.get("materials_cap", 250)),
		int(snap.get("materials_prod", 0)),
	]


func show_inspector(lot_idx: int, title: String, details: String, upgrade_label: String = "Evoluir", can_upgrade: bool = true) -> void:
	_insp_lot_idx = lot_idx
	if _insp_title != null:
		_insp_title.text = title
	if _insp_body != null:
		_insp_body.text = details
	if _insp_up_btn != null:
		_insp_up_btn.text = upgrade_label
		_insp_up_btn.disabled = not can_upgrade
	if _insp_lot_row != null:
		_insp_lot_row.visible = true
	if _insp_buy_btn != null:
		_insp_buy_btn.visible = false
	if _insp_market_box != null:
		_insp_market_box.visible = false
	if _insp_incident_box != null:
		_insp_incident_box.visible = false
	_insp_incident_id = -1
	if _inspector_panel != null:
		_inspector_panel.visible = true


func show_market_controls(buy_unit: int, sell_unit: int, stock: int, cap: int, funds: int) -> void:
	if _insp_market_box == null:
		return
	_insp_market_box.visible = true
	_insp_market_lbl.text = "MERCADO • Compra R$ %d/t | Venda R$ %d/t" % [buy_unit, sell_unit]
	var free_s: int = cap - stock
	_insp_buy25_btn.disabled = free_s <= 0 or funds < buy_unit
	_insp_buy100_btn.disabled = free_s <= 0 or funds < buy_unit * 25
	_insp_sell25_btn.disabled = stock <= 0
	_insp_sell100_btn.disabled = stock <= 0


func hide_market_controls() -> void:
	if _insp_market_box != null:
		_insp_market_box.visible = false


func show_incident_action(incident_id: int, label_text: String, btn_text: String, show_btn: bool, can_afford: bool) -> void:
	if _insp_incident_box == null:
		return
	_insp_incident_id = incident_id
	_insp_incident_box.visible = true
	_insp_incident_lbl.text = label_text
	_insp_dispatch_btn.visible = show_btn
	_insp_dispatch_btn.text = btn_text
	_insp_dispatch_btn.disabled = not can_afford


func hide_incident_action() -> void:
	_insp_incident_id = -1
	if _insp_incident_box != null:
		_insp_incident_box.visible = false


func show_tile_inspector(title: String, details: String, buy_label: String, can_buy: bool) -> void:
	_insp_lot_idx = -1
	_insp_incident_id = -1
	if _insp_title != null:
		_insp_title.text = title
	if _insp_body != null:
		_insp_body.text = details
	if _insp_lot_row != null:
		_insp_lot_row.visible = false
	if _insp_market_box != null:
		_insp_market_box.visible = false
	if _insp_incident_box != null:
		_insp_incident_box.visible = false
	if _insp_buy_btn != null:
		_insp_buy_btn.visible = true
		_insp_buy_btn.text = buy_label
		_insp_buy_btn.disabled = not can_buy
	if _inspector_panel != null:
		_inspector_panel.visible = true


func hide_inspector() -> void:
	_insp_lot_idx = -1
	_insp_incident_id = -1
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