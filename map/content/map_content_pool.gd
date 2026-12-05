## 地图节点使用的内容池：事件、商店和各类节点的占位奖励。
class_name MapContentPool
extends Resource

## 可随机到的未知事件。
@export var events: Array[MapEventData] = []
## 商店库存。
@export var shop_stock: ShopStockData
## 普通战斗活性晶珀下限。20 节点地图一幕约 6 场普通战斗、2 场精英，
## 所以收入按 32 节点时的三分之二收紧；价格表未动（商店定价见 shop_config.tres）。
@export var battle_gold_min: int = 7
## 普通战斗活性晶珀上限。
@export var battle_gold_max: int = 13
## 精英战斗活性晶珀下限。
@export var elite_gold_min: int = 17
## 精英战斗活性晶珀上限。
@export var elite_gold_max: int = 27
## 休息点恢复的生命上限比例。
@export_range(0.0, 1.0) var rest_heal_ratio: float = 0.3


## 按地点类型返回活性晶珀区间。精英和 Boss 用精英区间，其余用普通战斗区间。
## 区间按小到大返回，配置写反了也不会让 [method RandomNumberGenerator.randi_range] 报错。
func gold_range(node_type: int) -> Vector2i:
	if node_type == MapNode.Type.ELITE or node_type == MapNode.Type.BOSS:
		return Vector2i(mini(elite_gold_min, elite_gold_max), maxi(elite_gold_min, elite_gold_max))
	return Vector2i(mini(battle_gold_min, battle_gold_max), maxi(battle_gold_min, battle_gold_max))


## 按地点类型摇一次活性晶珀数量，结果只由 [param rng] 的种子决定。
func roll_gold(node_type: int, rng: RandomNumberGenerator) -> int:
	var span := gold_range(node_type)
	return rng.randi_range(span.x, span.y)


## 休息点回复的生命量，按生命上限乘 [member rest_heal_ratio] 取整，下限为 0。
func rest_heal_amount(max_health: int) -> int:
	return maxi(roundi(float(max_health) * rest_heal_ratio), 0)
