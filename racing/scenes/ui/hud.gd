class_name RaceHUD
extends CanvasLayer
## HUD-ul cursei: tur, pozitie, item curent, bara de incarcare a drift-ului,
## countdown, mesaje si panoul de rezultate. Construit in cod (placeholder
## pana la un design real). CanvasLayer = strat desenat peste lume, care nu
## se misca cu camera.

signal restart_requested
signal menu_requested

var _lap_label: Label
var _pos_label: Label
var _countdown_label: Label
var _message_label: Label
var _item_swatch: ColorRect
var _item_label: Label
var _charge_bg: ColorRect
var _charge_fill: ColorRect
var _results_panel: PanelContainer
var _results_box: VBoxContainer
var _current_item: PowerupData = null
var _has_item_set: bool = false
var _touch: TouchControls
var _pause_button: Button
var _pause_panel: PanelContainer
var _settings: SettingsPanel

func _ready() -> void:
	# ALWAYS: HUD-ul functioneaza si cu jocul pe pauza (altfel butoanele
	# din meniul de pauza ar ingheta odata cu restul scenei).
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_touch = TouchControls.new()
	root.add_child(_touch)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.custom_minimum_size = Vector2(56, 56)
	_pause_button.position = Vector2(18, 10)
	_pause_button.add_theme_font_size_override("font_size", 22)
	_pause_button.pressed.connect(_open_pause)
	root.add_child(_pause_button)

	_lap_label = _make_label(30)
	_lap_label.position = Vector2(92, 20)
	root.add_child(_lap_label)

	_pos_label = _make_label(44)
	_pos_label.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_pos_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(_pos_label)

	# Slotul de item (centru-sus): culoare + nume.
	var item_row := HBoxContainer.new()
	item_row.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)
	item_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	item_row.add_theme_constant_override("separation", 10)
	root.add_child(item_row)
	_item_swatch = ColorRect.new()
	_item_swatch.custom_minimum_size = Vector2(34, 34)
	_item_swatch.color = Color(1, 1, 1, 0.15)
	item_row.add_child(_item_swatch)
	_item_label = _make_label(26)
	_item_label.text = "-"
	item_row.add_child(_item_label)

	# Bara de drift (centru-jos): se umple cat tii drift-ul; culoarea arata
	# nivelul de boost; rosu = esti pe punctul de backfire.
	_charge_bg = ColorRect.new()
	_charge_bg.custom_minimum_size = Vector2(260, 20)
	_charge_bg.color = Color(0, 0, 0, 0.45)
	_charge_bg.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 44)
	_charge_bg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_charge_bg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_charge_bg.visible = false
	root.add_child(_charge_bg)
	_charge_fill = ColorRect.new()
	_charge_fill.position = Vector2(3, 3)
	_charge_fill.size = Vector2(0, 14)
	_charge_bg.add_child(_charge_fill)

	_countdown_label = _make_label(120)
	_countdown_label.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_countdown_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_countdown_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(_countdown_label)

	_message_label = _make_label(42)
	_message_label.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_message_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_message_label.position += Vector2(0, 110)
	_message_label.modulate.a = 0.0
	root.add_child(_message_label)

	_build_results_panel(root)
	_build_pause_panel(root)

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.back_pressed.connect(func() -> void:
		_settings.visible = false
		_pause_panel.visible = true)
	root.add_child(_settings)

func _build_pause_panel(root: Control) -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause_panel.visible = false
	root.add_child(_pause_panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 28)
	_pause_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title := _make_label(38)
	title.text = "PAUZA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var resume := _make_button("CONTINUA")
	resume.pressed.connect(_close_pause)
	box.add_child(resume)
	var settings := _make_button("SETARI")
	settings.pressed.connect(func() -> void:
		_pause_panel.visible = false
		_settings.visible = true)
	box.add_child(settings)
	var restart := _make_button("RESTART")
	restart.pressed.connect(func() -> void:
		get_tree().paused = false
		restart_requested.emit())
	box.add_child(restart)
	var menu := _make_button("MENIU")
	menu.pressed.connect(func() -> void:
		get_tree().paused = false
		menu_requested.emit())
	box.add_child(menu)

func _open_pause() -> void:
	if _results_panel.visible:
		return
	get_tree().paused = true
	GameState.reset_touch() # altfel virajul "ramane apasat" peste pauza
	_touch.visible = false
	_pause_button.visible = false
	_pause_panel.visible = true

func _close_pause() -> void:
	get_tree().paused = false
	_touch.visible = true
	_pause_button.visible = true
	_pause_panel.visible = false
	_settings.visible = false

func _unhandled_input(event: InputEvent) -> void:
	# ESC (ui_cancel) comuta pauza — util pe desktop in timpul dezvoltarii.
	if event.is_action_pressed("ui_cancel"):
		if _pause_panel.visible or _settings.visible:
			_close_pause()
		elif not _results_panel.visible:
			_open_pause()

func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("outline_size", 8)
	return label

func _build_results_panel(root: Control) -> void:
	_results_panel = PanelContainer.new()
	_results_panel.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_results_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_results_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_results_panel.visible = false
	root.add_child(_results_panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 28)
	_results_panel.add_child(margin)

	_results_box = VBoxContainer.new()
	_results_box.add_theme_constant_override("separation", 10)
	margin.add_child(_results_box)

# ------------------------------------------------------------------ API

func set_lap(lap: int, total: int) -> void:
	_lap_label.text = "TUR %d/%d" % [lap, total]

func set_race_position(pos: int, total: int) -> void:
	_pos_label.text = "%d/%d" % [pos, total]

func set_item(item: PowerupData) -> void:
	if _has_item_set and item == _current_item:
		return
	_current_item = item
	_has_item_set = true
	if item == null:
		_item_swatch.color = Color(1, 1, 1, 0.15)
		_item_label.text = "-"
	else:
		_item_swatch.color = item.color
		_item_label.text = item.display_name

func set_charge(frac: float, level: int, drifting: bool) -> void:
	_charge_bg.visible = drifting
	if not drifting:
		return
	_charge_fill.size.x = 254.0 * clampf(frac, 0.0, 1.0)
	if frac > 0.88:
		_charge_fill.color = Color(1.0, 0.15, 0.1) # backfire iminent!
	else:
		_charge_fill.color = Kart.DRIFT_COLORS[clampi(level, 0, 3)]

func show_countdown(text: String) -> void:
	_countdown_label.text = text
	_countdown_label.visible = text != ""

func flash_message(text: String) -> void:
	_message_label.text = text
	_message_label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(_message_label, "modulate:a", 0.0, 0.5)

func show_results(entries: Array[Dictionary]) -> void:
	for child in _results_box.get_children():
		child.free()
	var title := _make_label(40)
	title.text = "REZULTATE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_box.add_child(title)

	for i in entries.size():
		var entry := entries[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(26, 26)
		swatch.color = entry.color
		row.add_child(swatch)
		var label := _make_label(26)
		label.text = "%d. %s" % [i + 1, entry.name]
		if bool(entry.is_player):
			label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		row.add_child(label)
		_results_box.add_child(row)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_results_box.add_child(buttons)
	var restart := _make_button("RESTART")
	restart.pressed.connect(func() -> void: restart_requested.emit())
	buttons.add_child(restart)
	var menu := _make_button("MENIU")
	menu.pressed.connect(func() -> void: menu_requested.emit())
	buttons.add_child(menu)

	_results_panel.visible = true

func _make_button(text: String) -> Button:
	# Butoane mari — tinta de touch confortabila pe mobil.
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 64)
	button.add_theme_font_size_override("font_size", 26)
	return button
