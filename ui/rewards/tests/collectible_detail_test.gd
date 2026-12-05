extends SceneTree
## 藏品详情窗口：从藏品栏点开时是「查看」，不能问「是否领取」。
## 三种状态（待使用 / 已用 / 被动生效）各自的按钮与提问句都要对。

const DETAIL := preload("res://ui/rewards/acquisition_detail.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Control.new()
	root.add_child(host)
	await process_frame
	var texts := GameText.shared()
	var backpack := RunBackpack.new()
	host.add_child(backpack)
	var scroll := load("res://collections/data/bloodstained_scroll.tres") as Collectible
	var key := load("res://collections/data/useless_key.tres") as Collectible
	var blade := load("res://collections/data/rusty_blade.tres") as Collectible
	backpack.acquire(scroll)
	backpack.acquire(key)
	backpack.acquire(blade)
	backpack.mark_used(key)

	# 1. 状态句
	_check(backpack.status_of(scroll) == texts.collectible_status_unused, "一次性藏品未用时写「待使用」")
	_check(backpack.status_of(key) == texts.collectible_status_used, "用过的藏品写「已用」")
	_check(backpack.status_of(blade) == texts.collectible_status_passive, "被动藏品写「生效中」")

	# 2. 待使用：查看模式，「使用」+「关闭」，提问句是「是否使用」。
	var detail := _open(host, scroll, backpack, "使用",
			texts.collectible_use_prompt_format % backpack.label_of(scroll), DETAIL.Mode.VIEW)
	var use_prompt := texts.collectible_use_prompt_format % backpack.label_of(scroll)
	_check(_has_text(detail, use_prompt), "问「是否使用」而不是「是否领取」")
	_check(not _has_text(detail, "领取"), "查看模式不出现「领取」字样")
	_check(_button(detail, "Cancel").text == "关闭", "取消按钮写「关闭」")
	_check(_button(detail, "Confirm").text == "使用", "确认按钮写「使用」")
	_check(_button(detail, "Confirm").visible, "可用时显示确认按钮")
	_check(_button(detail, "Cancel").size_flags_horizontal == Control.SIZE_SHRINK_END,
			"关闭按钮不撑满整行（会被横向拉长）")
	_check(not _button(detail, "Cancel").expand_icon, "关闭按钮的图标不拉伸")
	_check(_button(detail, "Cancel").custom_minimum_size == Vector2(152, 48),
			"关闭按钮定宽 152x48")
	_check(_button(detail, "Confirm").theme_type_variation == &"PrimaryButton",
			"使用按钮走主题 PrimaryButton")
	_check(_button(detail, "Confirm").size_flags_horizontal == Control.SIZE_SHRINK_END,
			"使用按钮不撑满整行")
	var action_row := _button(detail, "Cancel").get_parent() as HBoxContainer
	_check(action_row != null and action_row.alignment == BoxContainer.ALIGNMENT_END, "按钮行靠右对齐")
	# `present()` 见到同名子节点就直接返回，所以这里必须立刻 free，不能 queue_free。
	detail.free()

	# 3. 已用：只有「关闭」，不问任何问题。
	detail = _open(host, key, backpack, "", backpack.status_of(key), DETAIL.Mode.VIEW)
	_check(_has_text(detail, texts.collectible_status_used), "已用时写「已用」")
	_check(not _has_text(detail, "是否"), "已用时不问「是否…」")
	_check(_button(detail, "Cancel").text == "关闭", "已用时只留「关闭」")
	_check(_button(detail, "Cancel").size_flags_horizontal == Control.SIZE_SHRINK_END,
			"只剩关闭按钮时也不撑满整行（会被横向拉长）")
	_check(not _button(detail, "Confirm").visible, "已用时隐藏确认按钮")
	# `present()` 见到同名子节点就直接返回，所以这里必须立刻 free，不能 queue_free。
	detail.free()

	# 4. 被动藏品：显示状态，没有使用入口。
	detail = _open(host, blade, backpack, "", backpack.status_of(blade), DETAIL.Mode.VIEW)
	_check(_has_text(detail, texts.collectible_status_passive), "被动藏品写「生效中」")
	_check(not _button(detail, "Confirm").visible, "被动藏品没有使用按钮")
	# `present()` 见到同名子节点就直接返回，所以这里必须立刻 free，不能 queue_free。
	detail.free()

	# 5. 领取流程的文案不受影响。
	detail = _open(host, scroll, backpack, "确认领取", "", DETAIL.Mode.ACQUIRE)
	_check(_has_text(detail, "是否领取「%s」" % backpack.label_of(scroll)), "领取流程仍问「是否领取」")
	# `present()` 见到同名子节点就直接返回，所以这里必须立刻 free，不能 queue_free。
	detail.free()

	# 6. 战斗中：按钮仍在但按不动，正文写原因（禁用的按钮收不到鼠标，tooltip 不出现）。
	detail = _open(host, scroll, backpack, "使用", backpack.status_of(scroll), DETAIL.Mode.VIEW,
			-1, texts.collectible_use_map_only)
	_check(_button(detail, "Confirm").visible, "战斗中仍然显示使用按钮")
	_check(_button(detail, "Confirm").disabled, "战斗中只作用于地图的藏品按不动")
	_check(_has_text(detail, texts.collectible_use_map_only), "正文写明只能在探索地图上使用")
	detail.free()

	# 7. 藏品栏把 in_battle 传给控件：控件据此把这些藏品判为不可用。
	var widget := (load("res://ui/gui/collectible_widget.tscn") as PackedScene).instantiate()
	host.add_child(widget)
	widget.setup(scroll, "")
	widget.bind_backpack(backpack, func(_item: Collectible) -> void: pass, true)
	await process_frame
	_check(widget._blocked_in_battle(), "战斗里卷轴被判为不可使用")
	widget._open_detail()
	# 控件把弹窗挂在 current_scene 上；测试里没有 current_scene，会挂在控件自己下面。
	var battle_detail := widget.get_node("AcquisitionDetail") as Window
	battle_detail.hide()
	_check(_button(battle_detail, "Confirm").disabled, "战斗中点开卷轴，使用按钮按不动")
	_check(_has_text(battle_detail, texts.collectible_use_map_only), "卷轴详情说明原因")
	battle_detail.free()
	widget._in_battle = false
	_check(not widget._blocked_in_battle(), "回到地图后卷轴恢复可用")
	_check(not scroll.battle_usable and not key.battle_usable and not blade.battle_usable,
			"现有藏品都不允许战斗中直接触发")

	host.queue_free()
	_finish()


func _open(host: Node, item: Collectible, backpack: RunBackpack, action_text: String,
		prompt: String, use_mode: int, price := -1, blocked := "") -> Window:
	var level := backpack.level_of(item)
	DETAIL.present(host, item, func() -> void: pass, price, action_text, level, prompt, use_mode,
			blocked)
	var dialog := host.get_node("AcquisitionDetail") as Window
	dialog.hide()
	return dialog


func _button(dialog: Window, node_name: String) -> Button:
	return dialog.find_child(node_name, true, false) as Button


func _has_text(dialog: Window, needle: String) -> bool:
	for node in dialog.find_children("*", "Label", true, false):
		if (node as Label).text.contains(needle):
			return true
	return false


func _check(condition: bool, message: String) -> void:
	if condition:
		print(" ok  %s" % message)
		return
	_failures.append(message)
	printerr("FAIL - %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("COLLECTIBLE DETAIL TEST PASSED")
		quit(0)
		return
	printerr("COLLECTIBLE DETAIL TEST FAILED: %d 项" % _failures.size())
	quit(1)
