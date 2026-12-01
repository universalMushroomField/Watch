## 存档与读取菜单。
##
## 同时展示局外档案和当前单局摘要。作为主菜单的覆盖层时 [member run_state] 为空，
## 只提供「继续游戏 / 删除存档」；局内打开时额外提供「立即保存」。
extends Control

signal closed

const CONFIRM_DIALOG_SCENE := preload("res://ui/confirm_dialog/confirm_dialog.tscn")

## 局内打开时传入当前单局，用于「立即保存」。
@export var run_state: RunState

@onready var _profile_currency: Label = %ProfileCurrency
@onready var _profile_stats: Label = %ProfileStats
@onready var _profile_best: Label = %ProfileBest
@onready var _profile_cards: Label = %ProfileCards
@onready var _run_seed: Label = %RunSeed
@onready var _run_info: Label = %RunInfo
@onready var _run_saved: Label = %RunSaved
@onready var _status_label: Label = %StatusLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _delete_button: Button = %DeleteButton
@onready var _save_now_button: Button = %SaveNowButton
@onready var _close_button: Button = %CloseButton

var _status_tween: Tween


func _ready() -> void:
	_close_button.pressed.connect(close)
	_continue_button.pressed.connect(_continue_run)
	_delete_button.pressed.connect(_confirm_delete)
	_save_now_button.pressed.connect(_save_now)
	_save_now_button.visible = run_state != null
	_refresh()
	_close_button.grab_focus()


func _refresh() -> void:
	var copy := GameText.shared()
	var summary := SaveManager.get_summary()
	var profile: Dictionary = summary["profile"]
	_profile_currency.text = copy.profile_currency_format % int(profile["currency"])
	_profile_stats.text = copy.profile_stats_format % [
		int(profile["runs_started"]),
		int(profile["runs_completed"]),
		int(profile["runs_failed"]),
		int(profile["battles_won"]),
	]
	_profile_best.text = copy.profile_best_act_format % int(profile["best_act"])
	_profile_cards.text = copy.profile_cards_format % int(profile["unlocked_cards"])

	var has_run := bool(summary["has_run"])
	_continue_button.disabled = not has_run
	_delete_button.disabled = not has_run
	if not has_run:
		_run_seed.text = copy.no_save_text
		_run_info.text = ""
		_run_saved.text = ""
		return
	var data: Dictionary = summary["run"]
	_run_seed.text = copy.seed_label_format % SeedGenerator.format_seed(int(data["run_seed"]))
	_run_info.text = copy.run_summary_format % [
		int(data["act_index"]) + 1,
		int(data["health"]),
		int(data["max_health"]),
		int(data["gold"]),
		int(data["deck_size"]),
	]
	_run_saved.text = copy.saved_at_format % _format_time(int(summary["saved_at"]))


func _continue_run() -> void:
	var run := SaveManager.load_run()
	if run == null:
		_show_status(GameText.shared().load_failed_message)
		return
	SeedGenerator.set_run_seed(run.run_seed)
	get_tree().change_scene_to_node(run)


func _save_now() -> void:
	if run_state == null:
		return
	var copy := GameText.shared()
	if SaveManager.save_run(run_state):
		_refresh()
		_show_status(copy.save_success_message)
	else:
		_show_status(copy.save_failed_message)


func _confirm_delete() -> void:
	if get_node_or_null("ConfirmDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.message = GameText.shared().delete_save_confirm
	dialog.confirm_text = GameText.shared().delete_action
	dialog.confirmed.connect(_on_delete_confirmed)
	add_child(dialog)


func _on_delete_confirmed() -> void:
	SaveManager.delete_run()
	_refresh()
	_show_status(GameText.shared().save_deleted_message)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _format_time(unix_time: int) -> String:
	if unix_time <= 0:
		return "-"
	var date := Time.get_datetime_dict_from_unix_time(unix_time)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(date["year"]), int(date["month"]), int(date["day"]),
		int(date["hour"]), int(date["minute"]),
	]


func _show_status(message: String) -> void:
	_status_label.text = message
	_status_label.modulate.a = 1.0
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	_status_tween = create_tween()
	_status_tween.tween_interval(1.8)
	_status_tween.tween_property(_status_label, "modulate:a", 0.0, 0.4)
