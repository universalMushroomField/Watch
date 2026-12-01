extends SceneTree

## 战斗结算卡牌奖励测试：奖励按钮打开三选一弹窗，选中后加牌，取消后不加牌。

const SETTLEMENT := preload("res://ui/rewards/settlement.tscn")
const DECK := preload("res://cards/templates/character_a/deck.tres")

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

	_finish()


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
