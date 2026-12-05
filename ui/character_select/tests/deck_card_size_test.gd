extends SceneTree

## 角色选择右侧初始卡组：单张卡尺寸与抽牌堆/弃牌堆/除外堆浏览一致。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene = load("res://ui/character_select/character_select.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var roster: VBoxContainer = scene.get_node("%Roster")
	_check(roster.get_child_count() > 0, "角色选择有可选角色")
	if roster.get_child_count() == 0:
		_finish()
		return
	(roster.get_child(0) as Button).pressed.emit()
	await process_frame
	await process_frame

	var cards: HFlowContainer = scene.get_node("%Cards")
	_check(cards.get_child_count() > 0, "选择角色后展示初始卡组")
	var window_width := root.get_visible_rect().size.x
	var available := window_width * 0.86 - 48.0 - 12.0 - 32.0
	var card_width := floorf((available - 12.0 * 4.0) / 5.0)
	var scale := card_width / 128.0
	var expected := Vector2(roundf(128.0 * scale), roundf(192.0 * scale))
	for child in cards.get_children():
		_check(child.custom_minimum_size == expected,
			"初始卡组使用牌堆浏览尺寸 %s（实际 %s）" % [expected, child.custom_minimum_size])
		var card_view: CardView = null
		for node in child.find_children("*", "", true, false):
			if node is CardView:
				card_view = node
				break
		_check(card_view != null and card_view.custom_minimum_size == expected,
			"卡面本身也按牌堆浏览尺寸缩放")

	scene.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("DECK CARD SIZE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
