extends SceneTree

## 引导关冒烟测试：教学地图的形状、能否正常走进两场战斗，以及文案和覆盖层是否齐全。
##
## 这里用运行时的 [method load] 而不是 [code]preload[/code]：预加载会在解析本脚本时
## 就去编译依赖的界面脚本，那时自动加载单例还没注册，会误报「找不到 SettingsManager」。

const MAP_CONFIG := preload("res://map/res/data/map_config.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_map()
	_test_progress()
	_test_overlay()
	await process_frame
	_test_copy()
	_test_start_menu()
	_test_flow_constants()
	if _failures.is_empty():
		print("引导关冒烟测试通过。")
	else:
		for failure in _failures:
			printerr("失败：%s" % failure)
	quit(0 if _failures.is_empty() else 1)


func _test_map() -> void:
	var graph := TutorialMap.build(_layout())
	_check(graph != null, "能构造教学地图")
	if graph == null:
		return
	_check(graph.nodes.size() == 3, "教学地图是 3 个节点（实际 %d）" % graph.nodes.size())
	_check(graph.boss_id == -1, "教学地图没有 BOSS")
	var types: Array = []
	for node in graph.nodes:
		types.append(node.type)
	_check(types == [MapNode.Type.START, MapNode.Type.BATTLE, MapNode.Type.BATTLE],
		"节点类型依次是起点、战斗、战斗（实际 %s）" % str(types))
	_check(graph.start_id == graph.nodes[0].id, "起点节点就是第一个节点")
	_check(graph.nodes[1].enemy_group != null, "第一场战斗配了敌群")
	_check(graph.nodes[2].enemy_group != null, "第二场战斗配了敌群")
	if graph.nodes[1].enemy_group != null:
		_check(graph.nodes[1].enemy_group.enemies.size() == 1, "第一场只有 1 个敌人")
	if graph.nodes[2].enemy_group != null:
		_check(graph.nodes[2].enemy_group.enemies.size() == 2, "第二场有 2 个敌人")
	_check(graph.nodes[0].vertex != graph.nodes[1].vertex, "相邻节点不在同一个格子上")


func _test_progress() -> void:
	var layout := _layout()
	var graph := TutorialMap.build(layout)
	var run := MapRun.new(MAP_CONFIG, layout)
	run.load_graph(graph, 12345)
	_check(run.current_id == graph.start_id, "开局停在起点")
	_check(run.get_current_node().type == MapNode.Type.START, "开局节点类型是起点")
	_check(not run.is_act_cleared(), "教学图不会自动算作本幕结束")
	var reachable := run.get_reachable_nodes()
	_check(reachable.size() == 1, "起点只能往前走一步（实际 %d）" % reachable.size())
	if reachable.size() != 1:
		return
	var first := reachable[0]
	_check(first.enemy_group != null, "走进去之前战斗节点已经带敌群")
	_check(run.travel_to(first.id), "能走进第一场战斗")
	_check(run.get_current_node().enemy_group != null, "走进战斗后敌群还在")
	if run.get_current_node().enemy_group != null:
		_check(run.get_current_node().enemy_group.enemies.size() == 1, "第一场敌群没被换掉")
	# 已经走过的地方还能回头，所以可达里会包含起点；只数没走过的战斗点。
	var ahead: Array = []
	for node in run.get_reachable_nodes():
		if node.type == MapNode.Type.BATTLE:
			ahead.append(node)
	_check(ahead.size() == 1, "第一场之后只剩一个战斗点可去（实际 %d）" % ahead.size())
	if ahead.size() == 1:
		_check(run.travel_to(ahead[0].id), "能走进第二场战斗")
		if run.get_current_node().enemy_group != null:
			_check(run.get_current_node().enemy_group.enemies.size() == 2, "第二场敌群没被换掉")


func _test_overlay() -> void:
	var overlay := load("res://tutorial/templates/tutorial_overlay.tscn").instantiate() as TutorialOverlay
	_check(overlay != null, "能实例化引导覆盖层")
	if overlay == null:
		return
	root.add_child(overlay)
	overlay.show_step(1, 9, "测试文案", [Rect2(10, 10, 100, 40)], false)
	_check(overlay.get_node("%StepLabel").text.contains("1"), "步骤标签带进度")
	_check(overlay.get_node("%TextLabel").text == "测试文案", "步骤标签显示文案")
	_check(not overlay.get_node("%ContinueButton").visible, "不需要确认的步骤没有「继续」")
	_check(overlay.get_node("Spotlight").visible, "有高亮目标时压暗屏幕")
	overlay.show_step(2, 9, "测试文案", [], true)
	_check(overlay.get_node("%ContinueButton").visible, "讲解步骤显示「继续」")
	_check(not overlay.get_node("Spotlight").visible, "没有高亮目标时整屏不压暗")
	overlay.set_highlights([], [])
	_check(not overlay.get_node("Spotlight").visible, "同一帧刷新也不会把屏幕重新压暗")
	overlay.show_message("标题", "正文", "动作")
	_check(overlay.get_node("%TextLabel").text == "正文", "完成面板复用文案标签")
	_check(overlay.get_node("%ContinueButton").text == "动作", "完成面板用指定的按钮文案")
	overlay.hide_all()
	_check(not overlay.get_node("Panel").visible, "hide_all 收起面板")
	_check(not overlay.get_node("%SkipButton").visible, "hide_all 收起「跳过引导」")

	# 「知道了」只收文案和高亮：第 5 步可能还要打好几回合，中途得能跳过引导。
	var dismissed := [0]
	var continued := [0]
	overlay.dismissed.connect(func() -> void: dismissed[0] += 1)
	overlay.continued.connect(func() -> void: continued[0] += 1)
	overlay.show_step(5, 9, "测试文案", [Rect2(10, 10, 100, 40)], true, true)
	_check(overlay.get_node("%ContinueButton").text == GameText.shared().tutorial_dismiss,
		"dismiss 步骤的按钮是「知道了」")
	overlay.get_node("%ContinueButton").pressed.emit()
	_check(dismissed[0] == 1 and continued[0] == 0, "点「知道了」发 dismissed，不发 continued")
	overlay.dismiss()
	_check(not overlay.get_node("Panel").visible and not overlay.get_node("Spotlight").visible,
		"「知道了」收起文案和高亮")
	_check(overlay.get_node("%SkipButton").visible, "「知道了」之后「跳过引导」仍然在")

	# 「跳过引导」不能挨着文案、也不能一键跳掉。
	overlay.show_step(3, 9, "测试文案", [], false)
	var skip_button: Button = overlay.get_node("%SkipButton")
	_check(skip_button.get_parent() == overlay, "「跳过引导」在屏幕角落，不在文案面板里")
	_check(skip_button.focus_mode == Control.FOCUS_NONE, "「跳过引导」不拿键盘焦点")
	var skipped := [false]
	overlay.skipped.connect(func() -> void: skipped[0] = true)
	skip_button.pressed.emit()
	var dialog := overlay.get_node_or_null("SkipConfirm")
	_check(dialog != null, "点「跳过引导」先弹二次确认")
	_check(not skipped[0], "确认之前不会跳过")
	if dialog != null:
		dialog.confirmed.emit()
	_check(skipped[0], "二次确认后才跳过")
	overlay.queue_free()

	_test_spotlight()
	_test_free_steps()


## 最后两步交给玩家自己打：不留亮、不压暗，只留一句「自己来」。
func _test_free_steps() -> void:
	var director := TutorialDirector.new()
	director._step = TutorialDirector.Step.SECOND_BATTLE
	_check(director._highlights().is_empty(), "第二场不再圈手牌和敌人")
	director._step = TutorialDirector.Step.FINISH
	_check(director._highlights().is_empty(), "最后一步不打亮任何区域")
	director.free()


## 遮罩：多个高亮各留各的洞，不能把中间的空地一起框进去。
func _test_spotlight() -> void:
	var spotlight := load("res://tutorial/scripts/tutorial_spotlight.gd").new() as Control
	spotlight.size = Vector2(200, 100)
	root.add_child(spotlight)
	var holes: Array[Rect2] = [Rect2(10, 10, 30, 20), Rect2(150, 60, 40, 30)]
	spotlight.set_holes(holes)
	spotlight.queue_redraw()
	var grown: Array[Rect2] = spotlight.get_holes()
	_check(grown.size() == 2, "两块高亮各自留洞（实际 %d）" % grown.size())
	var dim: Array[Rect2] = spotlight.get_dim_rects()
	var covered := 0.0
	for rect in dim:
		covered += rect.size.x * rect.size.y
	for rect in grown:
		covered += rect.size.x * rect.size.y
	_check(is_equal_approx(covered, 200.0 * 100.0), "压暗面积 + 高亮面积 = 整屏（%.1f）" % covered)
	for rect in dim:
		for hole in grown:
			if rect.intersects(hole):
				_check(false, "压暗区盖住了高亮 %s" % hole)
	_check(dim.size() >= 3, "两块远离的高亮之间留出独立的暗色块（%d 块）" % dim.size())

	var single: Array[Rect2] = [Rect2(10, 10, 30, 20)]
	spotlight.set_holes(single)
	_check(spotlight.get_dim_rects().size() == 4, "一块高亮时压暗分成四块")
	var none: Array[Rect2] = []
	spotlight.set_holes(none)
	_check(spotlight.get_dim_rects().size() == 1, "没有高亮时压暗整屏")

	# 只有画框、没有高亮时整屏不压暗：这类步骤玩家要在战场上自由操作。
	var outlines: Array[Rect2] = [Rect2(0, 20, 200, 60)]
	spotlight.set_outlines(outlines)
	_check(spotlight.get_outlines() == outlines, "画框目标按传入的矩形记录")
	_check(spotlight.get_dim_rects().is_empty(), "只有画框时不再压暗屏幕")
	spotlight.set_outlines([] as Array[Rect2])
	_check(spotlight.get_outlines().is_empty(), "清空画框目标")
	_check(spotlight.get_dim_rects().size() == 1, "画框也清掉时回到压暗整屏")
	spotlight.queue_free()


func _test_copy() -> void:
	var copy := GameText.shared()
	var keys := [
		"tutorial_step_format", "tutorial_continue", "tutorial_skip", "tutorial_skip_confirm",
		"tutorial_dismiss",
		"tutorial_map_forward", "tutorial_battle_intent", "tutorial_free_play",
		"tutorial_cost_play", "tutorial_end_turn", "tutorial_settlement",
		"tutorial_map_second", "tutorial_second_battle", "tutorial_finish",
		"tutorial_complete_title", "tutorial_complete_body", "tutorial_complete_action",
		"tutorial_replay", "reset_progress_action", "reset_progress_confirm",
	]
	for key in keys:
		var value: String = copy.get(key)
		_check(not value.is_empty(), "文案 %s 已配置" % key)
	# 回合结束文案里的符号留存数量跟着卡组走，别让文档改数值后文案还在撒谎。
	var deck := load("res://cards/templates/character_a/deck.tres") as CardDeck
	var end_turn := copy.tutorial_end_turn % deck.sequence_carryover
	_check(end_turn.contains(str(deck.sequence_carryover)), "回合结束文案写出了卡组的留存数")
	_check(not end_turn.contains("%"), "回合结束文案的占位符已替换")


func _test_start_menu() -> void:
	var menu := load("res://ui/start_menu/start_menu.tscn").instantiate() as Control
	root.add_child(menu)
	_check(menu.get_node_or_null("%TutorialButton") != null, "开始菜单有「重玩引导」按钮")
	var replay := menu.get_node_or_null("%TutorialButton") as Button
	if replay != null:
		_check(replay.text == GameText.shared().tutorial_replay, "「重玩引导」按钮用配置的文案")
	menu.queue_free()


func _test_flow_constants() -> void:
	var director := load("res://tutorial/scripts/tutorial_director.gd").new() as Node
	var steps: Dictionary = director.get_script().get_script_constant_map()
	var order: Dictionary = steps["Step"]
	_check(order.size() == int(steps["TOTAL_STEPS"]), "步骤总数与枚举一致（%d）" % order.size())
	director.free()
	var settings := root.get_node_or_null("/root/SettingsManager")
	_check(settings != null, "SettingsManager 已加载")
	if settings != null:
		_check(settings.DEFAULTS.has("gameplay/tutorial_done"), "默认值里有「已看过引导」")
		_check(settings.get_value("gameplay/tutorial_done") is bool, "「已看过引导」是布尔值")


func _layout() -> HexLayout:
	return HexLayout.fit(Rect2(Vector2.ZERO, Vector2(1152, 648)), MAP_CONFIG)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
