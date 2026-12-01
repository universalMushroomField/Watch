## 存档管理器（autoload）。
##
## 一个存档文件同时保存「局外档案」和多个单局栏位：
## [codeblock]
## user://save_data.json
## {
##   "version": 2,
##   "profile": { ...局外统计与卡牌解锁... },
##   "slots": {
##     "auto":     { "saved_at": 1700000000, "run": { ... } },
##     "manual_1": { "saved_at": 1700000001, "run": { ... } }
##   }
## }
## [/codeblock]
##
## [code]auto[/code] 是自动存档专用栏，每次自动存档滚动覆盖；
## [code]manual_1[/code]~[code]manual_3[/code] 由玩家手动写入。
## 收集品不进入存档：局外档案没有收集品字段，单局序列化也会跳过背包里的收集品。
## 写入采用「临时文件 → 备份 → 替换」，避免中途退出把存档写坏。
extends Node

signal profile_changed
signal save_written
signal save_loaded(run: RunState)

const SAVE_PATH := "user://save_data.json"
const BACKUP_PATH := "user://save_data.bak.json"
const MetaProfileScript := preload("res://save/scripts/meta_profile.gd")
const RUN_SCENE := "res://run/templates/run.tscn"
const SAVE_VERSION := 2

## 自动存档专用栏，滚动覆盖。
const AUTO_SLOT := "auto"
## 手动存档栏位。
const MANUAL_SLOTS := ["manual_1", "manual_2", "manual_3"]
const ALL_SLOTS := ["auto", "manual_1", "manual_2", "manual_3"]

## 局外档案，始终存在。
var profile: RefCounted
## 栏位 -> { "run": Dictionary, "saved_at": int }。
var _slots: Dictionary = {}


func _ready() -> void:
	_load_from_disk()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


## 指定栏位是否有单局；默认自动栏。
func has_run(slot: String = AUTO_SLOT) -> bool:
	return not _run_data(slot).is_empty()


func get_saved_at(slot: String = AUTO_SLOT) -> int:
	var entry = _slots.get(slot, {})
	return int(entry.get("saved_at", 0)) if entry is Dictionary else 0


## 给界面展示的摘要，不实例化整局。
func get_summary(slot: String = AUTO_SLOT) -> Dictionary:
	var run_data := _run_data(slot)
	var summary := {
		"slot": slot,
		"has_run": not run_data.is_empty(),
		"saved_at": get_saved_at(slot),
		"profile": {
			"runs_started": profile.runs_started if profile != null else 0,
			"runs_completed": profile.runs_completed if profile != null else 0,
			"runs_failed": profile.runs_failed if profile != null else 0,
			"battles_won": profile.battles_won if profile != null else 0,
			"best_act": profile.best_act if profile != null else 0,
			"unlocked_cards": profile.unlocked_cards.size() if profile != null else 0,
		},
	}
	if run_data.is_empty():
		return summary
	var player: Dictionary = run_data.get("player", {})
	var deck: Dictionary = player.get("deck", {})
	var cards: Array = deck.get("cards", [])
	summary["run"] = {
		"run_seed": int(run_data.get("run_seed", 0)),
		"act_index": int(run_data.get("act_index", 0)),
		"completed": bool(run_data.get("completed", false)),
		"health": int(player.get("health", 0)),
		"max_health": int(player.get("max_health", 0)),
		"gold": int(player.get("gold", 0)),
		"deck_size": cards.size(),
	}
	return summary


## 新开一局：记录统计并立即写入自动栏。
func begin_run(run: RunState) -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_started()
	profile_changed.emit()
	return save_run(run, AUTO_SLOT)


## 写入指定栏位；战斗中拒绝写入。
func save_run(run: RunState, slot: String = AUTO_SLOT) -> bool:
	if run == null or not ALL_SLOTS.has(slot):
		return false
	if is_battle_active():
		push_warning("战斗中无法存档。")
		return false
	_slots[slot] = {
		"run": run.to_dict(),
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	return _write_disk()


## 自动存档只写 auto 栏；开关关闭或战斗中静默跳过。
func autosave_run(run: RunState) -> bool:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null and not bool(settings.get_value("gameplay/autosave")):
		return false
	return save_run(run, AUTO_SLOT)


func save_profile() -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	return _write_disk()


func record_battle_won() -> void:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_battle_won()
	profile_changed.emit()
	save_profile()


func record_run_finished(victory: bool, act_index: int) -> void:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_finished(victory, act_index)
	profile_changed.emit()
	save_profile()


## 一局结束（通关或战败）：记录统计并清掉自动栏，手动栏保留。
func finish_run(victory: bool, act_index: int) -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_finished(victory, act_index)
	profile_changed.emit()
	_slots.erase(AUTO_SLOT)
	return _write_disk()


## 实例化并恢复指定栏位的单局。失败返回 null。
func load_run(slot: String = AUTO_SLOT) -> RunState:
	var run_data := _run_data(slot)
	if run_data.is_empty():
		return null
	var run := _spawn_run()
	if run == null:
		return null
	if not run.from_dict(run_data):
		run.free()
		return null
	save_loaded.emit(run)
	return run


## 从任意存档文件读取单局（用于「读取存档」选择文件）。
func load_run_from_file(path: String) -> RunState:
	var data := _read_json(path)
	if data.is_empty():
		return null
	var run_data = data.get("run", data)
	if not run_data is Dictionary or run_data.is_empty():
		return null
	var run := _spawn_run()
	if run == null:
		return null
	if not run.from_dict(run_data):
		run.free()
		return null
	save_loaded.emit(run)
	return run


## 删除指定栏位；默认自动栏。
func delete_run(slot: String = AUTO_SLOT) -> bool:
	if not _slots.has(slot):
		return false
	_slots.erase(slot)
	return _write_disk()


func delete_save() -> bool:
	var removed := false
	for path in [SAVE_PATH, BACKUP_PATH, SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
				removed = true
	_slots.clear()
	save_written.emit()
	return removed


## 当前是否处于未结束的战斗；战斗中不允许写档。
func is_battle_active() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for battle in tree.get_nodes_in_group("active_battles"):
		if is_instance_valid(battle) and not battle.is_queued_for_deletion():
			if int(battle.get("cur_stage")) != BattlePhase.Stage.FINISHED:
				return true
	return false


func _run_data(slot: String) -> Dictionary:
	var entry = _slots.get(slot, {})
	if not entry is Dictionary:
		return {}
	var data = entry.get("run", {})
	return data if data is Dictionary else {}


func _spawn_run() -> RunState:
	var scene := load(RUN_SCENE) as PackedScene
	if scene == null:
		push_error("读档失败：找不到单局场景 %s" % RUN_SCENE)
		return null
	return scene.instantiate() as RunState


func _write_disk() -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	var payload := {
		"version": SAVE_VERSION,
		"profile": profile.to_dict(),
		"slots": _slots,
	}
	var tmp_path := SAVE_PATH + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("无法写入存档临时文件：%s" % tmp_path)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(
			ProjectSettings.globalize_path(SAVE_PATH),
			ProjectSettings.globalize_path(BACKUP_PATH))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		push_error("替换存档失败：%s" % error)
		# 主档已被移走时尽量从备份恢复，避免留下一个空档。
		if not FileAccess.file_exists(SAVE_PATH) and FileAccess.file_exists(BACKUP_PATH):
			DirAccess.copy_absolute(
				ProjectSettings.globalize_path(BACKUP_PATH),
				ProjectSettings.globalize_path(SAVE_PATH))
		return false
	save_written.emit()
	return true


func _load_from_disk() -> void:
	var data := _read_json(SAVE_PATH)
	if data.is_empty():
		data = _read_json(BACKUP_PATH)
	profile = MetaProfileScript.from_dict(data.get("profile", {}))
	_slots.clear()
	var slots_data = data.get("slots", {})
	if slots_data is Dictionary:
		for slot in ALL_SLOTS:
			var entry = slots_data.get(slot, {})
			if not entry is Dictionary:
				continue
			var run_data = entry.get("run", {})
			if run_data is Dictionary and not run_data.is_empty():
				_slots[slot] = {
					"run": run_data,
					"saved_at": int(entry.get("saved_at", 0)),
				}
	# 兼容 v1：旧档只有一个 run 段，迁移到自动栏。
	var legacy_run = data.get("run", {})
	if _slots.is_empty() and legacy_run is Dictionary and not legacy_run.is_empty():
		_slots[AUTO_SLOT] = {
			"run": legacy_run,
			"saved_at": int(data.get("saved_at", 0)),
		}


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("存档文件无法解析：%s" % path)
		return {}
	return parsed
