extends CanvasLayer

@onready var panel: Control = $Overlay
@onready var win: Button = %Win

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	win.pressed.connect(_win)
	%NextStage.pressed.connect(_next_stage)
	%NextMap.pressed.connect(_next_map)
	%FreeMove.toggled.connect(_toggle_free_move)
	%Close.pressed.connect(panel.hide)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_SLASH or not ProjectSettings.get_setting("watch/debug/enabled", false):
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
	if battle != null and ProjectSettings.get_setting("watch/debug/enabled", false):
		battle.debug_win()
