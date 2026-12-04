extends SceneTree

## 引导关整局冒烟测试：真的开一局教学局，走到第一场战斗，检查引导步骤有没有跟着走。
##
## 只验证接线（教学图、导演、遮罩、拖放限制），不验证具体文案和数值。
##
## 这里全部用动态类型：本脚本是 [code]-s[/code] 模式下最先被解析的脚本，那时自动加载
## 单例还没注册，写死 [code]RunState[/code]/[code]TutorialDirector[/code] 这类类型标注
## 会让分析器提前编译依赖脚本，误报「找不到 SettingsManager」。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var run = _open_tutorial()
	await _settle(4)
	_check(run != null, "教学局能开起来")
	if run == null:
		_finish()
		return
	_check(run.map != null and run.map.graph != null, "教学局有地图")
	if run.map != null and run.map.graph != null:
		_check(run.map.graph.nodes.size() == 3, "教学局用的是手写教学图（%d 个节点）" % run.map.graph.nodes.size())
		_check(run.map.get_current_node().type == MapNode.Type.START, "教学局从起点开始")
	var director = run.get_node_or_null("TutorialDirector")
	_check(director != null, "教学局挂上了引导导演")
	if director == null:
		_finish()
		return
	var overlay = director.get_node_or_null("TutorialOverlay")
	_check(overlay != null, "引导导演创建了遮罩层")
	if overlay == null:
		_finish()
		return
	_check(overlay.get_node("Panel").visible, "第一步就显示文案面板")

	var battle_node: MapNode = null
	for node in run.map.get_reachable_nodes():
		if node.type == MapNode.Type.BATTLE:
			battle_node = node
	_check(battle_node != null, "起点前面是一场战斗")
	if battle_node == null:
		_finish()
		return
	_check(run.map.travel_to(battle_node.id), "能走进教学战斗")
	await _settle(6)
	_check(run.fight_system != null, "走进战斗节点后开始战斗")
	if run.fight_system == null:
		_finish()
		return
	await _settle(4)
	_check(director._step == 1, "战斗开始后进到「看意图」这一步（实际 %d）" % director._step)
	_check(overlay.get_node("%ContinueButton").visible, "「看意图」需要玩家点继续")

	overlay.continued.emit()
	await _settle(3)
	_check(director._step == 2, "点继续后进到「打出无费用牌」（实际 %d）" % director._step)
	var gui = run.fight_system.fight_ui
	_check(gui != null, "战斗界面可用")
	if gui != null:
		_check(gui.play_gate.is_valid(), "这一步限制了能打出的牌")
		var free_card = null
		var costed_card = null
		for instance in gui.card_manager.hand:
			if instance == null or instance.card == null:
				continue
			if instance.card.sequence_cost.is_empty():
				free_card = instance
			else:
				costed_card = instance
		if free_card != null:
			_check(gui.play_gate.call(free_card), "无费用的牌可以打")
		if costed_card != null:
			_check(not gui.play_gate.call(costed_card), "带符号的牌这时还打不出去")
		var end_turn = gui.get_node_or_null("OverRoundButton")
		_check(end_turn != null, "战斗界面有结束回合按钮")
		if end_turn != null:
			_check(end_turn.disabled == _has_free_card(gui), "手里还有无费用牌时不能结束回合")
	_finish()


func _open_tutorial():
	var scene := load("res://run/templates/run.tscn") as PackedScene
	if scene == null:
		return null
	var run = scene.instantiate()
	run.tutorial = true
	run.run_seed = 4242
	var character := load("res://character/templates/character_a.tscn") as PackedScene
	if character != null:
		run.character_scene_path = character.resource_path
		run.player_character = character.instantiate()
		if run.player_character.sprite != null:
			run.player_character.sprite.hide()
		run.add_child(run.player_character)
	root.add_child(run)
	return run


func _has_free_card(gui) -> bool:
	for index in gui.card_manager.hand.size():
		var instance = gui.card_manager.hand[index]
		if instance == null or instance.card == null:
			continue
		if not instance.card.sequence_cost.is_empty():
			continue
		if not gui.card_manager.get_play_positions(index).is_empty():
			return true
	return false


## 等几帧；引导导演按时间轮询，光等帧不够。
func _settle(frames: int) -> void:
	for i in frames:
		await process_frame
	await create_timer(0.25).timeout


func _finish() -> void:
	if _failures.is_empty():
		print("引导关整局测试通过。")
	else:
		for failure in _failures:
			printerr("失败：%s" % failure)
	quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
