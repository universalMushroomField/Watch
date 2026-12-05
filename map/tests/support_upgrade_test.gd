extends SceneTree
## 支援节点强化支援测试：面板给「强化支援」入口，选中一张牌免费升 1 级并占用一次支援次数。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://ui/gui_map/map_view.tscn")
	_check(scene != null, "地图场景可以加载")
	if scene == null:
		_finish()
		return
	var view = scene.instantiate()
	var state := RunState.new()
	state.name = "RunState"
	state.run_seed = 4242
	view.run_state = state
	view.add_child(state)
	root.add_child(view)
	await process_frame
	await process_frame

	var node := MapNode.new()
	node.id = 9001
	node.type = MapNode.Type.SUPPORT
	node.support_choices = 2
	node.support_available = true
	view._show_support(node)
	await process_frame

	var upgrade_button := _find_button(view, "强化支援")
	_check(upgrade_button != null, "支援面板提供强化支援入口")
	if upgrade_button == null:
		_finish()
		return
	_check(not upgrade_button.disabled, "有可升级的牌时入口可用")
	upgrade_button.pressed.emit()
	await process_frame

	var candidate: Button = null
	var candidate_index := -1
	var slots: Array[int] = view.run_state.player.upgradable_slots()
	if not slots.is_empty():
		candidate_index = slots[0]
	var node_card: CardData = view.run_state.player.deck.cards[candidate_index]
	var before_level := node_card.slot_level()
	for child in view._choices.get_children():
		if child is Button and (child as Button).text.contains("→"):
			candidate = child
			break
	_check(candidate != null, "强化支援列出可升级的牌")
	if candidate == null:
		_finish()
		return
	_check(candidate.text.begins_with(node_card.face_name()), "按钮写出升级前的牌名（%s）" % candidate.text)
	_check(candidate.text.ends_with("Lv%d" % (before_level + 1)), "按钮写出升级后的等级（%s）" % candidate.text)
	_check(candidate.tooltip_text.contains("。"), "按钮 tooltip 是升级后的说明")

	candidate.pressed.emit()
	await process_frame
	var after_level: int = view.run_state.player.deck.cards[candidate_index].slot_level()
	_check(after_level == before_level + 1, "选中的牌升了 1 级")
	_check(node.support_choices_used == 1, "强化支援占用一次支援次数")
	_check(view._status_label.text.contains("强化支援"), "状态栏提示强化结果（%s）" % view._status_label.text)
	upgrade_button = _find_button(view, "强化支援")
	_check(upgrade_button != null, "剩一次支援时入口还在")

	# 把一张牌升到 3 级后，它不再出现在候选里。
	var index2: int = view.run_state.player.upgradable_slots()[0]
	view.run_state.player.upgrade_card_at(index2)
	view.run_state.player.upgrade_card_at(index2)
	view._show_support(node)
	await process_frame
	_find_button(view, "强化支援").pressed.emit()
	await process_frame
	var maxed_name: String = view.run_state.player.deck.cards[index2].face_name()
	for child in view._choices.get_children():
		if child is Button and (child as Button).text.begins_with(maxed_name):
			_check(false, "满级牌不再出现在强化候选里")
	_finish()


func _find_button(view, text: String) -> Button:
	for child in view._choices.get_children():
		if child is Button and (child as Button).text.begins_with(text):
			return child
	return null


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("SUPPORT UPGRADE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
