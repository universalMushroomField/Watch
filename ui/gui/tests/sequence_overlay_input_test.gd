extends SceneTree

var failures := 0
var clicks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var gui := (load("res://ui/gui/fighting_gui.tscn") as PackedScene).instantiate() as FightingGui
	root.add_child(gui)
	var selector := gui.get_node("%SequenceSelector") as SequenceSelector
	var symbols: Array[CardSequence.Symbol] = [CardSequence.Symbol.RED]
	selector.display(symbols, [0], 1, -1, 0)
	selector.position_selected.connect(func(_index: int): clicks += 1)
	gui._sequence_dim.show()
	gui.get_node("%CancelPlay").show()
	await process_frame
	await process_frame
	var button := selector._buttons[0]
	_click(button.get_global_rect().get_center())
	await process_frame
	_check(clicks == 1, "蒙版开启时序列按钮可点击")
	_click((gui.get_node("%CancelPlay") as Control).get_global_rect().get_center())
	await process_frame
	_check(not gui._sequence_dim.visible, "取消按钮可点击并关闭蒙版")
	_check(gui.get_node("%PlayStatus").z_index > 200, "提示位于手牌和出牌动画上方")
	gui.queue_free()
	await process_frame
	print("SEQUENCE OVERLAY INPUT TEST ", "PASSED" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
