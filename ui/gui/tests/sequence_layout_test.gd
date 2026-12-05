extends SceneTree

var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var selector := SequenceSelector.new()
	root.add_child(selector)
	var symbols: Array[CardSequence.Symbol] = [CardSequence.Symbol.RED, CardSequence.Symbol.BLUE, CardSequence.Symbol.YI]
	selector.display(symbols, [0, 1, 2], 2, 0, 1)
	await process_frame
	await process_frame
	_check(selector.get_theme_constant("separation") == 0, "序列按钮之间无间距")
	var buttons: Array[Button] = []
	for child in selector.get_children():
		if child is Button:
			buttons.append(child)
	_check(buttons.size() == 3, "三个符号生成三个容器")
	var xs: Array[float] = []
	for button in buttons:
		xs.append(button.position.x)
		_check(button.size.x == 40.0, "序列容器固定 40 像素宽")
	_check(xs.size() == 3 and is_equal_approx(xs[1] - xs[0], 40.0) and is_equal_approx(xs[2] - xs[1], 40.0), "序列容器无缝相接")
	selector.queue_free()
	if _failures == 0:
		print("SEQUENCE LAYOUT TEST PASSED")
		quit(0)
	else:
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
