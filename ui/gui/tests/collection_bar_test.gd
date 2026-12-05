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
	bag.acquire(load("res://collections/data/bio_saw.tres") as Collectible)
	bar.bind(bag, func() -> int: return 2)
	await process_frame
	var grid := bar.get_node("Grid") as HBoxContainer
	_check(bar.visible, "有藏品时藏品栏显示")
	_check(grid != null, "藏品栏使用动态单行容器")
	_check(bar.size.y <= 60.1, "藏品栏保持单行高度")
	_check(bar.size.x < 400.0, "藏品栏宽度随藏品数量收缩")
	_check(bar.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN, "藏品栏从左侧紧贴内容")
	_check(grid.alignment == BoxContainer.ALIGNMENT_BEGIN, "藏品从左向右排列")
	_check(grid.get_child_count() == 2, "两件藏品生成两个控件")
	var first := grid.get_child(0) as Button
	_check(first != null and first.has_node("Face"), "藏品按钮带发光面板")
	_check(first.custom_minimum_size.x >= 60.0 and first.custom_minimum_size.y >= 60.0, "藏品按钮尺寸可读")
	var saw_widget := grid.get_child(1)
	_check(saw_widget.get_node("Face/Counter").visible, "周期藏品显示计数")
	_check(saw_widget.get_node("Face/Counter").text == "0/2", "计数按回合对周期取模")
	bar.set_round(3)
	_check(saw_widget.get_node("Face/Counter").text == "1/2", "回合推进后更新计数")
	if first != null:
		first.pressed.emit()
		await process_frame
		var detail = get_first_node_in_group("acquisition_details")
		_check(detail != null, "点击藏品打开详情")
		if detail != null:
			_check(detail.find_child("CollectibleStamp", true, false) == null, "获取藏品详情不再使用垫图")
			# 收藏品栏点开的是「查看」模式：被动藏品没有可点的动作，只剩一个「关闭」。
			var confirm := detail.find_child("Confirm", true, false) as Button
			var close := detail.find_child("Cancel", true, false) as Button
			_check(close != null and close.text == "关闭", "详情按钮为关闭")
			_check(confirm != null and not confirm.visible, "查看模式不显示确认按钮")
			_check(not _label_texts(detail).contains("领取"), "详情不问「是否领取」")
			(detail.find_child("Cancel", true, false) as Button).pressed.emit()
			await process_frame
	bar.queue_free()
	_finish()


func _label_texts(detail: Node) -> String:
	var parts := PackedStringArray()
	for node in detail.find_children("*", "Label", true, false):
		parts.append((node as Label).text)
	return "\n".join(parts)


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
