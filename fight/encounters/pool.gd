class_name EnemyPool
extends Resource

@export var groups: Array[EnemyGroup] = []
@export var boss: PackedScene

func choose(stage: int, kind: MapNode.Type, rng: RandomNumberGenerator) -> EnemyGroup:
	var candidates: Array[EnemyGroup] = []
	for group in groups:
		if group.difficulty == stage:
			candidates.append(group)
	var selected := candidates[rng.randi_range(0, candidates.size() - 1)].duplicate() as EnemyGroup
	if kind == MapNode.Type.BOSS:
		selected.enemies[0] = boss
	elif kind == MapNode.Type.ELITE:
		selected.enemies.append(selected.enemies[0])
	var premium := 0
	if kind == MapNode.Type.ELITE:
		premium = 2
	elif kind == MapNode.Type.BOSS:
		premium = 4
	selected.attack_budget += 2 * stage + premium
	selected.armor_budget += stage + premium
	return selected
