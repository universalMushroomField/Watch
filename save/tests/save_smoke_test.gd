extends SceneTree

## 存档、种子与设置的冒烟测试。
##
## 覆盖：种子格式化/解析/派生、局外档案往返、单局序列化往返（含收集品恢复）、
## SaveManager 文件往返与删除、设置默认值/夹取/重置。
## 测试会临时覆盖 user:// 下的存档与设置文件，结束后恢复原内容。

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_seed()
	_test_profile()
	var restored := _test_run_roundtrip()
	await _test_save_manager(restored)
	await _test_clear_progress(restored)
	_test_settings()
	await _test_ui_scenes()
	if restored != null:
		restored.free()

	print("SAVE/SETTINGS SMOKE TEST %s (%d checks)" % [
		"PASSED" if _failures == 0 else "FAILED: %d" % _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  ok - " + label)
	else:
		_failures += 1
		print("  FAIL - " + label)


func _test_seed() -> void:
	var generator := root.get_node_or_null("/root/SeedGenerator")
	_check(generator != null, "SeedGenerator 已加载")
	if generator == null:
		return
	var value := 123456789
	var text: String = generator.format_seed(value)
	_check(text.contains("-"), "种子格式化带分组")
	_check(generator.parse_seed(text) == value, "格式化后的种子可以原样解析")
	_check(generator.parse_seed("") == 0, "空种子表示随机")
	_check(generator.parse_seed("0") == 1, "数值 0 被规范为 1")
	_check(generator.parse_seed("任意文本") != 0, "非十六进制文本按哈希解析")
	var first: int = generator.derive_seed(42, &"map")
	var second: int = generator.derive_seed(42, &"map")
	_check(first == second and first != 0, "同域派生稳定")
	_check(generator.derive_indexed_seed(42, &"map", 1) != generator.derive_indexed_seed(42, &"map", 2),
		"带序号派生互不相同")


func _test_profile() -> void:
	var script := load("res://save/scripts/meta_profile.gd")
	var profile = script.new()
	profile.record_run_started()
	profile.record_run_finished(false, 1)
	profile.record_battle_won()
	var deck := load("res://cards/templates/character_a/deck.tres") as CardDeck
	_check(deck != null and not deck.cards.is_empty(), "测试卡组可用")
	if deck != null and not deck.cards.is_empty():
		_check(profile.unlock_card(deck.cards[0]), "新卡可以解锁")
		_check(not profile.unlock_card(deck.cards[0]), "重复解锁被忽略")
	var copy = script.from_dict(profile.to_dict())
	_check(copy.runs_started == 1 and copy.runs_failed == 1, "局外开局/战败统计往返")
	_check(copy.battles_won == 1, "战斗胜利统计往返")
	_check(copy.best_act == 2, "最远区域按幕序号记录")
	_check(copy.unlocked_cards.size() == 1, "卡牌解锁往返")


func _test_run_roundtrip() -> RunState:
	var session := RunState.new()
	session.run_seed = 424242
	session.map_config = load("res://map/res/data/map_config.tres") as MapConfig
	var layout := HexLayout.new(3, 3, 4.2)
	var run := session.create_map(layout)
	_check(run != null, "单局可以创建地图")
	if run == null:
		return null
	var start := run.get_current_node()
	_check(start != null and not start.neighbor_ids.is_empty(), "起点存在邻居")
	if start != null and not start.neighbor_ids.is_empty():
		var target := run.graph.get_node_by_id(start.neighbor_ids[0])
		_check(run.travel_to(target.id), "可以前往起点邻居")
	session.player.health -= 5
	session.player.add_gold(7)
	var shrapnel := load("res://collections/data/shrapnel_shell.tres") as Collectible
	var key := load("res://collections/data/useless_key.tres") as Collectible
	session.collection_pool.claim(shrapnel)
	session.collection_pool.claim(key)
	session.backpack.mark_used(key)
	var deck_size := session.player.get_deck_size()
	var node_count := run.graph.get_node_count()
	var visited := run.get_visited_count()
	var current_id := run.current_id
	var act_seed := session.get_act_seed()

	var data := session.to_dict()
	var json := JSON.stringify(data)
	_check(json.contains("collectibles"), "存档包含收集品字段")
	_check(json.contains("shrapnel_shell.tres"), "存档记录持有藏品")

	var restored := RunState.new()
	var ok := restored.from_dict(data)
	_check(ok, "单局可以从字典恢复")
	_check(restored.run_seed == 424242, "单局种子往返")
	_check(restored.act_index == session.act_index, "幕序号往返")
	_check(restored.get_act_seed() == act_seed, "幕种子可复现")
	_check(restored.map != null and restored.map.current_id == current_id, "地图当前位置往返")
	_check(restored.map.get_visited_count() == visited, "已探索节点往返")
	_check(restored.map.get_current_node() != null and restored.map.get_current_node().visited, "读档当前节点标记为已访问")
	_check(restored.map.get_current_node().type == run.get_current_node().type, "读档保留当前节点类型")
	_check(restored.map.graph.get_node_count() == node_count, "地图节点数往返")
	_check(restored.map.graph.layout.columns == run.graph.layout.columns, "地图布局列数往返")
	_check(restored.player.health == session.player.health, "生命往返")
	_check(restored.player.gold == session.player.gold, "晶珀往返")
	_check(restored.player.get_deck_size() == deck_size, "卡组张数往返")
	_check(restored.player.collectibles.size() == 2, "读档恢复持有藏品（%d）" % restored.player.collectibles.size())
	_check(restored.player.battle_power == session.player.battle_power, "藏品永久加成往返")
	_check(restored.backpack.is_used(key), "一次性藏品已使用状态往返")
	_check(restored.player_character != null, "角色场景按路径恢复")
	_check(restored.map.enemy_pool != null, "敌群池按路径恢复")
	var vertices_match := restored.map.graph.nodes.size() == run.graph.nodes.size()
	if vertices_match:
		for i in run.graph.nodes.size():
			if restored.map.graph.nodes[i].vertex != run.graph.nodes[i].vertex:
				vertices_match = false
				break
	_check(vertices_match, "地图节点坐标往返")
	var current := restored.map.get_current_node()
	if run.get_current_node().enemy_group != null:
		_check(current != null and current.enemy_group != null, "当前节点敌群随存档恢复")
	else:
		_check(current != null, "非战斗节点当前位置往返")
	session.free()
	return restored


func _test_save_manager(run: RunState) -> void:
	var manager := root.get_node_or_null("/root/SaveManager")
	_check(manager != null, "SaveManager 已加载")
	if manager == null or run == null:
		return
	var had_save := FileAccess.file_exists(manager.SAVE_PATH)
	var original := FileAccess.get_file_as_bytes(manager.SAVE_PATH) if had_save else PackedByteArray()
	var had_backup := FileAccess.file_exists(manager.BACKUP_PATH)
	var original_backup := FileAccess.get_file_as_bytes(manager.BACKUP_PATH) if had_backup else PackedByteArray()

	var debug_run := RunState.new()
	_check(not manager.autosave_run(debug_run), "直接调试启动的单局不自动写档")
	debug_run.free()
	_check(not manager._is_valid_run_data({"run_seed": 1, "player": {}, "map": {}}), "半成品存档被拒绝")
	_check(manager.save_run(run), "SaveManager 可以写入单局")
	_check(manager.has_run(), "写入后存在单局")
	var summary: Dictionary = manager.get_summary()
	_check(bool(summary["has_run"]), "摘要报告存在单局")
	_check(int(summary["run"]["run_seed"]) == run.run_seed, "摘要包含单局种子")
	var imported: RunState = manager.load_run_from_file(manager.SAVE_PATH)
	_check(imported != null, "Import current multi-slot file")
	if imported != null:
		_check(imported.map.encounter_rng.state == run.map.encounter_rng.state, "Encounter RNG survives disk roundtrip")
		var reachable := imported.map.get_reachable_nodes()
		_check(not reachable.is_empty() and imported.map.travel_to(reachable[0].id), "Restored map permits travel")
		imported.free()
	var loaded: RunState = manager.load_run()
	_check(loaded != null, "SaveManager 可以读回单局")
	if loaded != null:
		_check(loaded.map != null and loaded.map.current_id == run.map.current_id, "读回的位置一致")
		_check(loaded.player.health == run.player.health, "读回的生命一致")
		root.add_child(loaded)
		await process_frame
		await process_frame
		var view := loaded.get_node_or_null("UI/MapView")
		_check(view != null, "读档后的单局包含地图视图")
		if view != null:
			var layer: MapHexLayer = view.get_node("%MapLayer0")
			_check(layer._surface.bounds.has_volume(), "Loaded grid samples terrain before placement")
			_check(layer.get_location(run.map.current_id) != null, "Loaded current tile exists")
			_check(view.run == loaded.map, "读档后地图视图复用已加载地图")
			_check(loaded.map.current_id == run.map.current_id, "读档后地图位置未被重建")
			var bar := view.get_node_or_null("%CollectionBar")
			_check(bar != null and bar.visible, "读档后显示藏品栏")
			if bar != null:
				var grid := bar.get_node_or_null("Grid")
				_check(grid != null and grid.get_child_count() == 2, "读档后藏品栏显示两件藏品")
		loaded.queue_free()
		await process_frame

	_check(manager.save_run(run), "可以再次写入唯一单局")
	var raw = JSON.parse_string(FileAccess.get_file_as_string(manager.SAVE_PATH))
	_check(raw is Dictionary and raw.has("run") and not raw.has("slots"), "存档为单栏位格式")
	manager.finish_run(false, 0)
	_check(not manager.has_run(), "结束单局后没有可继续的单局")
	_check(manager.profile != null, "结束单局保留局外档案")

	_check(manager.delete_save(), "可以删除存档")
	_check(not manager.has_run(), "删除后没有单局")

	_restore_file(manager.SAVE_PATH, had_save, original)
	_restore_file(manager.BACKUP_PATH, had_backup, original_backup)


## 设置里的「重置游戏进度」：清掉存档后，主菜单的「继续游戏」必须跟着消失。
func _test_clear_progress(run: RunState) -> void:
	var manager := root.get_node_or_null("/root/SaveManager")
	if manager == null or run == null:
		return
	var had_save := FileAccess.file_exists(manager.SAVE_PATH)
	var original := FileAccess.get_file_as_bytes(manager.SAVE_PATH) if had_save else PackedByteArray()
	var had_backup := FileAccess.file_exists(manager.BACKUP_PATH)
	var original_backup := FileAccess.get_file_as_bytes(manager.BACKUP_PATH) if had_backup else PackedByteArray()

	_check(manager.save_run(run), "重置前先造一份存档")
	var menu := load("res://ui/start_menu/start_menu.tscn").instantiate() as Control
	root.add_child(menu)
	await process_frame
	var continue_button: Button = menu.get_node_or_null("%ContinueButton")
	_check(continue_button != null, "主菜单有「继续游戏」按钮")
	if continue_button != null:
		_check(continue_button.visible, "有存档时显示「继续游戏」")

	manager.clear_progress()
	_check(not manager.has_run(), "重置后内存里没有单局")
	_check(not FileAccess.file_exists(manager.SAVE_PATH), "重置后存档文件被删掉")
	_check(not FileAccess.file_exists(manager.BACKUP_PATH), "重置后备份文件被删掉")
	await process_frame
	if continue_button != null:
		_check(not continue_button.visible, "重置后「继续游戏」按钮消失")

	menu.queue_free()
	await process_frame
	_restore_file(manager.SAVE_PATH, had_save, original)
	_restore_file(manager.BACKUP_PATH, had_backup, original_backup)
	manager._load_from_disk()
	_check(FileAccess.file_exists(manager.SAVE_PATH) == had_save, "测试结束后恢复原来的存档文件")


func _test_settings() -> void:
	var settings := root.get_node_or_null("/root/SettingsManager")
	_check(settings != null, "SettingsManager 已加载")
	if settings == null:
		return
	var had_settings := FileAccess.file_exists(settings.SETTINGS_PATH)
	var original := FileAccess.get_file_as_bytes(settings.SETTINGS_PATH) if had_settings else PackedByteArray()

	settings.reset_to_defaults()
	_check(is_equal_approx(float(settings.get_value("audio/master_volume")), 1.0), "默认主音量")
	settings.set_value("audio/master_volume", 0.25)
	_check(is_equal_approx(float(settings.get_value("audio/master_volume")), 0.25), "音量写入并读回")
	settings.set_value("audio/master_volume", 5.0)
	_check(is_equal_approx(float(settings.get_value("audio/master_volume")), 1.0), "音量夹取到 1")
	settings.set_value("display/mode", 99)
	_check(int(settings.get_value("display/mode")) == 2, "窗口模式夹取")
	settings.set_value("display/ui_scale", 99.0)
	_check(is_equal_approx(float(settings.get_value("display/ui_scale")), 1.5), "界面缩放夹取")
	settings.set_value("display/max_fps", -5)
	_check(int(settings.get_value("display/max_fps")) == 0, "帧率下限为 0")
	_check(settings.get_value("bogus") == null, "非法键名返回 null")
	settings.set_value("gameplay/autosave", false)
	_check(bool(settings.get_value("gameplay/autosave")) == false, "布尔设置写入")
	settings.set_value("gameplay/camera_sensitivity", 9.0)
	_check(is_equal_approx(float(settings.get_value("gameplay/camera_sensitivity")), 2.0), "相机灵敏度夹取")
	settings.set_value("gameplay/invert_orbit_x", true)
	_check(bool(settings.get_value("gameplay/invert_orbit_x")), "相机水平翻转写入")
	settings.reset_to_defaults()

	_restore_file(settings.SETTINGS_PATH, had_settings, original)


func _test_ui_scenes() -> void:
	for path in [
		"res://ui/setting_menu/setting_menu.tscn",
		"res://ui/pause_menu/pause_menu.tscn",
		"res://ui/start_menu/start_menu.tscn",
		"res://ui/character_select/character_select.tscn",
	]:
		var scene := load(path) as PackedScene
		_check(scene != null, "%s 可以加载" % path)
		if scene == null:
			continue
		var instance := scene.instantiate()
		root.add_child(instance)
		await process_frame
		_check(is_instance_valid(instance), "%s 可以实例化" % path)
		if path.ends_with("pause_menu.tscn"):
			_check(not instance.get_node("Root").visible, "暂停菜单启动时不遮挡界面")
		if path.ends_with("setting_menu.tscn"):
			var controls: Dictionary = instance.get("_controls")
			for control in controls.values():
				if control is HSlider:
					_check(not control.scrollable, "设置滑块不响应滚轮")
					_check(control.get_combined_minimum_size().y < 100, "设置滑块没有被大图标撑高")
				if control is CheckButton:
					_check(control.get_combined_minimum_size().y < 100, "设置开关没有被大图标撑高")
		instance.queue_free()
		await process_frame


func _restore_file(path: String, existed: bool, bytes: PackedByteArray) -> void:
	if existed:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_buffer(bytes)
			file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
