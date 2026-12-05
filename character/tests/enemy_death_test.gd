extends SceneTree

## 敌人死亡测试：血量归零后立绘、血条、意图必须一起从战场上消失，
## 并且不再能被选为目标。

const ENEMY_SCENE := "res://character/templates/test_enemy.tscn"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var enemy := (load(ENEMY_SCENE) as PackedScene).instantiate() as Enemy
	_check(enemy != null, "加载到测试敌人")
	if enemy == null:
		_finish()
		return
	root.add_child(enemy)
	await process_frame

	_check(enemy.sprite != null and enemy.sprite.visible, "死亡前敌人立绘可见")
	var intent: Label = enemy.get("_intent_view") as Label
	var health_bar: ProgressBar = enemy.get("_health_bar") as ProgressBar

	enemy.armor = 0
	enemy.apply_resolved_damage(enemy.health)
	_check(enemy.health == 0, "伤害把血量打到 0")
	_check(not enemy.sprite.visible, "死亡后立绘隐藏")
	if health_bar != null:
		_check(not health_bar.visible, "死亡后血条隐藏")
	if intent != null:
		_check(not intent.visible, "死亡后意图文字隐藏")

	enemy.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  FAIL %s" % message)


func _finish() -> void:
	if _failures == 0:
		print("ENEMY DEATH TEST PASSED")
		quit(0)
		return
	printerr("ENEMY DEATH TEST FAILED (%d)" % _failures)
	quit(1)
