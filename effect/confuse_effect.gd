## 对目标敌人施加「混乱」，使其下一次行动的攻击打向自己、防御交给玩家。
class_name ConfuseEffect
extends Effect


func describe(_context: Dictionary = {}) -> String:
	return "令目标敌人混乱：下一次行动的攻击打向自己、防御交给你。"

func requires_target() -> bool:
	return true


func can_apply(context: Dictionary) -> bool:
	var target = context.get(&"target")
	return target is Enemy and target.health > 0


func apply(_sequence: CardSequence, context: Dictionary) -> void:
	var target := context.get(&"target") as Enemy
	if is_instance_valid(target):
		target.confused = true
