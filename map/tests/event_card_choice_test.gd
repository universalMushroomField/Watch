extends SceneTree

## 事件卡牌选择测试：事件选项不直接暴露牌名，点击后复用卡牌弹窗，选中才结算。

const EVENT_SCENE := preload("res://ui/gui_map/content/event.tscn")
const DECK := preload("res://cards/templates/character_a/deck.tres")
## proposal_event.gd 的 Kind.SUPPLY 下标。
const KIND_SUPPLY := 4

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := RunPlayerState.new(70, 50, DECK)
	var event = EVENT_SCENE.instantiate()
	root.add_child(event)
	event.player = player
	event.rng.seed = 1
	event._cards(KIND_SUPPLY)
	await process_frame

	var action := event.get_child(0) as Button
	_check(action != null, "补给事件提供操作按钮")
	if action != null:
		_check(action.text == "翻找补给", "选项不直接写牌名（实际：%s）" % action.text)
		for card in player.deck.reward_pool:
			_check(not action.text.contains(card.display_name), "选项不包含奖励牌名：%s" % card.display_name)

	var deck_size := player.get_deck_size()
	if action != null:
		action.pressed.emit()
		await process_frame
	var popup = get_first_node_in_group("card_choice_popups")
	_check(popup != null, "点击补给选项打开卡牌弹窗")
	if popup != null:
		var choices = popup.get_node("%Cards").get_children()
		_check(choices.size() == 3, "补给弹窗展示三张牌")
		if not choices.is_empty():
			choices[0].pressed.emit()
			get_first_node_in_group("acquisition_details").find_child("Confirm", true, false).pressed.emit()
			await process_frame
	_check(player.get_deck_size() == deck_size + 1, "选中补给牌后加入卡组")
	_check(not is_instance_valid(popup), "选牌后弹窗关闭")
	event.queue_free()
	await process_frame

	var cancel_event = EVENT_SCENE.instantiate()
	root.add_child(cancel_event)
	cancel_event.player = player
	cancel_event.rng.seed = 2
	cancel_event._cards(KIND_SUPPLY)
	await process_frame
	var cancel_action := cancel_event.get_child(0) as Button
	var before_cancel := player.get_deck_size()
	if cancel_action != null:
		cancel_action.pressed.emit()
		await process_frame
	var cancel_popup = get_first_node_in_group("card_choice_popups")
	_check(cancel_popup != null, "再次打开卡牌弹窗")
	if cancel_popup != null:
		(cancel_popup.get_node("%Cancel") as Button).pressed.emit()
		await process_frame
	_check(player.get_deck_size() == before_cancel, "取消选择不改变卡组")
	_check(not cancel_event.resolved, "取消选择后事件仍可继续")
	_check(not is_instance_valid(cancel_popup), "取消后弹窗关闭")
	cancel_event.queue_free()


	var air_seed := 0
	while air_seed < 1000:
		var probe := RandomNumberGenerator.new()
		probe.seed = air_seed
		if probe.randi_range(0, 5) == 3:
			break
		air_seed += 1
	var air_event = EVENT_SCENE.instantiate()
	root.add_child(air_event)
	air_event.player = player
	var air_title: String = air_event.present(player, air_seed)
	await process_frame
	_check(air_title.contains("空投箱"), "空投箱事件标题正确")
	var bypass: Button
	for child in air_event.get_children():
		if child is Button and child.text == "直接绕过":
			bypass = child
			break
	_check(bypass != null, "空投箱提供直接绕过选项")
	var deck_before_bypass := player.get_deck_size()
	if bypass != null:
		bypass.pressed.emit()
		await process_frame
	_check(air_event.resolved, "直接绕过事件后已结算")
	_check(player.get_deck_size() == deck_before_bypass, "直接绕过不改变卡组")
	air_event.queue_free()
	await process_frame


	var air_drop_event = EVENT_SCENE.instantiate()
	root.add_child(air_drop_event)
	air_drop_event.player = player
	var before_air := player.get_deck_size()
	air_drop_event._airdrop()
	await process_frame
	var air_popup = get_first_node_in_group("card_choice_popups")
	_check(air_popup != null, "空投箱打开 2 级牌选择")
	if air_popup != null:
		_check(not (air_popup.get_node("%Cancel") as Button).visible, "空投箱选择不能返回")
		var air_cards = air_popup.get_node("%Cards").get_children()
		_check(air_cards.size() > 0, "空投箱提供 2 级牌")
		if not air_cards.is_empty():
			air_cards[0].pressed.emit()
			await process_frame
	_check(player.get_deck_size() == before_air + 1, "空投箱领取一张牌")
	_check(air_drop_event.resolved, "空投箱领取后完成")
	air_drop_event.queue_free()
	await process_frame


	var bad_event = EVENT_SCENE.instantiate()
	root.add_child(bad_event)
	bad_event.player = player
	var bad_seed := 0
	while bad_seed < 1000:
		var probe := RandomNumberGenerator.new()
		probe.seed = bad_seed
		if probe.randf() < 0.25:
			break
		bad_seed += 1
	bad_event.rng.seed = bad_seed
	var before_bad := player.get_deck_size()
	bad_event._airdrop()
	await process_frame
	var bad_popup = get_first_node_in_group("card_choice_popups")
	_check(bad_popup != null, "空投箱坏结果可展示污染结晶")
	if bad_popup != null:
		_check(not (bad_popup.get_node("%Cancel") as Button).visible, "坏牌同样不能返回")
		var bad_cards = bad_popup.get_node("%Cards").get_children()
		_check(bad_cards.size() == 1, "坏结果只给污染结晶")
		if not bad_cards.is_empty():
			bad_cards[0].pressed.emit()
			await process_frame
	_check(player.get_deck_size() == before_bad + 1, "污染结晶加入牌组")
	if player.get_deck_size() > 0:
		_check(player.deck.cards[-1].origin_path() == "res://map/res/data/events/crystal_residue.tres", "坏结果为污染结晶")
	bad_event.queue_free()
	await process_frame

	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("EVENT CARD CHOICE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
