extends Control
## 详细设置界面。
##
## 控件由 [constant SCHEMA] 生成，读写统一走 [SettingsManager]；新增一项设置时
## 只需要在 [constant SCHEMA] 里加一行，并在 [SettingsManager.DEFAULTS] 里补默认值。
## 其他系统仍可通过 [member custom_settings_container] 追加自己的控件。

signal closed

const CONFIRM_DIALOG_SCENE := preload("res://ui/confirm_dialog/confirm_dialog.tscn")

const SCHEMA := [
	{
		"title": "音频",
		"items": [
			{"key": "audio/master_volume", "label": "主音量", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.01, "format": "%d%%", "scale": 100.0},
			{"key": "audio/music_volume", "label": "音乐音量", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.01, "format": "%d%%", "scale": 100.0},
			{"key": "audio/sfx_volume", "label": "音效音量", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.01, "format": "%d%%", "scale": 100.0},
		],
	},
	{
		"title": "画面",
		"items": [
			{"key": "display/mode", "label": "显示模式", "type": "option", "options": ["窗口", "全屏", "无边框"], "values": [0, 1, 2]},
			{"key": "display/resolution", "label": "窗口分辨率", "type": "resolution"},
			{"key": "display/vsync", "label": "垂直同步", "type": "check"},
			{"key": "display/max_fps", "label": "帧率上限", "type": "option", "options": ["30", "60", "120", "144", "不限"], "values": [30, 60, 120, 144, 0]},
			{"key": "display/ui_scale", "label": "界面缩放", "type": "slider", "min": 0.75, "max": 1.5, "step": 0.05, "format": "%.2f×"},
		],
	},
	{
		"title": "游戏性",
		"items": [
			{"key": "gameplay/autosave", "label": "自动存档", "type": "check", "hint": "进入新节点前自动保存唯一单局进度。"},
			{"key": "gameplay/camera_sensitivity", "label": "相机灵敏度", "type": "slider", "min": 0.25, "max": 2.0, "step": 0.05, "format": "%.2f"},
			{"key": "gameplay/invert_orbit_x", "label": "反转水平旋转", "type": "check"},
			{"key": "gameplay/invert_orbit_y", "label": "反转垂直旋转", "type": "check"},
		],
	},
	{
		"title": "调试",
		"items": [
			{"key": "debug/show_fps", "label": "显示帧率", "type": "check"},
			{"key": "debug/panel_enabled", "label": "启用调试面板", "type": "check", "hint": "关闭后按 / 不再打开调试面板。"},
		],
	},
]

@export var settings_list: VBoxContainer
@export var custom_settings_container: Container
@export var close_button: Button
@export var reset_button: Button

var _controls := {}
var _value_labels := {}
var _option_values := {}
var _syncing := false
## 「重置游戏进度」下面的提示，重置成功后显示。
var _reset_hint: Label


func _ready() -> void:
	if settings_list == null:
		settings_list = get_node_or_null("Overlay/Panel/Margin/VBox/Scroll/SettingsList")
	if custom_settings_container == null:
		custom_settings_container = get_node_or_null("Overlay/Panel/Margin/VBox/CustomSettings")
	if close_button == null:
		close_button = get_node_or_null("Overlay/Panel/Margin/VBox/Buttons/Close")
	if reset_button == null:
		reset_button = get_node_or_null("Overlay/Panel/Margin/VBox/Buttons/Reset")
	_build()
	_build_progress_reset()
	if close_button != null:
		close_button.pressed.connect(close)
	if reset_button != null:
		reset_button.pressed.connect(_on_reset_pressed)
	SettingsManager.settings_changed.connect(_on_setting_changed)
	if close_button != null:
		close_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	for section in SCHEMA:
		_add_section_title(String(section["title"]))
		for item in section["items"]:
			_add_item(item)


func _add_section_title(title: String) -> void:
	if settings_list.get_child_count() > 0:
		var separator := HSeparator.new()
		separator.custom_minimum_size = Vector2(0, 12)
		settings_list.add_child(separator)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 24)
	settings_list.add_child(label)


func _add_item(item: Dictionary) -> void:
	var key := String(item["key"])
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	settings_list.add_child(row)

	var header := HBoxContainer.new()
	row.add_child(header)
	var label := Label.new()
	label.text = String(item["label"])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var value_label := Label.new()
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", ArtPalette.color(39))
	header.add_child(value_label)
	_value_labels[key] = value_label

	if item.has("hint"):
		var hint := Label.new()
		hint.text = String(item["hint"])
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", ArtPalette.color(43))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(hint)

	match String(item["type"]):
		"slider":
			_add_slider(row, item)
		"check":
			_add_check(row, item)
		"option":
			_add_option(row, item)
		"resolution":
			var options := PackedStringArray()
			var values := []
			for index in SettingsManager.RESOLUTIONS.size():
				var resolution := SettingsManager.RESOLUTIONS[index]
				options.append("%d × %d" % [resolution.x, resolution.y])
				values.append(index)
			_add_option(row, item, options, values)


func _add_slider(row: VBoxContainer, item: Dictionary) -> void:
	var key := String(item["key"])
	var slider := HSlider.new()
	slider.min_value = float(item["min"])
	slider.max_value = float(item["max"])
	slider.step = float(item["step"])
	slider.custom_minimum_size = Vector2(0, 24)
	# 滚轮留给 ScrollContainer，避免滚动列表时误改数值（尤其是界面缩放）。
	slider.scrollable = false
	slider.gui_input.connect(_on_slider_gui_input)
	slider.value = float(SettingsManager.get_value(key))
	slider.value_changed.connect(_on_slider_changed.bind(key))
	row.add_child(slider)
	_controls[key] = slider
	_update_slider_label(key, slider.value, item)


func _add_check(row: VBoxContainer, item: Dictionary) -> void:
	var key := String(item["key"])
	var check := CheckButton.new()
	check.text = "开启"
	check.button_pressed = bool(SettingsManager.get_value(key))
	check.add_theme_constant_override("icon_max_width", 48)
	check.toggled.connect(_on_check_toggled.bind(key))
	row.add_child(check)
	_controls[key] = check


func _add_option(row: VBoxContainer, item: Dictionary,
		options: PackedStringArray = PackedStringArray(),
		values: Array = []) -> void:
	var key := String(item["key"])
	if options.is_empty():
		options = PackedStringArray(item.get("options", []))
		values = item.get("values", [])
	_option_values[key] = values
	var option := OptionButton.new()
	for text in options:
		option.add_item(text)
	var current := int(SettingsManager.get_value(key))
	var selected := values.find(current)
	option.select(maxi(selected, 0))
	option.item_selected.connect(_on_option_selected.bind(key))
	row.add_child(option)
	_controls[key] = option


func _on_slider_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var delta := 0
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		delta = -48
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		delta = 48
	else:
		return
	var scroll := settings_list.get_parent() as ScrollContainer
	if scroll == null:
		return
	scroll.scroll_vertical += delta
	accept_event()


func _on_slider_changed(value: float, key: String) -> void:
	if _syncing:
		return
	SettingsManager.set_value(key, value)
	for item in _items():
		if String(item["key"]) == key:
			_update_slider_label(key, value, item)
			break


func _on_check_toggled(pressed: bool, key: String) -> void:
	if _syncing:
		return
	SettingsManager.set_value(key, pressed)


func _on_option_selected(index: int, key: String) -> void:
	if _syncing:
		return
	var values: Array = _option_values.get(key, [])
	if index < 0 or index >= values.size():
		return
	SettingsManager.set_value(key, values[index])


func _on_setting_changed(key: String, value: Variant) -> void:
	if not _controls.has(key):
		return
	_syncing = true
	var control: Control = _controls[key]
	if control is HSlider:
		control.set_value_no_signal(float(value))
		for item in _items():
			if String(item["key"]) == key:
				_update_slider_label(key, float(value), item)
				break
	elif control is CheckButton:
		control.set_pressed_no_signal(bool(value))
	elif control is OptionButton:
		var values: Array = _option_values.get(key, [])
		control.select(maxi(values.find(int(value)), 0))
	_syncing = false


func _update_slider_label(key: String, value: float, item: Dictionary) -> void:
	var label: Label = _value_labels.get(key)
	if label == null:
		return
	var shown := value * float(item.get("scale", 1.0))
	var format := String(item.get("format", "%.2f"))
	label.text = format % (int(shown) if "%d" in format else shown)


func _on_reset_pressed() -> void:
	SettingsManager.reset_to_defaults()


## 「重置游戏进度」：清掉存档和「已看过引导」，设置项本身不动。
func _build_progress_reset() -> void:
	if custom_settings_container == null:
		return
	var button := Button.new()
	button.text = GameText.shared().reset_progress_action
	button.pressed.connect(_on_reset_progress_pressed)
	custom_settings_container.add_child(button)
	_reset_hint = Label.new()
	_reset_hint.name = "ResetHint"
	_reset_hint.visible = false
	_reset_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	custom_settings_container.add_child(_reset_hint)


func _on_reset_progress_pressed() -> void:
	if get_node_or_null("ProgressResetDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.name = "ProgressResetDialog"
	dialog.message = GameText.shared().reset_progress_confirm
	dialog.confirm_text = GameText.shared().reset_progress_action
	dialog.confirmed.connect(_reset_progress)
	add_child(dialog)


func _reset_progress() -> void:
	SaveManager.clear_progress()
	SettingsManager.set_value("gameplay/tutorial_done", false)
	if _reset_hint != null:
		_reset_hint.text = GameText.shared().reset_progress_done
		_reset_hint.visible = true
	# 局内重置：这一局还在内存里跑着，继续玩就会把存档又写回去，所以回主菜单。
	if get_tree().get_first_node_in_group("debug_map_views") != null:
		get_tree().change_scene_to_file("res://ui/start_menu/start_menu.tscn")


func _items() -> Array:
	var result := []
	for section in SCHEMA:
		for item in section["items"]:
			result.append(item)
	return result


func close() -> void:
	closed.emit()
	queue_free()
