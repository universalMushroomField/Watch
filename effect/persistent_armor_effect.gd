## 本场战斗内保留，直到被伤害消耗。
class_name PersistentArmorEffect
extends ArmorEffect

func apply(_sequence: CardSequence, context: Dictionary) -> void:
	var player := context.get(&"player") as Character
	if is_instance_valid(player):
		player.persistent_armor += amount
