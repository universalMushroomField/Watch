extends SceneTree

## 越靠右的敌人绘制越靠前；首领与右侧卫兵按 20px 边缘间距排开，
## 画面前后与点选优先级一致。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fight := load("res://fight/templates/base_fight.tscn").instantiate() as BaseFight
	root.add_child(fight)
	await process_frame

	var group := EnemyGroup.new()
	group.enemies = [
		load("res://fight/encounters/executioner.tscn"),
		load("res://fight/encounters/executioner_guard.tscn"),
		load("res://fight/encounters/executioner_guard.tscn"),
	]
	fight.load_group(group)
	await process_frame
	fight.prepare()
	await process_frame

	var boss := fight.enemies[0]
	var right_guard := fight.enemies[2]
	var boss_rect := boss.get_sprite_rect()
	var guard_rect := right_guard.get_sprite_rect()
	_check(boss.z_index > right_guard.z_index, "右侧首领的 z_index 高于左侧卫兵")
	_check(boss_rect.position.x > guard_rect.position.x, "首领位于最右侧")
	_check(is_equal_approx(boss_rect.position.x - guard_rect.end.x, 20.0),
		"首领左边缘与右侧卫兵右边缘间距 20px（实际 %.1f）"
		% (boss_rect.position.x - guard_rect.end.x))

	# 20px 边缘间距小于双方各 18px 的命中外扩，重叠处仍应选中前面的首领。
	var hit_overlap := boss_rect.grow(Character.HIT_MARGIN).intersection(
		guard_rect.grow(Character.HIT_MARGIN))
	_check(hit_overlap.size.x > 0.0, "命中范围仍覆盖首领与右侧卫兵的间隙")
	if hit_overlap.size.x > 0.0:
		var gui := fight.fight_ui as FightingGui
		var picked := gui._enemy_at(hit_overlap.get_center())
		_check(picked == boss, "间隙处命中绘制在前的首领（实际 %s）"
			% (picked.character_name if picked != null else "<null>"))

	fight.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("ENEMY DRAW ORDER TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
