extends Control

const ICON_SETTINGS := preload("res://public/ui/kit/ic-settings_fix.png")
## 开始菜单。
##
## 只有一个单局存档：有存档时只允许继续，开始新游戏按钮禁用；
## 没有存档时才开始新游戏。不再提供存档菜单。

## 新游戏切换到的场景。
@export var game_scene: PackedScene

const SETTINGS_MENU_SCENE := preload("res://ui/setting_menu/setting_menu.tscn")
const CONFIRM_DIALOG_SCENE := preload("res://ui/confirm_dialog/confirm_dialog.tscn")

@onready var _continue_button: Button = %ContinueButton
@onready var _start_button: Button = %StartButton
@onready var _tutorial_button: Button = %TutorialButton
@onready var _abandon_button: Button = %AbandonButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton
@onready var _status_label: Label = %StatusLabel

var _status_tween: Tween
var _transitioning := false


func _ready() -> void:
	_continue_button.pressed.connect(_on_continue_button_pressed)
	_start_button.pressed.connect(_on_start_button_pressed)
	_tutorial_button.pressed.connect(_on_tutorial_button_pressed)
	_tutorial_button.text = GameText.shared().tutorial_replay
	_abandon_button.text = GameText.shared().abandon_run_action
	_abandon_button.pressed.connect(_on_abandon_button_pressed)
	_settings_button.pressed.connect(_on_settings_button_pressed)
	_quit_button.pressed.connect(_on_quit_button_pressed)
	SaveManager.profile_changed.connect(_refresh_continue)
	_refresh_continue()
	if SaveManager.has_run():
		_continue_button.grab_focus()
	else:
		_start_button.grab_focus()
	_apply_settings_icon()


func _refresh_continue() -> void:
	var has_run := SaveManager.has_run()
	# 没有存档就不显示，只留一个灰按钮会让人以为还能继续。
	_continue_button.visible = has_run
	_continue_button.disabled = not has_run
	_start_button.disabled = has_run
	_abandon_button.visible = has_run
	_abandon_button.disabled = not has_run
	if not has_run:
		_continue_button.text = GameText.shared().continue_action
		return
	var summary := SaveManager.get_summary()
	var run: Dictionary = summary["run"]
	_continue_button.text = "%s · %s" % [
		GameText.shared().continue_action,
		GameText.shared().act_label_format % (int(run["act_index"]) + 1),
	]


func _on_continue_button_pressed() -> void:
	if _transitioning:
		return
	var run := SaveManager.load_run()
	if run == null:
		_show_status(GameText.shared().load_failed_message)
		return
	SeedGenerator.set_run_seed(run.run_seed)
	_start_scene_transition(func() -> void:
		var error := get_tree().change_scene_to_node(run)
		if error != OK:
			push_error("继续游戏时切换场景失败：%s" % error_string(error)))


func _on_start_button_pressed() -> void:
	if _transitioning:
		return
	if SaveManager.has_run():
		_show_status(GameText.shared().only_continue_message)
		_continue_button.grab_focus()
		return
	_start_new_game()


func _start_new_game() -> void:
	_change_scene(game_scene, "开始游戏")


## 重玩引导：同样先选角色，但忽略「已看过引导」的标记。
func _on_tutorial_button_pressed() -> void:
	if game_scene == null:
		_show_status("「开始游戏」场景尚未配置")
		return
	CharacterSelect.force_tutorial = true
	get_tree().change_scene_to_packed(game_scene)


func _on_abandon_button_pressed() -> void:
	if not SaveManager.has_run() or get_node_or_null("ConfirmDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.message = GameText.shared().abandon_run_confirm
	dialog.confirm_text = GameText.shared().abandon_run_action
	dialog.confirmed.connect(_abandon_run)
	add_child(dialog)


func _abandon_run() -> void:
	if SaveManager.delete_run():
		_show_status(GameText.shared().abandon_run_message)
	_refresh_continue()
	_start_button.grab_focus()


func _on_settings_button_pressed() -> void:
	if get_node_or_null("SettingMenu") != null:
		return
	var menu := SETTINGS_MENU_SCENE.instantiate()
	# 设置里可以重置进度，关掉面板后要把「继续游戏」重新算一遍。
	menu.closed.connect(_refresh_continue)
	add_child(menu)


func _on_quit_button_pressed() -> void:
	if get_node_or_null("ConfirmDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.message = "确定要退出游戏吗？"
	dialog.confirm_text = "退出"
	dialog.confirmed.connect(_on_quit_confirmed)
	add_child(dialog)


func _on_quit_confirmed() -> void:
	get_tree().quit()


## 切换主场景；场景未配置时提示，避免空引用报错。
func _change_scene(scene: PackedScene, action_name: String) -> void:
	if scene == null:
		_show_status("「%s」场景尚未配置" % action_name)
		return
	_start_scene_transition(func() -> void:
		var error := get_tree().change_scene_to_packed(scene)
		if error != OK:
			push_error("%s时切换场景失败：%s" % [action_name, error_string(error)]))


func _start_scene_transition(change_scene: Callable) -> void:
	if _transitioning:
		return
	_transitioning = true
	SceneTransition.show_transition(get_tree(), change_scene)


## 在底部状态栏显示提示，1.5 秒后淡出。
func _show_status(message: String) -> void:
	_status_label.text = message
	_status_label.modulate.a = 1.0
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	_status_tween = create_tween()
	_status_tween.tween_interval(1.5)
	_status_tween.tween_property(_status_label, "modulate:a", 0.0, 0.5)


func _apply_settings_icon() -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = ICON_SETTINGS
	atlas.region = Rect2(0, 0, 243, 246)
	_settings_button.icon = atlas
	_settings_button.expand_icon = true
	_settings_button.add_theme_constant_override("icon_max_width", 24)
