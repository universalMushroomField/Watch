## 对选中敌人或敌人列表造成伤害。
class_name DamageEffect
extends Effect

@export var amount: int = 0
@export var all_enemies: bool = false


func describe() -> String:
	if all_enemies:
		return "对每个敌人造成%d点伤害。" % amount
	return "造成%d点伤害。" % amount

func requires_target() -> bool:
	return not all_enemies


func can_apply(context: Dictionary) -> bool:
	if all_enemies:
		return context.get(&"enemies") is Array
	var target = context.get(&"target")
	return target is Character and target.health > 0


func prepare(_sequence: CardSequence, context: Dictionary) -> Callable:
	var source := context.get(&"player") as Character
	var targets: Array = context[&"enemies"] if all_enemies else [context[&"target"]]
	var hits: Array[Callable] = []
	var shield_total := 0
	for target in targets:
		if target is Character:
			var total := amount
			if source != null:
				total += source.damage_bonus
				if target.armor > 0 or target.persistent_armor > 0:
					total += source.armored_damage_bonus
			var damage: int = target.prepare_damage(maxi(total, 0), source)
			if damage > 0:
				hits.append(target.apply_resolved_damage.bind(damage))
				if source != null and source.coupling_pending > 0:
					source.coupling_pending -= 1
					shield_total += damage
	if shield_total > 0:
		hits.append(func() -> void:
			if is_instance_valid(source):
				source.armor += shield_total)
	return func() -> void:
		for hit in hits:
			if hit.is_valid():
				hit.call()
