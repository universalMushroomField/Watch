## 商店的全部可调数值。场景只读这里，改价格/数量不需要动 UI 脚本。
class_name ShopConfig
extends Resource

## 每次刷新货架上卡牌的数量。
@export_range(1, 6) var card_slots: int = 3
## 每次刷新货架上收藏品的数量。
@export_range(0, 4) var collectible_slots: int = 2
## 单张卡牌的售价。
@export_range(0, 999) var card_price: int = 45
## 单个收藏品的售价。
@export_range(0, 999) var collectible_price: int = 55
## 刷新一次货架的价格。
@export_range(0, 999) var refresh_price: int = 15
## 恢复服务每次恢复的生命。
@export_range(1, 999) var heal_amount: int = 20
## 恢复服务的三档价格；使用一次后永久进入下一档。
@export var heal_prices: PackedInt32Array = PackedInt32Array([30, 45, 65])
## 销毁牌的三档价格；使用一次后永久进入下一档。
@export var destroy_prices: PackedInt32Array = PackedInt32Array([25, 40, 60])


## 取某一档价格；数组为空时返回 0。
func price_at(prices: PackedInt32Array, tier: int) -> int:
	if prices.is_empty():
		return 0
	return prices[clampi(tier, 0, prices.size() - 1)]


## 服务最多能涨到几档（至少 1）。
func max_price_tier() -> int:
	return maxi(1, mini(heal_prices.size(), destroy_prices.size()))
