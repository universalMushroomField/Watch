## 保存角色当前卡组和可获得的奖励卡池。
class_name CardDeck
extends Resource

## 回合开始时的抽牌数量。
@export var turn_draw_count: int = 0
## 战斗的序列长度上限，-1 表示不限。
@export var sequence_limit: int = -1
## 回合结束时保留的序列尾部符号数量。
@export_range(0, 32, 1, "or_greater") var sequence_carryover: int = 0

## 进入战斗时使用的卡牌列表，允许同一张牌出现多次。
@export var cards: Array[CardData] = []
## 所选角色可获得的奖励卡牌。
@export var reward_pool: Array[CardData] = []


## 将卡池中的奖励牌加入卡组，空资源或卡池外的牌会返回 false。
func add_reward(card: CardData) -> bool:
	if card == null or not reward_pool.has(card):
		return false
	cards.append(card)
	return true


## 序列化为存档字典。卡牌按资源路径保存，读档时重新加载同一份 .tres。
func to_dict() -> Dictionary:
	return {
		"turn_draw_count": turn_draw_count,
		"sequence_limit": sequence_limit,
		"sequence_carryover": sequence_carryover,
		"cards": _card_paths(cards),
		"reward_pool": _card_paths(reward_pool),
	}


static func from_dict(data: Dictionary) -> CardDeck:
	var deck := CardDeck.new()
	deck.turn_draw_count = int(data.get("turn_draw_count", 0))
	deck.sequence_limit = int(data.get("sequence_limit", -1))
	deck.sequence_carryover = int(data.get("sequence_carryover", 0))
	deck.cards.assign(_load_cards(data.get("cards", [])))
	deck.reward_pool.assign(_load_cards(data.get("reward_pool", [])))
	return deck


static func _card_paths(source: Array[CardData]) -> Array[String]:
	var result: Array[String] = []
	for card in source:
		if card != null and not card.resource_path.is_empty():
			result.append(card.resource_path)
	return result


static func _load_cards(paths: Array) -> Array[CardData]:
	var result: Array[CardData] = []
	for path in paths:
		var card := load(String(path)) as CardData
		if card != null:
			result.append(card)
		else:
			push_warning("读档时找不到卡牌资源：%s" % path)
	return result
