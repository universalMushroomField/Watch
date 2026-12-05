## 本场战斗内保留，直到被伤害消耗。
class_name PersistentArmorEffect
extends ArmorEffect

func describe(context: Dictionary = {}) -> String:
	var bonus := int(context.get(&"armor_bonus", 0))
	return "获得%s。" % CardText.with_bonus(amount, bonus, "点持续护甲")

func apply(_sequence: CardSequence, context: Dictionary) -> void:
	var player := context.get(&"player") as Character
	if is_instance_valid(player):
		var gained := amount
		if amount > 0:
			gained += player.armor_bonus
		player.persistent_armor += maxi(gained, 0)
