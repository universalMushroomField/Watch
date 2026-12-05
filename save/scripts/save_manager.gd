## 存档管理器（autoload）。
##
## 只维护一份单局进度：进入新节点前自动写入 `user://save_data.json`。
## 不再有手动栏位、存档菜单或「开始游戏」覆盖存档的入口。
## [codeblock]
## {
##   "version": 4,
##   "profile": { ...局外统计与卡牌解锁... },
##   "run": { ...当前单局... },
##   "saved_at": 1700000000
## }
## [/codeblock]
##
## 写入采用「临时文件 → 备份 → 替换」，避免中途退出把存档写坏。
## 收集品由 `RunState.to_dict()` 保存资源路径与已使用状态；玩家永久加成也随单局保存。
extends Node

signal profile_changed
signal save_written
signal save_loaded(run: RunState)

const SAVE_PATH := "user://save_data.json"
const BACKUP_PATH := "user://save_data.bak.json"
const MetaProfileScript := preload("res://save/scripts/meta_profile.gd")
const RUN_SCENE := "res://run/templates/run.tscn"
## 存档格式版本。卡组条目从纯路径改为 {path, level, marks}，旧档不做迁移。
const SAVE_VERSION := 4

## 局外档案，始终存在。
var profile: RefCounted
## 当前唯一的单局数据。
var _run: Dictionary = {}
var _saved_at := 0


func _ready() -> void:
	_load_from_disk()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)


## 当前是否有可继续的单局。
func has_run() -> bool:
	return not _run.is_empty()


func get_saved_at() -> int:
	return _saved_at


## 给界面展示的摘要，不实例化整局。
func get_summary() -> Dictionary:
	var summary := {
		"has_run": has_run(),
		"saved_at": get_saved_at(),
		"profile": {
			"runs_started": profile.runs_started if profile != null else 0,
			"runs_completed": profile.runs_completed if profile != null else 0,
			"runs_failed": profile.runs_failed if profile != null else 0,
			"battles_won": profile.battles_won if profile != null else 0,
			"best_act": profile.best_act if profile != null else 0,
			"unlocked_cards": profile.unlocked_cards.size() if profile != null else 0,
		},
	}
	if not has_run():
		return summary
	var player: Dictionary = _run.get("player", {})
	var deck: Dictionary = player.get("deck", {})
	var cards: Array = deck.get("cards", [])
	summary["run"] = {
		"run_seed": int(_run.get("run_seed", 0)),
		"act_index": int(_run.get("act_index", 0)),
		"completed": bool(_run.get("completed", false)),
		"health": int(player.get("health", 0)),
		"max_health": int(player.get("max_health", 0)),
		"gold": int(player.get("gold", 0)),
		"deck_size": cards.size(),
	}
	return summary


## 新开一局：记录统计并立即写入唯一存档。
func begin_run(run: RunState) -> bool:
	if run == null:
		return false
	run.allow_autosave = true
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_started()
	profile_changed.emit()
	return save_run(run)


## 写入唯一单局；战斗中拒绝写入。
func save_run(run: RunState) -> bool:
	if run == null:
		return false
	if is_battle_active():
		push_warning("战斗中无法存档。")
		return false
	_run = run.to_dict()
	_saved_at = int(Time.get_unix_time_from_system())
	return _write_disk()


## 进入新节点前调用；受设置里的自动存档开关控制。
func autosave_run(run: RunState) -> bool:
	# 直接从编辑器 F6 启动 run/map 场景时，单局没有经过主菜单的 begin_run；
	# 这种调试局只能看，不能把半成品写进唯一存档。
	if run == null or not run.allow_autosave:
		return false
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


## 一局结束（通关或战败）：记录统计并清掉唯一单局。
func finish_run(victory: bool, act_index: int) -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	profile.record_run_finished(victory, act_index)
	profile_changed.emit()
	_run.clear()
	_saved_at = 0
	return _write_disk()


## 实例化并恢复唯一单局。失败返回 null。
func load_run() -> RunState:
	return _restore_run(_run)


## 从任意存档文件读取单局（兼容旧版多栏位文件的 auto 栏）。
func load_run_from_file(path: String) -> RunState:
	return _restore_run(RunState.extract_run_data(_read_json(path)))


func _restore_run(run_data: Dictionary) -> RunState:
	if run_data.is_empty():
		return null
	var run := _spawn_run()
	if run == null:
		return null
	if not run.from_dict(run_data):
		run.free()
		return null
	run.allow_autosave = true
	save_loaded.emit(run)
	return run


## 删除唯一单局，保留局外档案。
func delete_run() -> bool:
	if _run.is_empty():
		return false
	_run.clear()
	_saved_at = 0
	return _write_disk()


func delete_save() -> bool:
	var removed := false
	for path in [SAVE_PATH, BACKUP_PATH, SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
				removed = true
	_run.clear()
	_saved_at = 0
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


func _spawn_run() -> RunState:
	var scene := load(RUN_SCENE) as PackedScene
	if scene == null:
		push_error("读档失败：找不到单局场景 %s" % RUN_SCENE)
		return null
	return scene.instantiate() as RunState


## 删掉所有存档（含备份）和内存里的进度，用于设置里的「重置游戏进度」。
## 只动存档文件：设置项和「已看过引导」的标记由调用方自己决定要不要清。
## 重置游戏进度：删掉单局与局外档案，回到刚安装的状态。
func clear_progress() -> void:
	profile = MetaProfileScript.new()
	delete_save()
	# 界面靠这个信号重新算「有没有存档」。
	profile_changed.emit()


func _write_disk() -> bool:
	if profile == null:
		profile = MetaProfileScript.new()
	var payload := {
		"version": SAVE_VERSION,
		"profile": profile.to_dict(),
		"run": _run,
		"saved_at": _saved_at,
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
	_run.clear()
	_saved_at = 0

	if not data.is_empty() and int(data.get("version", 0)) != SAVE_VERSION:
		# v4 改了卡组条目的结构；旧档信息不足以还原等级与标记，直接丢弃单局进度。
		push_warning("存档版本不兼容（%s），已丢弃旧进度。" % data.get("version", "未知"))
		_run.clear()
		_saved_at = 0
		_write_disk()
		profile_changed.emit()
		return

	# 当前格式：顶层 run。
	var run_data = data.get("run", {})
	if run_data is Dictionary and not run_data.is_empty():
		_set_loaded_run(run_data, int(data.get("saved_at", 0)))
		return

	# 兼容 v2 多栏位：自动栏迁移为唯一单局。
	var slots_data = data.get("slots", {})
	if slots_data is Dictionary:
		var auto = slots_data.get("auto", {})
		if auto is Dictionary:
			var migrated = auto.get("run", {})
			if migrated is Dictionary and not migrated.is_empty():
				_set_loaded_run(migrated, int(auto.get("saved_at", 0)))


## 调试场景或中断写入可能留下没有地图/玩家/角色的半成品；不要让主菜单把它当成可继续局。
func _set_loaded_run(run_data: Dictionary, saved_at: int) -> void:
	if not _is_valid_run_data(run_data):
		push_warning("忽略不完整的单局存档。")
		_run.clear()
		_saved_at = 0
		return
	_run = run_data
	_saved_at = saved_at


func _is_valid_run_data(run_data: Dictionary) -> bool:
	if run_data.is_empty():
		return false
	if int(run_data.get("run_seed", 0)) <= 0:
		return false
	if String(run_data.get("character_scene", "")).is_empty():
		return false
	var player: Variant = run_data.get("player", {})
	if not player is Dictionary or (player as Dictionary).is_empty():
		return false
	var map_data: Variant = run_data.get("map", {})
	if not map_data is Dictionary or (map_data as Dictionary).is_empty():
		return false
	return true


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("存档文件无法解析：%s" % path)
		return {}
	return parsed
