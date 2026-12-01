## 存档管理器（autoload）。
##
## 一个存档文件同时保存「局外档案」和「当前单局」：
## [codeblock]
## user://save_data.json
## {
##   "version": 1,
##   "saved_at": 1700000000,
##   "profile": { ...局外货币、统计、卡牌解锁... },
##   "run": { ...当前单局... }
## }
## [/codeblock]
##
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
const SAVE_VERSION := 1

## 局外档案，始终存在。
var profile: RefCounted
## 最近一次读到的单局数据；为空表示没有可继续的单局。
var _run_data: Dictionary = {}
var _saved_at: int = 0


func _ready() -> void:
	_load_from_disk()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


func has_run() -> bool:
	return not _run_data.is_empty()


func get_saved_at() -> int:
	return _saved_at


## 给界面展示的摘要，不实例化整局。
func get_summary() -> Dictionary:
	var summary := {
		"has_run": has_run(),
		"saved_at": _saved_at,
		"profile": {
			"currency": profile.currency if profile != null else 0,
			"runs_started": profile.runs_started if profile != null else 0,
			"runs_completed": profile.runs_completed if profile != null else 0,
			"runs_failed": profile.runs_failed if profile != null else 0,
			"battles_won": profile.battles_won if profile != null else 0,
			"best_act": profile.best_act if profile != null else 0,
			"unlocked_cards": profile.unlocked_cards.size() if profile != null else 0,
		},
	}
	if _run_data.is_empty():
		return summary
	var player: Dictionary = _run_data.get("player", {})
	var deck: Dictionary = player.get("deck", {})
	var cards: Array = deck.get("cards", [])
	summary["run"] = {
		"run_seed": int(_run_data.get("run_seed", 0)),
		"act_index": int(_run_data.get("act_index", 0)),
		"completed": bool(_run_data.get("completed", false)),
		"health": int(player.get("health", 0)),
		"max_health": int(player.get("max_health", 0)),
		"gold": int(player.get("gold", 0)),
		"deck_size": cards.size(),
	}
	return summary


## 新开一局：记录统计并立即写入单局快照。
func begin_run(run: RunState) -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_started()
	profile_changed.emit()
	return save_run(run)


func save_run(run: RunState) -> bool:
	if run == null:
		return false
	_run_data = run.to_dict()
	_saved_at = int(Time.get_unix_time_from_system())
	return _write_disk()


## 自动存档开关关闭时静默跳过。
func autosave_run(run: RunState) -> bool:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null and not bool(settings.get_value("gameplay/autosave")):
		return false
	return save_run(run)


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


## 一局结束（通关或战败）：记录统计并清掉单局快照，只保留局外档案。
func finish_run(victory: bool, act_index: int) -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_finished(victory, act_index)
	profile_changed.emit()
	_run_data = {}
	_saved_at = 0
	return _write_disk()


## 实例化并恢复最近一局的单局节点。失败返回 null。
func load_run() -> RunState:
	if _run_data.is_empty():
		return null
	var run := _spawn_run()
	if run == null:
		return null
	if not run.from_dict(_run_data):
		run.free()
		return null
	save_loaded.emit(run)
	return run


## 从任意存档文件读取单局（用于「读取存档」选择文件）。
func load_run_from_file(path: String) -> RunState:
	var data := _read_json(path)
	if data.is_empty():
		return null
	var run_data: Dictionary = data.get("run", data)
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


## 删除当前单局，保留局外档案。
func delete_run() -> bool:
	if _run_data.is_empty() and not FileAccess.file_exists(SAVE_PATH):
		return false
	_run_data = {}
	_saved_at = 0
	return _write_disk()


func delete_save() -> bool:
	var removed := false
	for path in [SAVE_PATH, BACKUP_PATH, SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
				removed = true
	_run_data = {}
	_saved_at = 0
	save_written.emit()
	return removed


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
		"saved_at": _saved_at,
		"profile": profile.to_dict(),
		"run": _run_data,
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
	_run_data = data.get("run", {})
	if not _run_data is Dictionary:
		_run_data = {}
	_saved_at = int(data.get("saved_at", 0))


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("存档文件无法解析：%s" % path)
		return {}
	return parsed
