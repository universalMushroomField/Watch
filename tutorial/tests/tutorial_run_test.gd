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
	_check(run.collection_pool != null and run.collection_pool.catalog.is_empty(), "教学局不提供藏品")
	_check(run.player.collectibles.is_empty(), "教学局玩家没有藏品")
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
		# 开局手牌是引导规定的，不是随机的：第 3、4 步永远有牌可打。
		var ids: Array[String] = []
		for instance in gui.card_manager.hand:
			ids.append(String(instance.card.id) if instance != null and instance.card != null else "")
		_check(ids == ["attack", "defense", "A3", "attack", "defense"],
			"开局手牌是引导规定的五张（实际 %s）" % [ids])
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
		# 第一次教出牌这一步只圈敌人：中间那块出牌区不再画框，注意力留在目标身上。
		var play_zone: Rect2 = gui.get_focus_rects().get("play_zone", Rect2())
		_check(not _has_outline_at(overlay, play_zone.get_center()), "出牌区不再画框（%s）" % play_zone)
		var enemy_rect := _first_living_enemy_rect(gui)
		_check(
			enemy_rect.size.x > 1.0 and _has_hole_at(overlay, enemy_rect.get_center()),
			"敌人被点亮，可以拖上去（%s）" % enemy_rect,
		)

	# 打出无费用的牌，进到「用符号出牌」：这一步不能再拦牌，否则凑不出符号就卡死。
	var free_index := _first_free_index(gui)
	if free_index >= 0:
		await _play(gui, free_index)
	await _settle(3)
	_check(director._step == 3, "打出无费用牌后进到「用符号出牌」（实际 %d）" % director._step)
	_check(not gui.play_gate.is_valid(), "「用符号出牌」不再拦牌，凑不出符号时可以先打攻守")
	var sequence_rect: Rect2 = gui.get_focus_rects().get("sequence", Rect2())
	_check(sequence_rect.size.x > 1.0, "「用符号出牌」高亮的是序列条本身（%s）" % sequence_rect)

	var selector = gui.get_node_or_null("%SequenceSelector")
	_check(selector != null and selector.get_node_or_null("GrowHint") != null,
		"战斗里的序列条左端有「新增」提示")

	# 手牌是随机抽的，不保证这时候就有付得起的带符号牌；这里只验证接线，
	# 缺符号就直接喂两个万能符号（YI），让费用一定凑得出来。
	var costed_index := _first_playable_costed(gui)
	if costed_index < 0:
		gui.card_manager.sequence.push(CardSequence.Symbol.YI)
		gui.card_manager.sequence.push(CardSequence.Symbol.YI)
		gui._refresh_sequence()
		costed_index = _first_playable_costed(gui)
	_check(costed_index >= 0, "手牌里有一张付得起的带符号牌")
	if costed_index >= 0:
		await _play(gui, costed_index)
	await _settle(3)
	_check(director._step == 4, "打出带符号牌后进到「结束回合」（实际 %d）" % director._step)

	# 「结束回合」这一步要玩家真打赢，可能打好几回合：不压暗屏幕，只把按钮画个框。
	var end_turn_rect: Rect2 = gui.get_focus_rects().get("end_turn", Rect2())
	_check(not _has_hole_at(overlay, end_turn_rect.get_center()), "这一步不再压暗屏幕")
	_check(_has_outline_at(overlay, end_turn_rect.get_center()), "结束回合按钮画框标出来（按钮 %s）" % end_turn_rect)

	var end_turn = gui.get_node("OverRoundButton")
	end_turn.pressed.emit()
	await _settle(10)
	_check(director._step == 4, "只结束回合、敌人还活着时不会跳到「结算」（实际 %d）" % director._step)

	# 真打赢之后才进「三选一进卡组」。
	for enemy in gui._fight.enemies:
		if is_instance_valid(enemy):
			enemy.health = 0
	gui._fight.call("_finish_if_decided")
	await _settle(24)
	_check(director._step == 5, "打赢之后进到「三选一进卡组」（实际 %d）" % director._step)
	var settlement = get_first_node_in_group("settlement")
	_check(settlement != null, "打赢之后弹出结算界面")
	if settlement != null:
		_check(_has_hole_at(overlay, settlement.get_global_rect().get_center()), "「三选一」这一步高亮圈住结算界面")
		# 离开结算后回到地图：这一步只能点亮「往前的」地点，否则玩家会被指回起点来回横跳。
		settlement.departed.emit()
	await _settle(40)
	_check(director._step == 6, "离开结算后进到「继续前进」（实际 %d）" % director._step)

	var layer = run.get_node("UI/MapView").call("get_hex_layer")
	var view_width: float = root.get_visible_rect().size.x
	var off_screen: Array[int] = []
	for node in run.map.graph.nodes:
		var rect: Rect2 = layer.call("get_node_screen_rect", node.id)
		if rect.end.x > view_width or rect.position.x < 0.0:
			off_screen.append(node.id)
	_check(off_screen.is_empty(), "教学图三个地点都在屏幕内（出屏的：%s）" % [off_screen])
	var forward: MapNode = null
	for node in run.map.get_reachable_nodes():
		if node.column > run.map.get_current_node().column:
			forward = node
	_check(forward != null, "回到地图后前面还有一场战斗")
	if forward != null:
		var holes: Array[Rect2] = overlay._spotlight.get_holes()
		_check(holes.size() == 1 and holes[0].has_point(layer.call("get_node_screen_rect", forward.id).get_center()),
			"「继续前进」只点亮往前的那个地点（高亮 %s）" % [holes])
	_finish()


## 遮罩里有没有一块画框盖住这个点。
func _has_outline_at(overlay, point: Vector2) -> bool:
	var outlines: Array[Rect2] = overlay._spotlight.get_outlines()
	for rect in outlines:
		if rect.has_point(point):
			return true
	return false


## 第一个活着的敌人的立绘矩形（引导关高亮用它）。
func _first_living_enemy_rect(gui) -> Rect2:
	if gui == null or not is_instance_valid(gui._fight):
		return Rect2()
	for enemy in gui._fight.enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			return enemy.get_sprite_rect()
	return Rect2()


## 遮罩里有没有一块高亮盖住这个点。
func _has_hole_at(overlay, point: Vector2) -> bool:
	var holes: Array[Rect2] = overlay._spotlight.get_holes()
	for rect in holes:
		if rect.has_point(point):
			return true
	return false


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


## 拖一张牌出去；带符号的牌再点掉它要付的位置。
func _play(gui, index: int) -> void:
	var instance = gui.card_manager.hand[index]
	if instance == null:
		return
	var rects: Dictionary = gui.get_focus_rects()
	var pos: Vector2 = rects["play_zone"].get_center()
	if instance.card.requires_target() and gui._fight != null and not gui._fight.enemies.is_empty():
		pos = gui._fight.enemies[0].get_sprite_rect().get_center()
	gui._drop_data(pos, instance)
	await _settle(1)
	if gui._pending_card == instance and not instance.card.sequence_cost.is_empty():
		var starts: Array[int] = gui.card_manager.get_play_positions(gui.card_manager.hand.find(instance))
		if not starts.is_empty():
			gui._select_sequence_position(starts[0])
			for offset in range(instance.card.sequence_cost.size() - 1):
				gui._select_sequence_position(starts[0] + offset + 1)
	await _settle(2)


func _first_free_index(gui) -> int:
	for index in gui.card_manager.hand.size():
		var instance = gui.card_manager.hand[index]
		if instance != null and instance.card != null and instance.card.sequence_cost.is_empty():
			return index
	return -1


func _first_playable_costed(gui) -> int:
	for index in gui.card_manager.hand.size():
		var instance = gui.card_manager.hand[index]
		if instance == null or instance.card == null or instance.card.sequence_cost.is_empty():
			continue
		if not gui.card_manager.get_play_positions(index).is_empty():
			return index
	return -1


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
