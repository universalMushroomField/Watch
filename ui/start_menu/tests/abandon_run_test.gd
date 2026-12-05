extends SceneTree

## 主菜单「放弃本局」：确认后删除唯一单局，并恢复开始游戏的入口。

var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var manager = root.get_node_or_null("/root/SaveManager")
	if manager == null:
		_fail("SaveManager 未加载")
		_finish()
		return
	var had_save := FileAccess.file_exists(manager.SAVE_PATH)
	var original := FileAccess.get_file_as_bytes(manager.SAVE_PATH) if had_save else PackedByteArray()
	var had_backup := FileAccess.file_exists(manager.BACKUP_PATH)
	var original_backup := FileAccess.get_file_as_bytes(manager.BACKUP_PATH) if had_backup else PackedByteArray()

	var session := RunState.new()
	session.run_seed = 424242
	session.map_config = load("res://map/res/data/map_config.tres") as MapConfig
	session.create_map(HexLayout.new(3, 3, 4.2))
	_check(manager.save_run(session), "先写入一局用于测试")
	session.free()

	var menu := (load("res://ui/start_menu/start_menu.tscn") as PackedScene).instantiate() as Control
	root.add_child(menu)
	await process_frame
	var abandon := menu.get_node_or_null("%AbandonButton") as Button
	_check(abandon != null and abandon.visible, "有存档时显示放弃本局")
	if abandon != null:
		abandon.pressed.emit()
		await process_frame
		var dialog := menu.get_node_or_null("ConfirmDialog") as ConfirmDialog
		_check(dialog != null, "放弃本局需要二次确认")
		if dialog != null:
			var confirm := dialog.find_child("ConfirmButton", true, false) as Button
			_check(confirm != null, "确认框有确认按钮")
			if confirm != null:
				confirm.pressed.emit()
				await process_frame
		_check(not manager.has_run(), "确认后删除唯一单局")
		_check(not abandon.visible, "放弃后隐藏按钮")
	menu.queue_free()
	await process_frame
	_restore(manager.SAVE_PATH, had_save, original)
	_restore(manager.BACKUP_PATH, had_backup, original_backup)
	_finish()

func _restore(path: String, existed: bool, bytes: PackedByteArray) -> void:
	if existed:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)

func _fail(message: String) -> void:
	_failures += 1
	printerr("FAIL: " + message)

func _finish() -> void:
	print("ABANDON RUN TEST %s" % ("PASSED" if _failures == 0 else "FAILED"))
	quit(0 if _failures == 0 else 1)
