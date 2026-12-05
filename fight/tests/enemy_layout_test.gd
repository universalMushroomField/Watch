extends SceneTree

## 敌人站位：首领固定在队列最右侧，敌人精灵间距收紧到 200。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fight := BaseFight.new()
	var boss := Enemy.new()
	boss.is_boss = true
	var guard_a := Enemy.new()
	var guard_b := Enemy.new()
	var group: Array[Enemy] = [boss, guard_a, guard_b]
	fight.enemies = group

	var order := fight._enemy_visual_order()
	_check(order == [1, 2, 0], "首领从队首移到队列最右侧")
	_check(is_equal_approx(fight.enemy_spacing, 200.0), "敌人间距收紧到 200")

	# prepare() 用 order 从右向左排：最后一项是 offset 0，即最右侧锚点。
	var anchor_x := 1000.0
	var positions: Array[float] = []
	for slot_index in order.size():
		positions.append(anchor_x + (slot_index - order.size() + 1) * fight.enemy_spacing)
	_check(positions[0] < positions[1] and positions[1] < positions[2], "敌人从左到右依次排开")
	_check(is_equal_approx(positions[order.size() - 1], anchor_x), "最右侧锚点留给最后一个槽位")
	_check(order[order.size() - 1] == 0, "首领占用最右侧锚点")

	fight.free()
	boss.free()
	guard_a.free()
	guard_b.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("ENEMY LAYOUT TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
