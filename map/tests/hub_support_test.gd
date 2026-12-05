extends SceneTree
## 枢纽面板：本幕第一个枢纽给一次支援，用掉之后只剩传送说明。
## 枢纽不能直接套「支援」面板 —— 玩家会以为枢纽本身就是个支援点。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://ui/gui_map/map_view.tscn")
	var view = scene.instantiate()
	var state := RunState.new()
	state.name = "RunState"
	state.run_seed = 4242
	view.run_state = state
	view.add_child(state)
	root.add_child(view)
	await process_frame
	await process_frame
	var texts := GameText.shared()

	# 1. 首次进入：标题是「枢纽」，顶部是那句说明，动作按三组摆开。
	var hub := MapNode.new()
	hub.id = 9101
	hub.type = MapNode.Type.HUB
	hub.support_choices = 1
	hub.support_available = true
	view._show_hub(hub)
	await process_frame
	_check(view._panel_title.text == "枢纽", "首次进入枢纽的标题是「枢纽」（%s）" % view._panel_title.text)
	_check(_has_text(view, texts.hub_support_intro), "显示枢纽说明句")
	_check(not _has_text(view, texts.travel_hint), "不复用支援节点以外的提示")
	for group in ["卡组", "战场", "收获"]:
		_check(_has_text(view, group), "支援动作按「%s」分组" % group)
	_check(_has_text(view, "从奖励池随机展示六张牌，选择一张加入卡组。"), "效果说明直接写在按钮下面")
	_check(_find_button(view, "补给支援") != null, "有补给支援")
	_check(_find_button(view, "强化支援") != null, "有强化支援")
	_check(_find_button(view, "获得一件收集品") != null, "有获得收集品")
	_check(_find_button(view, "离开支援") == null, "枢纽里不叫「离开支援」")
	_check(_find_button(view, "离开") != null, "枢纽里是「离开」")

	# 2. 支援用掉之后：同一枢纽只剩传送说明。
	hub.support_available = false
	view._show_hub(hub)
	await process_frame
	_check(view._panel_title.text == "枢纽", "用掉支援后标题仍是「枢纽」")
	_check(_has_text(view, texts.hub_activated_text), "用掉支援后显示传送说明")
	_check(_find_button(view, "补给支援") == null, "用掉支援后不再给支援动作")
	var close_button := _find_button(view, texts.close_panel_action)
	_check(close_button != null, "只剩一个返回地图按钮")

	# 3. 支援节点本身：标题是「支援」，不显示枢纽说明。
	var support := MapNode.new()
	support.id = 9102
	support.type = MapNode.Type.SUPPORT
	support.support_choices = 1
	support.support_available = true
	view._show_support(support)
	await process_frame
	_check(view._panel_title.text == "支援", "支援节点的标题是「支援」")
	_check(not _has_text(view, texts.hub_support_intro), "支援节点不显示枢纽说明")
	_check(_has_text(view, texts.support_single_hint), "只有一次时写「可执行 1 项」")
	_check(_find_button(view, "离开支援") != null, "支援节点仍是「离开支援」")

	view.queue_free()
	_finish()


func _has_text(view, text: String) -> bool:
	for child in view._choices.get_children():
		if child is Label and (child as Label).text == text:
			return true
		if child is Button and (child as Button).text == text:
			return true
	return false


func _find_button(view, prefix: String) -> Button:
	for child in view._choices.get_children():
		if child is Button and (child as Button).text.begins_with(prefix):
			return child
	return null


func _check(condition: bool, message: String) -> void:
	if condition:
		print(" ok  %s" % message)
		return
	_failures.append(message)
	printerr("FAIL - %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("HUB SUPPORT TEST PASSED")
		quit(0)
		return
	printerr("HUB SUPPORT TEST FAILED: %d 项" % _failures.size())
	quit(1)
