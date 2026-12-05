## 「拟生锯盘」的耦合：下一张造成伤害的牌按最终伤害转化为护甲。
class_name CouplingEffect
extends Effect

func describe(_context: Dictionary = {}) -> String:
	return "下一张造成伤害的牌按最终伤害转化为护甲。"

func can_apply(context: Dictionary) -> bool:
	return context.get(&"player") is Character


func apply(_sequence: CardSequence, context: Dictionary) -> void:
	var player := context.get(&"player") as Character
	if is_instance_valid(player):
		player.coupling_pending += 1
