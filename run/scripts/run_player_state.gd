## 一局游戏中随地图推进的玩家状态：生命、活性晶珀和卡组。
class_name RunPlayerState
extends RefCounted

## 生命上限。
var max_health: int
## 当前生命。
var health: int
## 当前活性晶珀。
var backpack: RunBackpack
var _starting_balance: int
var gold: int:
	get:
		return backpack.gold if backpack != null else _starting_balance
	set(value):
		if backpack != null:
			backpack.gold = maxi(value, 0)
		else:
			_starting_balance = maxi(value, 0)
## 本局使用的卡组，从角色配置复制而来。
var deck: CardDeck
var collectibles: Array[Collectible]:
	get:
		return backpack.items if backpack != null else []
## 商店恢复/销毁服务的永久价格档位。每使用一次涨一档，最高档由 ShopConfig 决定。
var shop_heal_tier := 0
var shop_destroy_tier := 0

## 收藏品提供的永久战斗数值。战斗开始时复制到角色身上。
var battle_power := 0
var logistics_power := 0
var armored_damage_bonus := 0
var intent_damage_delta := 0
var intent_armor_delta := 0
var post_battle_heal := 0
## 钙化菌体：每个非战斗节点累积，进入下一场战斗后清空。
var calcium_damage_per_non_battle := 0
var next_battle_damage_bonus := 0
## 涌动之珀：每两场胜利永久增加战斗能力。
var battle_power_per_two_battles := 0
var battles_won := 0


func _init(initial_max_health: int = 70, starting_gold: int = 50, starting_deck: CardDeck = null) -> void:
	max_health = maxi(initial_max_health, 1)
	health = max_health
	gold = maxi(starting_gold, 0)
	deck = CardDeck.new()
	if starting_deck != null:
		deck.turn_draw_count = starting_deck.turn_draw_count
		deck.sequence_limit = starting_deck.sequence_limit
		deck.sequence_carryover = starting_deck.sequence_carryover
		deck.cards.assign(_copy_slots(starting_deck.cards))
		deck.reward_pool.assign(_copy_slots(starting_deck.reward_pool))


## 恢复生命，返回实际恢复量。
func heal(amount: int) -> int:
	if amount <= 0:
		return 0
	var healed := mini(amount, max_health - health)
	health += healed
	return healed


## 失去生命，返回实际损失量。
func lose_health(amount: int) -> int:
	if amount <= 0:
		return 0
	var lost := mini(amount, health)
	health -= lost
	return lost


## 改变生命上限，当前生命不会超过新的上限。
func change_max_health(delta: int) -> void:
	max_health = maxi(max_health + delta, 1)
	health = mini(health, max_health)


## 增加或扣除活性晶珀，活性晶珀不会低于 0。
func add_gold(amount: int) -> void:
	gold = maxi(gold + amount, 0)


## 支付活性晶珀，活性晶珀不足时返回 false。
func spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	return true


## 把一张牌加入本局卡组；入组的是独立副本，之后升级不会影响奖励池。
func add_card(card: CardData) -> bool:
	if card == null:
		return false
	deck.cards.append(card.duplicate_slot())
	return true


## 卡组里还能升级（未满 3 级）的牌下标。
func upgradable_slots() -> Array[int]:
	var slots: Array[int] = []
	if deck == null:
		return slots
	for index in deck.cards.size():
		var card := deck.cards[index]
		if card != null and not card.is_max_level():
			slots.append(index)
	return slots


## 把第 [param index] 张牌升一级，返回升级后的牌；下标越界或已满级时返回 null。
func upgrade_card_at(index: int) -> CardData:
	if deck == null or index < 0 or index >= deck.cards.size():
		return null
	var card := deck.cards[index]
	if card == null or card.is_max_level():
		return null
	var upgraded := card.upgraded()
	deck.cards[index] = upgraded
	return upgraded


## 按引用找到卡组里的牌并升一级，返回升级后的牌。
func upgrade_card(card: CardData) -> CardData:
	if deck == null or card == null:
		return null
	return upgrade_card_at(deck.cards.find(card))


## 给指定卡牌副本加上「援助」标记；卡组里找不到时返回 false。
func mark_assist(card: CardData) -> bool:
	if deck == null or card == null:
		return false
	var index := deck.cards.find(card)
	if index < 0:
		return false
	deck.cards[index].set_meta(CardData.META_ASSIST, true)
	return true


## 为牌组中最多 [param count] 张未标记的牌附加「攻」标记。
## 复制卡牌资源，避免修改全局奖励池里的同一份 CardData。
func mark_attack_cards(count: int) -> void:
	if count <= 0 or deck == null:
		return
	var marked := 0
	for index in deck.cards.size():
		var card := deck.cards[index]
		if card == null or card.has_meta(CardData.META_ATTACK_MARK):
			continue
		var copy := card.duplicate_slot()
		copy.set_meta(CardData.META_ATTACK_MARK, true)
		deck.cards[index] = copy
		marked += 1
		if marked >= count:
			break


## 把一份卡组里的牌都复制成独立副本，避免多张牌共用同一资源。
static func _copy_slots(source: Array[CardData]) -> Array[CardData]:
	var result: Array[CardData] = []
	for card in source:
		if card != null:
			result.append(card.duplicate_slot())
	return result


## 记录一场胜利，并结算每两场胜利的永久战斗能力增长。返回本次增长值。
func record_battle_won() -> int:
	battles_won += 1
	if battles_won % 2 != 0:
		return 0
	battle_power += battle_power_per_two_battles
	return battle_power_per_two_battles


## 当前卡组张数。
func get_deck_size() -> int:
	return deck.cards.size()


## 序列化为存档字典。收集品不在存档范围内，这里不处理 [member backpack]。
func to_dict() -> Dictionary:
	return {
		"max_health": max_health,
		"health": health,
		"gold": gold,
		"deck": deck.to_dict() if deck != null else {},
		"shop_heal_tier": shop_heal_tier,
		"shop_destroy_tier": shop_destroy_tier,
		"battle_power": battle_power,
		"logistics_power": logistics_power,
		"armored_damage_bonus": armored_damage_bonus,
		"intent_damage_delta": intent_damage_delta,
		"intent_armor_delta": intent_armor_delta,
		"post_battle_heal": post_battle_heal,
		"calcium_damage_per_non_battle": calcium_damage_per_non_battle,
		"next_battle_damage_bonus": next_battle_damage_bonus,
		"battle_power_per_two_battles": battle_power_per_two_battles,
		"battles_won": battles_won,
	}


static func from_dict(data: Dictionary) -> RunPlayerState:
	var state := RunPlayerState.new()
	state.max_health = maxi(int(data.get("max_health", state.max_health)), 1)
	state.health = clampi(int(data.get("health", state.max_health)), 0, state.max_health)
	state.gold = maxi(int(data.get("gold", 0)), 0)
	state.shop_heal_tier = maxi(int(data.get("shop_heal_tier", 0)), 0)
	state.shop_destroy_tier = maxi(int(data.get("shop_destroy_tier", 0)), 0)
	state.battle_power = int(data.get("battle_power", 0))
	state.logistics_power = int(data.get("logistics_power", 0))
	state.armored_damage_bonus = int(data.get("armored_damage_bonus", 0))
	state.intent_damage_delta = int(data.get("intent_damage_delta", 0))
	state.intent_armor_delta = int(data.get("intent_armor_delta", 0))
	state.post_battle_heal = int(data.get("post_battle_heal", 0))
	state.calcium_damage_per_non_battle = int(data.get("calcium_damage_per_non_battle", 0))
	state.next_battle_damage_bonus = int(data.get("next_battle_damage_bonus", 0))
	state.battle_power_per_two_battles = int(data.get("battle_power_per_two_battles", 0))
	state.battles_won = int(data.get("battles_won", 0))
	var deck_data: Dictionary = data.get("deck", {})
	if not deck_data.is_empty():
		state.deck = CardDeck.from_dict(deck_data)
	return state
