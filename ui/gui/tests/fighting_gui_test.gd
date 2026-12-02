extends SceneTree

## 战斗手牌扇形布局冒烟测试：不启动完整战斗，只验证手牌层、动画与拖拽提示。

const GUI := preload("res://ui/gui/fighting_gui.tscn")
const DECK := preload("res://cards/templates/character_a/deck.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gui := GUI.instantiate() as FightingGui
	root.add_child(gui)
	await process_frame
	await process_frame

	var hand: Array[CardInstance] = []
	var all_instances: Array[CardInstance] = []
	for index in 5:
		var instance := CardInstance.new()
		instance.card = DECK.cards[index]
		hand.append(instance)
		all_instances.append(instance)
	gui.update_hand(hand)
	await create_timer(0.35).timeout

	var layer: Control = gui.get_node("%HandLayer")
	_check(layer.clip_contents == false, "手牌层不裁剪卡牌")
	_check(layer.get_child_count() == 5, "五张手牌生成五个卡面")
	var views: Array[CardView] = []
	for child in layer.get_children():
		if child is CardView:
			views.append(child)
	_check(views.size() == 5, "手牌子节点均为 CardView")
	if views.size() == 5:
		_check(views[0].position.x < views[4].position.x, "手牌从左到右展开")
		_check(absf(views[0].rotation) > 0.01, "外侧手牌有扇形旋转")
		_check(views[2].z_index < 100, "普通手牌 z_index 正常")

	var hint: ColorRect = gui.get_node("%DropHint")
	_check(not hint.visible, "拖牌提示默认隐藏")
	views[0].drag_started.emit(hand[0])
	_check(hint.visible, "拖牌时显示降饱和提示")
	views[0].drag_ended.emit()
	_check(not hint.visible, "拖牌结束后隐藏提示")

	hand.remove_at(0)
	gui.update_hand(hand)
	await create_timer(0.35).timeout
	_check(layer.get_child_count() == 4, "手牌减少后移除对应卡面")

	gui.queue_free()
	await process_frame
	for instance in all_instances:
		if is_instance_valid(instance):
			instance.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("FIGHTING GUI TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
