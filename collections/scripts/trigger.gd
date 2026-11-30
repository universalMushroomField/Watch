class_name CollectionTrigger
extends Resource

@export var stage := BattlePhase.Stage.START
## -1 表示不限制生命。每次进入所选阶段时读取实时生命。
@export var health_at_most: int = -1
@export var once_per_battle := true
@export var effects: Array[Effect] = []
