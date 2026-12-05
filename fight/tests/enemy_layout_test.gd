extends SceneTree

## 敌人站位：首领固定在队列最右侧，相邻精灵按人数收紧间距。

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
	var expected := [20, 3, -13, -30, -30]
	for count in range(2, 7):
		_check(fight._enemy_spacing(count) == expected[count - 2], "%d 名敌人间距正确" % count)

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
