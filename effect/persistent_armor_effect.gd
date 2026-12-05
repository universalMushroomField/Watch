## 本场战斗内保留，直到被伤害消耗。
class_name PersistentArmorEffect
extends ArmorEffect

func describe(_context: Dictionary = {}) -> String:
	return "获得%d点持续护甲。" % amount

func apply(_sequence: CardSequence, context: Dictionary) -> void:
	var player := context.get(&"player") as Character
	if is_instance_valid(player):
		var gained := amount
		if amount > 0:
			gained += player.armor_bonus
		player.persistent_armor += maxi(gained, 0)
