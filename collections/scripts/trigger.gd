class_name CollectionTrigger
extends Resource

## 触发目标选择；「无知之眼」用它选中敌方当前意图伤害最高者。
enum TargetMode { NONE, HIGHEST_INTENT }

@export var stage := BattlePhase.Stage.START
## -1 表示不限制生命。每次进入所选阶段时读取实时生命。
@export var health_at_most: int = -1
@export var once_per_battle := true
## 大于 0 时改为按回合间隔触发，并在每个玩家回合开始时结算。
@export var repeat_every_rounds: int = 0
## 每场战斗最多触发次数；-1 不限。
@export var max_triggers: int = -1
## 每次触发后效果数值衰减；用于守望者碎旗。
@export var decay_per_trigger: int = 0
@export var target_mode := TargetMode.NONE
@export var effects: Array[Effect] = []
