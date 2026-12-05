## 全局暂停菜单（autoload）。
##
## 局内按 Esc 打开：继续游戏、设置、返回主菜单。
## 不再提供手动存档；单局只在进入新节点前自动保存。
extends CanvasLayer

const ICON_SETTINGS := preload("res://public/ui/kit/ic-settings_fix.png")

const SETTINGS_MENU_SCENE := preload("res://ui/setting_menu/setting_menu.tscn")
const CONFIRM_DIALOG_SCENE := preload("res://ui/confirm_dialog/confirm_dialog.tscn")
const MAIN_MENU_SCENE := "res://ui/start_menu/start_menu.tscn"

@onready var _root: Control = $Root
@onready var _panel: Control = %Panel
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _abandon_button: Button = %AbandonButton
@onready var _menu_button: Button = %MenuButton

var _settings_menu: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	_root.hide()
	_panel.hide()
	_resume_button.pressed.connect(resume)
	_settings_button.pressed.connect(_open_settings)
	_abandon_button.pressed.connect(_confirm_abandon_run)
	_menu_button.pressed.connect(_confirm_return_to_menu)
	_apply_settings_icon()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_pause():
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	# 子菜单自己处理 Esc，避免一次按键关掉两层。
	if _settings_menu != null:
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
	_abandon_button.text = copy.abandon_run_action
	_menu_button.text = copy.return_to_menu_action


func _open_settings() -> void:
	if _settings_menu != null:
		return
	_settings_menu = SETTINGS_MENU_SCENE.instantiate() as Control
	_settings_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_menu.closed.connect(_on_submenu_closed)
	add_child(_settings_menu)
	_panel.hide()


func _on_submenu_closed() -> void:
	_settings_menu = null
	_panel.show()
	_resume_button.grab_focus()


func _close_submenus() -> void:
	if _settings_menu != null and is_instance_valid(_settings_menu):
		_settings_menu.queue_free()
	_settings_menu = null


func _confirm_abandon_run() -> void:
	if get_node_or_null("ConfirmDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.message = GameText.shared().abandon_run_confirm
	dialog.confirm_text = GameText.shared().abandon_run_action
	dialog.confirmed.connect(_abandon_run)
	add_child(dialog)


func _abandon_run() -> void:
	SaveManager.delete_run()
	_return_to_menu()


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


func _apply_settings_icon() -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = ICON_SETTINGS
	atlas.region = Rect2(0, 0, 243, 246)
	_settings_button.icon = atlas
	_settings_button.expand_icon = true
	_settings_button.add_theme_constant_override("icon_max_width", 24)
