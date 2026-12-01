## 全局暂停菜单（autoload）。
##
## 局内按 Esc 打开：继续游戏、设置、存档、返回主菜单。
## 打开时暂停场景树；战斗中「存档」按钮禁用，因为存档管理器也会拒绝写入。
extends CanvasLayer

const SETTINGS_MENU_SCENE := preload("res://ui/setting_menu/setting_menu.tscn")
const SAVE_MENU_SCENE := preload("res://ui/save_menu/save_menu.tscn")
const CONFIRM_DIALOG_SCENE := preload("res://ui/confirm_dialog/confirm_dialog.tscn")
const MAIN_MENU_SCENE := "res://ui/start_menu/start_menu.tscn"

@onready var _root: Control = $Root
@onready var _panel: Control = %Panel
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _save_button: Button = %SaveButton
@onready var _menu_button: Button = %MenuButton
@onready var _hint_label: Label = %HintLabel

var _settings_menu: Control
var _save_menu: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	_root.hide()
	_panel.hide()
	_resume_button.pressed.connect(resume)
	_settings_button.pressed.connect(_open_settings)
	_save_button.pressed.connect(_open_save_menu)
	_menu_button.pressed.connect(_confirm_return_to_menu)


func _unhandled_input(event: InputEvent) -> void:
	if not _can_pause():
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	# 子菜单自己处理 Esc，避免一次按键关掉两层。
	if _settings_menu != null or _save_menu != null:
		return
	get_viewport().set_input_as_handled()
	if get_tree().paused:
		resume()
	else:
		open()


func _can_pause() -> bool:
	return get_tree().get_first_node_in_group("debug_map_views") != null


func open() -> void:
	if not _can_pause():
		return
	get_tree().paused = true
	_refresh()
	_root.show()
	_panel.show()
	_resume_button.grab_focus()


func resume() -> void:
	get_tree().paused = false
	_close_submenus()
	_root.hide()
	_panel.hide()


func _refresh() -> void:
	var copy := GameText.shared()
	_resume_button.text = copy.resume_action
	_settings_button.text = copy.settings_action
	_save_button.text = copy.save_action
	_menu_button.text = copy.return_to_menu_action
	var blocked := SaveManager.is_battle_active()
	_save_button.disabled = blocked
	_hint_label.text = copy.save_blocked_in_battle if blocked else ""
	_hint_label.visible = blocked


func _open_settings() -> void:
	if _settings_menu != null:
		return
	_settings_menu = SETTINGS_MENU_SCENE.instantiate() as Control
	_settings_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_menu.closed.connect(_on_submenu_closed)
	add_child(_settings_menu)
	_panel.hide()


func _open_save_menu() -> void:
	if _save_menu != null:
		return
	if SaveManager.is_battle_active():
		_refresh()
		return
	_save_menu = SAVE_MENU_SCENE.instantiate() as Control
	_save_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_menu.set("run_state", _current_run())
	_save_menu.closed.connect(_on_submenu_closed)
	_save_menu.load_started.connect(_on_run_loaded)
	add_child(_save_menu)
	_panel.hide()


func _current_run() -> RunState:
	var view := get_tree().get_first_node_in_group("debug_map_views")
	if view == null:
		return null
	return view.get("run_state") as RunState


func _on_submenu_closed() -> void:
	_settings_menu = null
	_save_menu = null
	_panel.show()
	_resume_button.grab_focus()


func _on_run_loaded(_run: RunState) -> void:
	# 存档菜单已经切场景，这里只负责收起暂停层。
	get_tree().paused = false
	_close_submenus()
	_root.hide()
	_panel.hide()


func _close_submenus() -> void:
	if _settings_menu != null and is_instance_valid(_settings_menu):
		_settings_menu.queue_free()
	if _save_menu != null and is_instance_valid(_save_menu):
		_save_menu.queue_free()
	_settings_menu = null
	_save_menu = null


func _confirm_return_to_menu() -> void:
	if get_node_or_null("ConfirmDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.message = GameText.shared().return_to_menu_confirm
	dialog.confirm_text = GameText.shared().return_to_menu_action
	dialog.confirmed.connect(_return_to_menu)
	add_child(dialog)


func _return_to_menu() -> void:
	get_tree().paused = false
	_close_submenus()
	_root.hide()
	_panel.hide()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
