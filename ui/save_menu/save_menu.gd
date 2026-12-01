## 存档与读取菜单。
##
## 上方是局外档案（统计、最远区域、卡牌解锁），下方按栏位列出单局：
## [code]auto[/code] 是自动存档专用栏，每次自动存档滚动覆盖；
## [code]manual_1[/code]~[code]manual_3[/code] 由玩家手动写入。
## 主菜单打开时 [member run_state] 为空，只能读取/删除；局内打开时可保存到手动栏。
extends Control

signal closed
## 读档成功后发出，暂停菜单收到后负责解除暂停并收起自己。
signal load_started(run: RunState)

const CONFIRM_DIALOG_SCENE := preload("res://ui/confirm_dialog/confirm_dialog.tscn")

## 局内打开时传入当前单局，用于写入手动栏。
@export var run_state: RunState

@onready var _profile_stats: Label = %ProfileStats
@onready var _profile_best: Label = %ProfileBest
@onready var _profile_cards: Label = %ProfileCards
@onready var _slot_list: VBoxContainer = %SlotList
@onready var _status_label: Label = %StatusLabel
@onready var _close_button: Button = %CloseButton

var _status_tween: Tween


func _ready() -> void:
	_close_button.pressed.connect(close)
	_refresh()
	_close_button.grab_focus()


func _refresh() -> void:
	var copy := GameText.shared()
	var summary := SaveManager.get_summary()
	var profile: Dictionary = summary["profile"]
	_profile_stats.text = copy.profile_stats_format % [
		int(profile["runs_started"]),
		int(profile["runs_completed"]),
		int(profile["runs_failed"]),
		int(profile["battles_won"]),
	]
	_profile_best.text = copy.profile_best_act_format % int(profile["best_act"])
	_profile_cards.text = copy.profile_cards_format % int(profile["unlocked_cards"])

	for child in _slot_list.get_children():
		child.queue_free()
	for slot in SaveManager.ALL_SLOTS:
		_slot_list.add_child(_build_slot_row(slot))


func _build_slot_row(slot: String) -> Control:
	var copy := GameText.shared()
	var summary := SaveManager.get_summary(slot)
	var has_run := bool(summary["has_run"])
	var is_auto := slot == SaveManager.AUTO_SLOT
	var display_name := copy.auto_slot_name if is_auto else copy.manual_slot_name_format % int(slot.get_slice("_", 1))

	var panel := PanelContainer.new()
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	margin.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	var title := Label.new()
	title.text = display_name
	title.add_theme_font_size_override("font_size", 20)
	info.add_child(title)

	if is_auto:
		var hint := Label.new()
		hint.text = copy.auto_slot_hint
		hint.modulate = Color(1, 1, 1, 0.65)
		hint.add_theme_font_size_override("font_size", 14)
		info.add_child(hint)

	if has_run:
		var data: Dictionary = summary["run"]
		var line := Label.new()
		line.text = copy.run_summary_format % [
			int(data["act_index"]) + 1,
			int(data["health"]),
			int(data["max_health"]),
			int(data["gold"]),
			int(data["deck_size"]),
		]
		info.add_child(line)

		var seed_line := Label.new()
		seed_line.text = copy.seed_label_format % SeedGenerator.format_seed(int(data["run_seed"]))
		seed_line.modulate = Color(1, 1, 1, 0.8)
		info.add_child(seed_line)

		var saved_line := Label.new()
		saved_line.text = copy.saved_at_format % _format_time(int(summary["saved_at"]))
		saved_line.modulate = Color(1, 1, 1, 0.6)
		saved_line.add_theme_font_size_override("font_size", 14)
		info.add_child(saved_line)
	else:
		var empty := Label.new()
		empty.text = copy.empty_slot_text
		empty.modulate = Color(1, 1, 1, 0.6)
		info.add_child(empty)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	row.add_child(buttons)

	var load_button := Button.new()
	load_button.text = copy.load_slot_action
	load_button.custom_minimum_size = Vector2(88, 40)
	load_button.disabled = not has_run
	load_button.pressed.connect(_load_slot.bind(slot))
	buttons.add_child(load_button)

	if not is_auto:
		var save_button := Button.new()
		save_button.text = copy.save_to_slot_action
		save_button.custom_minimum_size = Vector2(112, 40)
		save_button.visible = run_state != null
		save_button.disabled = SaveManager.is_battle_active()
		save_button.pressed.connect(_save_slot.bind(slot))
		buttons.add_child(save_button)

	var delete_button := Button.new()
	delete_button.text = copy.delete_slot_action
	delete_button.custom_minimum_size = Vector2(72, 40)
	delete_button.disabled = not has_run
	delete_button.pressed.connect(_delete_slot.bind(slot, display_name))
	buttons.add_child(delete_button)

	return panel


func _load_slot(slot: String) -> void:
	var run := SaveManager.load_run(slot)
	if run == null:
		_show_status(GameText.shared().load_failed_message)
		return
	SeedGenerator.set_run_seed(run.run_seed)
	get_tree().paused = false
	load_started.emit(run)
	get_tree().change_scene_to_node(run)


func _save_slot(slot: String) -> void:
	var copy := GameText.shared()
	if run_state == null:
		return
	if SaveManager.is_battle_active():
		_show_status(copy.save_blocked_in_battle)
		return
	if SaveManager.has_run(slot):
		_confirm(
			copy.overwrite_slot_confirm,
			copy.save_to_slot_action,
			func() -> void: _do_save_slot(slot))
		return
	_do_save_slot(slot)


func _do_save_slot(slot: String) -> void:
	var copy := GameText.shared()
	if SaveManager.save_run(run_state, slot):
		_refresh()
		_show_status(copy.save_success_message)
	else:
		_show_status(copy.save_failed_message)


func _delete_slot(slot: String, display_name: String) -> void:
	var copy := GameText.shared()
	_confirm(
		copy.delete_slot_confirm % display_name,
		copy.delete_slot_action,
		func() -> void:
			SaveManager.delete_run(slot)
			_refresh()
			_show_status(copy.save_deleted_message))


func _confirm(message: String, confirm_text: String, on_confirmed: Callable) -> void:
	if get_node_or_null("ConfirmDialog") != null:
		return
	var dialog := CONFIRM_DIALOG_SCENE.instantiate() as ConfirmDialog
	dialog.message = message
	dialog.confirm_text = confirm_text
	dialog.confirmed.connect(on_confirmed)
	add_child(dialog)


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
