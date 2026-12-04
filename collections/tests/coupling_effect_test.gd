extends SceneTree

## 拟生锯盘：耦合把下一张伤害牌的实际伤害转成护甲。

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := Character.new()
	player.health = 20
	var target := Character.new()
	target.health = 20
	target.armor = 2
	player.coupling_pending = 1
	var effect := DamageEffect.new()
	effect.amount = 5
	var sequence := CardSequence.new()
	var context := {&"player": player, &"target": target, &"enemies": [target]}
	var operation := effect.prepare(sequence, context)
	operation.call()
	_check(target.health == 17, "实际伤害按敌方护甲扣减（%d）" % target.health)
	_check(player.armor == 3, "护甲等于最终伤害（%d）" % player.armor)
	_check(player.coupling_pending == 0, "耦合只消耗一次")
	player.armor = 0
	target.armor = 0
	var operation_again := effect.prepare(sequence, context)
	operation_again.call()
	_check(player.armor == 0, "没有耦合时不产生护甲")
	_check(player.coupling_pending == 0, "耦合不会残留")
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _finish() -> void:
	if _failures == 0:
		print("COUPLING EFFECT TEST PASSED")
		quit(0)
	else:
		quit(1)
