extends SceneTree

## 藏品栏：横向显示已获得藏品，点击复用获取详情弹窗。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bar := (load("res://ui/gui/collection_bar.tscn") as PackedScene).instantiate()
	root.add_child(bar)
	var bag := RunBackpack.new()
	bag.acquire(load("res://collections/data/shrapnel_shell.tres") as Collectible)
	bag.acquire(load("res://collections/data/acute_suppressant.tres") as Collectible)
	bar.bind(bag)
	await process_frame
	_check(bar.visible, "有藏品时藏品栏显示")
	_check(bar.get_child_count() == 2, "两件藏品生成两个按钮")
	var first := bar.get_child(0) as Button
	_check(first != null and first.has_node("Face"), "藏品按钮带发光面板")
	_check(first.custom_minimum_size.x >= 60.0 and first.custom_minimum_size.y >= 60.0, "藏品按钮尺寸可读")
	if first != null:
		first.pressed.emit()
		await process_frame
		var detail = get_first_node_in_group("acquisition_details")
		_check(detail != null, "点击藏品打开详情")
		if detail != null:
			var confirm := detail.find_child("Confirm", true, false) as Button
			_check(confirm != null and confirm.text == "关闭", "详情按钮为关闭")
			(detail.find_child("Cancel", true, false) as Button).pressed.emit()
			await process_frame
	bar.queue_free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		push_error(message)


func _finish() -> void:
	if _failures.is_empty():
		print("COLLECTION BAR TEST PASSED")
		quit(0)
	else:
		quit(1)
