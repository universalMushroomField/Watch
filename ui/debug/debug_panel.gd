extends CanvasLayer

@onready var panel: Control = $Overlay
@onready var win: Button = %Win

var _fps_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	win.pressed.connect(_win)
	%NextStage.pressed.connect(_next_stage)
	%NextMap.pressed.connect(_next_map)
	%FreeMove.toggled.connect(_toggle_free_move)
	%Close.pressed.connect(panel.hide)
	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.position = Vector2(16, 12)
	_fps_label.add_theme_font_size_override("font_size", 18)
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_fps_label.add_theme_constant_override("outline_size", 4)
	add_child(_fps_label)
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		settings.settings_changed.connect(_on_settings_changed)
	_apply_settings()


func _process(_delta: float) -> void:
	if _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_SLASH or not _panel_enabled():
		return
	get_viewport().set_input_as_handled()
	panel.visible = not panel.visible
	if panel.visible:
		win.disabled = _battle() == null
		var view = _map_view()
		%NextStage.disabled = view == null or not view.debug_can_advance_stage()
		%NextMap.disabled = view == null or not view.debug_can_advance()
		%FreeMove.disabled = view == null
		%FreeMove.set_pressed_no_signal(view != null and view.run.debug_free_move)
		%Close.grab_focus()


func _on_settings_changed(key: String, _value: Variant) -> void:
	if key == "debug/panel_enabled" and not _panel_enabled():
		panel.hide()
	if key.begins_with("debug/"):
		_apply_settings()


func _apply_settings() -> void:
	if _fps_label != null:
		_fps_label.visible = _show_fps()
	if not _panel_enabled() and panel != null:
		panel.hide()


func _panel_enabled() -> bool:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		return bool(settings.get_value("debug/panel_enabled"))
	return bool(ProjectSettings.get_setting("watch/debug/enabled", false))


func _show_fps() -> bool:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		return bool(settings.get_value("debug/show_fps"))
	return false


func _map_view():
	for view in get_tree().get_nodes_in_group("debug_map_views"):
		if not view.is_queued_for_deletion() and view.run != null:
			return view
	return null


func _next_stage() -> void:
	var view = _map_view()
	if view != null and view.debug_can_advance_stage():
		panel.hide()
		view.debug_advance_stage()


func _next_map() -> void:
	var view = _map_view()
	if view != null and view.debug_can_advance():
		panel.hide()
		view._advance_act()


func _toggle_free_move(enabled: bool) -> void:
	var view = _map_view()
	if view != null:
		view.debug_set_free_move(enabled)


func _battle() -> BaseFight:
	for battle in get_tree().get_nodes_in_group("active_battles"):
		if battle is BaseFight and not battle.is_queued_for_deletion() and battle.cur_stage != BattlePhase.Stage.FINISHED:
			return battle
	return null


func _win() -> void:
	panel.hide()
	var battle := _battle()
	if battle != null and _panel_enabled():
		battle.debug_win()
