class_name EnemyGroup
extends Resource

@export_range(0, 5) var difficulty: int
## 全组两回合攻防循环的总预算。独立测试战斗沿用场景自身数值。
@export var attack_budget := 5
@export var armor_budget := 4
@export var enemies: Array[PackedScene] = []
