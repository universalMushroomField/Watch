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
	# Resource.duplicate() 默认浅拷贝；先复制数组，避免首领替换污染普通遭遇模板。
	selected.enemies = selected.enemies.duplicate()
	if kind == MapNode.Type.BOSS:
		selected.enemies[0] = boss
	elif kind == MapNode.Type.ELITE:
		selected.enemies.append(selected.enemies[0])
	var premium := 0
	if kind == MapNode.Type.ELITE:
		premium = 2
	elif kind == MapNode.Type.BOSS:
		premium = 4
	# 六档崩解度压在一幕里，单档增幅要小：攻击每档 +1，护甲每两档 +1。
	selected.attack_budget += stage + premium
	selected.armor_budget += floori((stage + 1) / 2.0) + premium
	return selected
