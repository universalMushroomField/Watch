extends SceneTree

## 收藏品卡面测试：`Collectible.card_scene` 是收藏品可视化的唯一来源，
## 奖励卡必须通过该字段取得卡面，而不是自己写死某个模板场景。

const COLLECTIBLE_PATH := "res://collections/data/field_notes.tres"
const REWARD_BUTTON_PATH := "res://ui/rewards/reward_button.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var item := load(COLLECTIBLE_PATH) as Collectible
	_check(item != null, "%s 能作为 Collectible 加载" % COLLECTIBLE_PATH)
	if item == null:
		_finish()
		return

	_check(item.card_scene != null, "收藏品配置了 card_scene")
	if item.card_scene != null:
		var card := item.card_scene.instantiate()
		_check(card is CollectibleCard, "card_scene 的根节点继承 CollectibleCard")
		if card is CollectibleCard:
			card.item = item
			root.add_child(card)
			await process_frame
			_check(
				(card.get_node("Text") as Label).text.contains(item.display_name),
				"卡面显示收藏品名称"
			)
			card.queue_free()

	var button := load(REWARD_BUTTON_PATH).instantiate() as Button
	root.add_child(button)
	await process_frame
	button.configure("收藏品", item.display_name, null, func() -> void: pass, null, item)
	await process_frame

	var preview := button.get_node("Preview") as SubViewport
	var shown := false
	for child in preview.get_children():
		if child is CollectibleCard and child.item == item:
			shown = true
			break
	_check(shown, "奖励卡通过 Collectible.card_scene 生成收藏品卡面")
	button.queue_free()

	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("COLLECTIBLE CARD TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
