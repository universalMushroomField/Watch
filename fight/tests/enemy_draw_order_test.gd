extends SceneTree

## 越靠右的敌人绘制越靠前；重叠命中时优先选前方首领。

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
	_check(boss.z_index > right_guard.z_index, "右侧首领的 z_index 高于左侧卫兵")
	_check(boss.get_sprite_rect().position.x > right_guard.get_sprite_rect().position.x,
		"首领位于最右侧")
	var overlap := boss.get_sprite_rect().intersection(right_guard.get_sprite_rect())
	_check(overlap.size.x > 0.0, "首领与右侧卫兵精灵有重叠")
	if overlap.size.x > 0.0:
		var gui := fight.fight_ui as FightingGui
		var picked := gui._enemy_at(overlap.get_center())
		_check(picked == boss, "重叠处命中绘制在前的首领（实际 %s）"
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
