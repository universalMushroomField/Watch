extends SceneTree

## 战斗结算卡牌奖励测试：奖励按钮打开三选一弹窗，选中后加牌，取消后不加牌。

const SETTLEMENT := preload("res://ui/rewards/settlement.tscn")
const DECK := preload("res://cards/templates/character_a/deck.tres")
const POOL: MapContentPool = preload("res://map/res/data/map_content_pool.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := RunPlayerState.new(70, 50, DECK)
	var backpack := RunBackpack.new()
	backpack.gold = player.gold
	player.backpack = backpack
	var pool := CollectionPool.new()
	pool.backpack = backpack
	var config := CollectionRewardConfig.new()
	config.mode = CollectionRewardConfig.Mode.NONE

	var settlement := SETTLEMENT.instantiate()
	root.add_child(settlement)
	await process_frame
	settlement.populate(player, 1234, pool, config)
	await process_frame
	var rewards = settlement.get_node("%Rewards")
	_check(rewards.get_child_count() == 2, "无收藏品时结算为物资 + 卡牌两项")

	var entry := rewards.get_child(1) as Button
	var move := InputEventMouseMotion.new()
	move.position = entry.get_global_rect().get_center()
	root.push_input(move, true)
	await create_timer(0.4).timeout
	_check(entry.get_node("Face").position.y < -4.9 and entry.get_node("Face/Glow").modulate.a > 0.95, "三选一入口微升发光")
	move.position = Vector2.ZERO
	root.push_input(move, true)
	await create_timer(0.4).timeout
	_check(absf(entry.get_node("Face").position.y) < 0.1 and entry.get_node("Face/Glow").modulate.a < 0.05, "移开后三选一入口复位")
	var deck_size := player.get_deck_size()
	rewards.get_child(1).pressed.emit()
	await process_frame
	var popup = get_first_node_in_group("card_choice_popups")
	_check(popup != null, "卡牌奖励按钮打开选择弹窗")
	if popup != null:
		var choices = popup.get_node("%Cards").get_children()
		_check(choices.size() == 3, "弹窗展示三张奖励牌")
		if not choices.is_empty():
			choices[0].pressed.emit()
			get_first_node_in_group("acquisition_details").find_child("Confirm", true, false).pressed.emit()
			await process_frame
	_check(player.get_deck_size() == deck_size + 1, "选中后只加入一张牌")
	_check(not is_instance_valid(popup), "选择后弹窗关闭")
	settlement.queue_free()
	await process_frame

	var cancel_player := RunPlayerState.new(70, 50, DECK)
	var cancel_backpack := RunBackpack.new()
	cancel_backpack.gold = cancel_player.gold
	cancel_player.backpack = cancel_backpack
	var cancel_pool := CollectionPool.new()
	cancel_pool.backpack = cancel_backpack
	var cancel_settlement := SETTLEMENT.instantiate()
	root.add_child(cancel_settlement)
	await process_frame
	cancel_settlement.populate(cancel_player, 1234, cancel_pool, config)
	await process_frame
	var cancel_rewards = cancel_settlement.get_node("%Rewards")
	var before_cancel := cancel_player.get_deck_size()
	cancel_rewards.get_child(1).pressed.emit()
	await process_frame
	var cancel_popup = get_first_node_in_group("card_choice_popups")
	_check(cancel_popup != null, "再次打开卡牌选择弹窗")
	if cancel_popup != null:
		(cancel_popup.get_node("%Cancel") as Button).pressed.emit()
		await process_frame
	_check(cancel_player.get_deck_size() == before_cancel, "取消后不加入卡牌")
	_check(not is_instance_valid(cancel_popup), "取消后弹窗关闭")
	cancel_settlement.queue_free()
	await process_frame
	pool.free()
	backpack.free()
	cancel_pool.free()
	cancel_backpack.free()

	# 活性晶珀区间按地点类型取自 map_content_pool.tres，不写死在结算里。
	for node_type in [MapNode.Type.BATTLE, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		var gained: int = await _settle_gold(node_type)
		var span := POOL.gold_range(node_type)
		_check(gained >= span.x and gained <= span.y,
			"%s 结算 %d 不在 MapContentPool 区间 %d~%d 内" % [MapNode.TYPE_LABELS[node_type], gained, span.x, span.y])

	_finish()


## 实例化一次结算，按 [param node_type] 领走物资奖励，返回实际入账的活性晶珀。
func _settle_gold(node_type: int) -> int:
	var player := RunPlayerState.new(70, 0, DECK)
	var backpack := RunBackpack.new()
	player.backpack = backpack
	var pool := CollectionPool.new()
	pool.backpack = backpack
	var config := CollectionRewardConfig.new()
	config.mode = CollectionRewardConfig.Mode.NONE
	var settlement := SETTLEMENT.instantiate()
	root.add_child(settlement)
	await process_frame
	settlement.populate(player, 1234, pool, config, node_type)
	await process_frame
	var before := player.gold
	settlement.get_node("%Rewards").get_child(0).pressed.emit()
	var gained := player.gold - before
	settlement.queue_free()
	pool.free()
	backpack.free()
	await process_frame
	return gained


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("SETTLEMENT CARD CHOICE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
