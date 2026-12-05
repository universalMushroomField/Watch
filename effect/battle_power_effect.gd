## 本场战斗内提高玩家的「战斗能力」。
class_name BattlePowerEffect
extends Effect

@export var amount: int = 1


func describe(_context: Dictionary = {}) -> String:
	return "本场战斗战斗能力+%d。" % amount

func can_apply(context: Dictionary) -> bool:
	return context.get(&"player") is Character


func apply(_sequence: CardSequence, context: Dictionary) -> void:
	var player := context.get(&"player") as Character
	if is_instance_valid(player):
		player.damage_bonus += amount
