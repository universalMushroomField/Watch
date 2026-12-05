@tool
## 卡牌与藏品的等级权重表：出现概率、商店价格系数都从这里取。
## 权重固定为 55/35/10，不随幕数或崩解度变化；每张候选独立 roll。
class_name LevelTuning
extends Resource

## 资源路径；缺失时回落到内置默认值。
const PATH := "res://cards/data/level_tuning.tres"

static var _shared: LevelTuning

## 每档的权重，下标 0 是 1 级。只对存在该档位的牌生效。
@export var weights_by_level: Array[int] = [55, 35, 10]
## 每档对商店价格的影响系数，下标 0 是 1 级。
@export var price_scales: Array[float] = [1.0, 1.5, 2.0]


## 全局共享的权重表。
static func shared() -> LevelTuning:
	if _shared == null:
		_shared = load(PATH) as LevelTuning
	if _shared == null:
		_shared = LevelTuning.new()
	return _shared


## 复制一张牌并按权重定档；奖励三选一、商店货位、支援候选都用它。
static func roll_card(card: CardData, rng: RandomNumberGenerator) -> CardData:
	if card == null:
		return null
	return card.duplicate_slot(shared().roll_level(rng, card.max_level()))


## 为一张最高 [param cap] 级的牌定级，返回 1..cap。
func roll_level(rng: RandomNumberGenerator, cap: int = CardData.MAX_LEVEL) -> int:
	if rng == null:
		return 1
	var limit := mini(cap, weights_by_level.size())
	var total := 0
	for index in limit:
		total += maxi(weights_by_level[index], 0)
	if total <= 0:
		return 1
	var pick := rng.randi_range(1, total)
	for index in limit:
		pick -= maxi(weights_by_level[index], 0)
		if pick <= 0:
			return index + 1
	return 1


## 某一档的权重；超出表格范围按最低档处理。
func weight_of(level: int) -> int:
	var index := level - 1
	if index < 0 or index >= weights_by_level.size():
		return maxi(weights_by_level[0] if not weights_by_level.is_empty() else 0, 0)
	return maxi(weights_by_level[index], 0)


## 档位对价格的影响系数。
func price_scale(level: int) -> float:
	var index := level - 1
	if index < 0 or index >= price_scales.size():
		return 1.0
	return price_scales[index]


## 按档位系数换算商店价格，向上取整。
func scaled_price(base_price: int, level: int) -> int:
	return ceili(float(base_price) * price_scale(level))
