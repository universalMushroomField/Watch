extends SceneTree

const Sfx := preload("res://components/ui_sfx.gd")

## 卡牌选择弹窗测试：展示传入党牌、选中发出 chosen、取消发出 canceled。

const POPUP := preload("res://ui/rewards/card_choice_popup.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cards: Array[CardData] = [
		_card("破阵", "造成 5 点伤害。"),
		_card("固守", "获得 5 点护甲。"),
		_card("整备", "抽两张牌。"),
		_card("横扫", "对所有敌人造成 2 点伤害。"),
		_card("卸力", "抵消下一次伤害。"),
		_card("灵活", "生成一个易符号。"),
	]
	var popup = POPUP.instantiate()
	root.add_child(popup)
	popup.present(cards, "选择一张牌")
	await process_frame

	_check(popup.visible, "弹窗显示")
	_check((popup.get_node("%Title") as Label).text == "选择一张牌", "弹窗标题正确")
	var choices = popup.get_node("%Cards").get_children()
	_check(choices.size() == 6, "弹窗展示六张牌")
	_check(StringName(choices[0].get_meta(Sfx.META, &"")) == Sfx.CARD, "卡牌按钮标记卡牌音效")
	var viewport_width: float = popup.get_viewport().get_visible_rect().size.x
	var last_rect: Rect2 = choices[5].get_global_rect()
	_check(last_rect.end.x <= viewport_width, "六张牌全部落在屏幕内")
	await create_timer(0.4).timeout
	_check(not choices[0].has_focus(), "不默认选中第一张")
	_check((popup.get_node("%Cancel") as Button).has_focus(), "默认聚焦取消而不是第一张卡")
	var move := InputEventMouseMotion.new()
	move.position = choices[1].get_global_rect().get_center()
	root.push_input(move, true)
	await create_timer(0.4).timeout
	_check(choices[1].face.position.y < -4.9 and choices[1].glow.modulate.a > 0.95, "悬停奖励牌微升并发光")
	move.position = Vector2.ZERO
	root.push_input(move, true)
	await create_timer(0.4).timeout
	_check(absf(choices[1].face.position.y) < 0.1 and choices[1].glow.modulate.a < 0.05, "移开奖励牌复位")
	var picked: Array[CardData] = []
	popup.chosen.connect(func(card: CardData) -> void: picked.append(card))
	if not choices.is_empty():
		choices[0].pressed.emit()
		get_first_node_in_group("acquisition_details").find_child("Confirm", true, false).pressed.emit()
		await process_frame
	_check(picked == [cards[0]], "点击卡牌发出 chosen")
	_check(not is_instance_valid(popup), "选择后弹窗关闭")

	var canceled := [false]
	var cancel_popup = POPUP.instantiate()
	root.add_child(cancel_popup)
	cancel_popup.present(cards, "选择一张牌")
	cancel_popup.canceled.connect(func() -> void: canceled[0] = true)
	await process_frame
	var cancel_button := cancel_popup.get_node("%Cancel") as Button
	cancel_button.pressed.emit()
	await process_frame
	_check(canceled[0], "取消发出 canceled")
	_check(not is_instance_valid(cancel_popup), "取消后弹窗关闭")

	_finish()


func _card(card_name: String, note: String) -> CardData:
	var card := CardData.new()
	card.display_name = card_name
	card.display_note = note
	return card


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("CARD CHOICE POPUP TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
