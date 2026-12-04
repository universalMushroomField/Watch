class_name CollectionBonus
extends Resource

## 获得时永久修改单局玩家数值；重复获得同一藏品不会重复叠加。
@export var max_health_delta: int
## 「战斗能力」：玩家每次造成伤害时附加的固定伤害。
@export var battle_power_delta: int
## 「后勤能力」：玩家每次获得护甲时附加的固定护甲。
@export var logistics_power_delta: int
## 攻击已有护盾/持续甲的目标时追加的伤害。
@export var armored_damage_bonus: int
## 敌方攻击意图的伤害修正（负数为降低）。
@export var intent_damage_delta: int
## 敌方防御意图的护甲修正（负数为降低）。
@export var intent_armor_delta: int
## 每场胜利后恢复的生命。
@export var post_battle_heal: int
## 每移动到一个非战斗节点，为下一场战斗累积的卡牌伤害。
@export var calcium_damage_per_non_battle: int
## 每两场胜利永久增加的战斗能力。
@export var battle_power_per_two_battles: int
## 获得时按牌组顺序标记多少张牌，使其打出后压入一个攻符号。
@export var mark_attack_cards: int


func apply(player: RunPlayerState) -> void:
	if player == null:
		return
	if max_health_delta != 0:
		player.change_max_health(max_health_delta)
	player.battle_power += battle_power_delta
	player.logistics_power += logistics_power_delta
	player.armored_damage_bonus += armored_damage_bonus
	player.intent_damage_delta += intent_damage_delta
	player.intent_armor_delta += intent_armor_delta
	player.post_battle_heal += post_battle_heal
	player.calcium_damage_per_non_battle += calcium_damage_per_non_battle
	player.battle_power_per_two_battles += battle_power_per_two_battles
	if mark_attack_cards > 0:
		player.mark_attack_cards(mark_attack_cards)
