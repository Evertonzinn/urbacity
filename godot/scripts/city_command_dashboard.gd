extends Control
## Sobreposição leve de comando. Não altera o mundo, terreno ou câmera.
signal missions_requested()
signal government_requested()
signal market_requested()

const INK := Color("#10202b")
const EDGE := Color("#287a73")
const GOLD := Color("#e7c777")
const GOOD := Color("#60dfb3")
const MUTED := Color("#a6bac6")
var _snapshot: Dictionary = {}
var _board: Array[Dictionary] = []
var _incidents: Array[Dictionary] = []
var _frame: PanelContainer
var _collapse_button: Button
var _collapsed := false
var _title: Label
var _level: Label
var _progress: ProgressBar
var _mission_name: Label
var _mission_desc: Label
var _goals: VBoxContainer
var _alerts_count: Label
var _alerts_rows: VBoxContainer
var _stats: Dictionary = {}
var _minimap: Control
var _map_roads: Array[Dictionary] = []
var _map_lots: Array[Dictionary] = []
var _last_mission_sig := ""
var _last_alert_sig := ""

func _panel_style(bg: Color = INK, edge: Color = EDGE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(11)
	style.content_margin_left = 11
	style.content_margin_right = 11
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style

func _label(parent: Node, content: String, font_size: int = 11, color: Color = Color("#eef8fa")) -> Label:
	var value := Label.new()
	value.text = content
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.add_theme_font_size_override("font_size", font_size)
	value.add_theme_color_override("font_color", color)
	parent.add_child(value)
	return value

func _section(parent: Node, heading: String, accent: Color = EDGE) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _panel_style(Color("#102530"), accent))
	parent.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	frame.add_child(body)
	_label(body, heading, 13, Color("#f2ebd3"))
	return body

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_left()
	_build_collapse_button()
	_build_minimap()
	get_viewport().size_changed.connect(_adjust_layout)
	_adjust_layout()

func _build_left() -> void:
	_frame = PanelContainer.new()
	_frame.name = "CityDashboard"
	_frame.anchor_left = 0.0
	_frame.anchor_right = 0.0
	_frame.anchor_top = 0.0
	_frame.anchor_bottom = 1.0
	_frame.offset_left = 10.0
	_frame.offset_right = 308.0
	_frame.offset_top = 59.0
	_frame.offset_bottom = -103.0
	_frame.add_theme_stylebox_override("panel", _panel_style(Color("#071823", 0.90), Color("#237f77")))
	add_child(_frame)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	scroll.add_child(body)

	var identity := _section(body, "◆  PREFEITURA", Color("#399a80"))
	_title = _label(identity, "Sua cidade", 15, GOLD)
	_level = _label(identity, "Nível urbano 1", 11, MUTED)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 9
	_progress.max_value = 100
	_progress.show_percentage = false
	identity.add_child(_progress)

	var quick_actions := HBoxContainer.new()
	quick_actions.add_theme_constant_override("separation", 6)
	body.add_child(quick_actions)
	var government := Button.new()
	government.text = "▥ Governo"
	government.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	government.custom_minimum_size.y = 32
	government.add_theme_stylebox_override("normal", _panel_style(Color("#23302b"), GOLD))
	government.pressed.connect(func() -> void: government_requested.emit())
	quick_actions.add_child(government)
	var market := Button.new()
	market.text = "◈ Mercado"
	market.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	market.custom_minimum_size.y = 32
	market.add_theme_stylebox_override("normal", _panel_style(Color("#133139"), Color("#4bbab7")))
	market.pressed.connect(func() -> void: market_requested.emit())
	quick_actions.add_child(market)

	var mission := _section(body, "◎  MISSÃO ATIVA", Color("#48b9a5"))
	_mission_name = _label(mission, "Fundação urbana", 14, Color.WHITE)
	_mission_desc = _label(mission, "", 10, MUTED)
	_goals = VBoxContainer.new()
	_goals.add_theme_constant_override("separation", 4)
	mission.add_child(_goals)
	var mission_button := Button.new()
	mission_button.text = "Abrir Diário do Prefeito  ›"
	mission_button.custom_minimum_size.y = 32
	mission_button.add_theme_stylebox_override("normal", _panel_style(Color("#263427"), GOLD))
	mission_button.add_theme_color_override("font_color", GOLD)
	mission_button.pressed.connect(func() -> void: missions_requested.emit())
	mission.add_child(mission_button)

	var alerts := _section(body, "△  ALERTAS", Color("#9c7850"))
	_alerts_count = _label(alerts, "Nenhuma ocorrência ativa", 10, MUTED)
	_alerts_rows = VBoxContainer.new()
	_alerts_rows.add_theme_constant_override("separation", 4)
	alerts.add_child(_alerts_rows)

	var summary := _section(body, "▥  RESUMO DA CIDADE")
	for entry in [
		["population", "Moradores"],
		["jobs", "Empregos"],
		["happiness", "Felicidade"],
		["income", "Receita/mês"],
		["upkeep", "Despesa/mês"],
		["net", "Resultado/mês"]
	]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 5)
		summary.add_child(line)
		var key := String(entry[0])
		var caption := _label(line, String(entry[1]), 10, MUTED)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.clip_text = true
		var value := _label(line, "—", 10, Color("#eef6f1"))
		value.custom_minimum_size = Vector2(112.0, 20.0)
		value.size_flags_horizontal = Control.SIZE_SHRINK_END
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.tooltip_text = String(entry[1])
		_stats[key] = value

func _build_collapse_button() -> void:
	_collapse_button = Button.new()
	_collapse_button.name = "CollapseCityPanel"
	_collapse_button.text = "◀"
	_collapse_button.anchor_left = 0.0
	_collapse_button.anchor_right = 0.0
	_collapse_button.anchor_top = 0.0
	_collapse_button.anchor_bottom = 0.0
	_collapse_button.offset_top = 62.0
	_collapse_button.offset_bottom = 95.0
	_collapse_button.focus_mode = Control.FOCUS_NONE
	_collapse_button.add_theme_stylebox_override("normal",
			_panel_style(Color("#09302b", 0.98), Color("#5acbab")))
	_collapse_button.add_theme_color_override("font_color", GOLD)
	_collapse_button.pressed.connect(toggle_sidebar)
	add_child(_collapse_button)


func toggle_sidebar() -> void:
	_collapsed = not _collapsed
	_adjust_layout()


func is_sidebar_collapsed() -> bool:
	return _collapsed


func _build_minimap() -> void:
	# Minimap esquemático do mundo existente, sem câmera secundária nem render extra.
	_minimap = Control.new()
	_minimap.name = "CityMinimap"
	_minimap.anchor_left = 1.0
	_minimap.anchor_right = 1.0
	_minimap.anchor_top = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.offset_left = -252.0
	_minimap.offset_right = -10.0
	_minimap.offset_top = -270.0
	_minimap.offset_bottom = -95.0
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	add_child(_minimap)

func _adjust_layout() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var has_room := viewport.x >= 1000.0 and viewport.y >= 580.0
	_frame.visible = has_room and not _collapsed
	_collapse_button.visible = has_room
	if _collapsed:
		_collapse_button.text = "▶ Cidade"
		_collapse_button.offset_left = 10.0
		_collapse_button.offset_right = 112.0
	else:
		_collapse_button.text = "◀"
		_collapse_button.offset_left = 275.0
		_collapse_button.offset_right = 313.0
	_minimap.visible = viewport.x >= 1330.0 and viewport.y >= 720.0

func update_city(snap: Dictionary) -> void:
	_snapshot = snap
	if _title == null:
		return
	_title.text = "URBARYS • SUA CIDADE"
	var level := int(snap.get("city_level", 1))
	_level.text = "Nível %d  •  População %d" % [level, int(snap.get("population", 0))]
	var thresholds := [0, 200, 500, 1000, 1800, 3000, 4500, 6500, 9000, 12000]
	if level >= thresholds.size():
		_progress.value = 100.0
	else:
		var current := int(snap.get("population", 0))
		var low := int(thresholds[level - 1])
		var high := int(thresholds[level])
		_progress.value = clampf(float(current - low) / maxf(float(high - low), 1.0) * 100.0, 0, 100)
	var values := {
		"population": "%d" % int(snap.get("population", 0)),
		"jobs": "%d" % int(snap.get("jobs", 0)),
		"happiness": "%d%%" % int(snap.get("happiness", 0)),
		"income": "R$ %d" % int(snap.get("income", 0)),
		"upkeep": "R$ %d" % int(snap.get("upkeep", 0)),
		"net": "%+d" % int(snap.get("net", 0))
	}
	for key in values:
		(_stats[key] as Label).text = String(values[key])
	(_stats["net"] as Label).add_theme_color_override("font_color", GOOD if int(snap.get("net", 0)) >= 0 else Color("#ff8880"))
	_refresh_alerts()

func update_missions(board: Array[Dictionary]) -> void:
	var signature := JSON.stringify(board)
	if _last_mission_sig == signature:
		return
	_last_mission_sig = signature
	_board = board
	if _mission_name == null:
		return
	var mission: Dictionary = {}
	for item in board:
		if String(item.get("state", "")) == "ready":
			mission = item
			break
	if mission.is_empty():
		for item in board:
			if String(item.get("state", "")) == "active":
				mission = item
				break
	_mission_name.text = "Todas as missões concluídas" if mission.is_empty() else String(mission["title"])
	_mission_desc.text = "" if mission.is_empty() else String(mission["desc"])
	for child in _goals.get_children():
		_goals.remove_child(child)
		child.queue_free()
	if mission.is_empty():
		return
	for goal in mission["progress"]:
		var label := _label(_goals, "%s  %s  %d/%d" % [
			"✓" if bool(goal["ok"]) else "○", String(goal["label"]),
			mini(int(goal["current"]), int(goal["target"])), int(goal["target"])
		], 10, GOOD if bool(goal["ok"]) else MUTED)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_incidents(incidents: Array[Dictionary]) -> void:
	_incidents = incidents
	_refresh_alerts()

func _refresh_alerts() -> void:
	if _alerts_rows == null:
		return
	var state_sig := JSON.stringify([_incidents,
		int(_snapshot.get("power_demand", 0)),
		int(_snapshot.get("power_supply", 0)),
		int(_snapshot.get("water_demand", 0)),
		int(_snapshot.get("water_supply", 0))])
	if state_sig == _last_alert_sig:
		return
	_last_alert_sig = state_sig
	for child in _alerts_rows.get_children():
		_alerts_rows.remove_child(child)
		child.queue_free()
	var warnings: Array[String] = []
	for inc in _incidents:
		warnings.append(String(inc.get("title", "Ocorrência urbana")))
	var power: float = float(_snapshot.get("power_demand", 0)) / maxf(float(_snapshot.get("power_supply", 1)), 1.0)
	var water: float = float(_snapshot.get("water_demand", 0)) / maxf(float(_snapshot.get("water_supply", 1)), 1.0)
	if power > 0.95:
		warnings.append("Reserva elétrica baixa")
	if water > 0.95:
		warnings.append("Abastecimento sob pressão")
	_alerts_count.text = "Nenhum alerta ativo" if warnings.is_empty() else "%d alertas da cidade" % warnings.size()
	for i in range(mini(warnings.size(), 4)):
		_label(_alerts_rows, "⚠  " + warnings[i], 10, Color("#f5bf7b"))

func update_minimap(road_profiles: Array[Dictionary], lots: Array[Dictionary]) -> void:
	_map_roads = road_profiles
	_map_lots = lots
	if _minimap != null:
		_minimap.queue_redraw()

func _draw_minimap() -> void:
	var rect := Rect2(Vector2.ZERO, _minimap.size)
	_minimap.draw_rect(rect, Color("#071722"), true)
	_minimap.draw_rect(rect, Color("#276e70"), false, 1.5)
	_minimap.draw_string(ThemeDB.fallback_font, Vector2(12, 20), "MAPA DA CIDADE",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GOLD)
	var bounds := Rect2(Vector2(-130, -130), Vector2(260, 260))
	var map_rect := Rect2(Vector2(10, 30), Vector2(rect.size.x - 20, rect.size.y - 39))
	for road in _map_roads:
		var a: Vector3 = road["from"]
		var b: Vector3 = road["to"]
		var start := Vector2(a.x, a.z)
		var finish := Vector2(b.x, b.z)
		var p := map_rect.position + (start - bounds.position) / bounds.size * map_rect.size
		var q := map_rect.position + (finish - bounds.position) / bounds.size * map_rect.size
		_minimap.draw_line(p, q, Color("#86bdac"), 1.8, true)
	for lot in _map_lots:
		var c: Vector2 = lot["center"]
		var p := map_rect.position + (c - bounds.position) / bounds.size * map_rect.size
		if map_rect.has_point(p):
			var z: String = String(lot.get("zone", ""))
			var tint := Color("#f3cb75") if z == "residential" else Color("#63bde3") if z == "commercial" else Color("#bc91e4")
			_minimap.draw_circle(p, 2.0, tint)
