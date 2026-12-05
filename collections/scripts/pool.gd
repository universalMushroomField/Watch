class_name CollectionPool
extends Node

@export var catalog: Array[Collectible] = [
	preload("res://collections/data/field_badge.tres"),
	preload("res://collections/data/useless_key.tres"),
	preload("res://collections/data/bio_saw.tres"),
	preload("res://collections/data/shrapnel_shell.tres"),
	preload("res://collections/data/guerrilla_helmet.tres"),
	preload("res://collections/data/crystal_limb.tres"),
	preload("res://collections/data/bloodstained_scroll.tres"),
	preload("res://collections/data/supply_list.tres"),
	preload("res://collections/data/swarm_survey.tres"),
	preload("res://collections/data/rusty_blade.tres"),
	preload("res://collections/data/acute_suppressant.tres"),
	preload("res://collections/data/calcified_mycelium.tres"),
	preload("res://collections/data/eye_of_ignorance.tres"),
	preload("res://collections/data/surging_amber.tres"),
	preload("res://collections/data/watchers_torn_banner.tres"),
]
var backpack: RunBackpack
## 当前地图类型，用于过滤只在特定 Boss 地图出现的 3 级藏品。
var current_map_type := -1

func available() -> Array[Collectible]:
	var result: Array[Collectible] = []
	if backpack == null:
		return result
	for item in catalog:
		if item == null or backpack.items.has(item) or result.has(item):
			continue
		if backpack.is_used(item):
			continue
		if item.required_map >= 0 and current_map_type >= 0 and item.required_map != current_map_type:
			continue
		result.append(item)
	return result

func offer(config: CollectionRewardConfig, rng: RandomNumberGenerator) -> Collectible:
	var candidates := available()
	if config.mode == CollectionRewardConfig.Mode.NONE or candidates.is_empty():
		return null
	if config.mode == CollectionRewardConfig.Mode.SPECIFIED:
		return config.specified if candidates.has(config.specified) else null
	return pick_weighted(candidates, rng)


## 按藏品等级权重（55/35/10）从候选里挑一件；等级越高越稀有。
static func pick_weighted(items: Array[Collectible], rng: RandomNumberGenerator) -> Collectible:
	var tuning := LevelTuning.shared()
	var total := 0
	for item in items:
		total += tuning.weight_of(item.level if item != null else 1)
	if total <= 0:
		return null
	var pick := rng.randi_range(1, total)
	for item in items:
		pick -= tuning.weight_of(item.level if item != null else 1)
		if pick <= 0:
			return item
	return items[items.size() - 1]

## 收藏品入包；一次性藏品同时记下本局档位。
## [param level] 已经掷好的使用档位（>0 时直接用）；[param rng] 用于现掷档位，
## 留空时用一条临时随机流，调用方应尽量传入本局的随机流以便复现。
func claim(item: Collectible, rng: RandomNumberGenerator = null, level := -1) -> bool:
	if not catalog.has(item) or backpack == null or not backpack.acquire(item):
		return false
	if item.use_levels > 1:
		backpack.assign_level(item, level if level > 0 else roll_use_level(item, rng))
	return true


## 掷一个使用档位但不写进背包：奖励/商店在展示阶段就要定档。
func roll_use_level(item: Collectible, rng: RandomNumberGenerator = null) -> int:
	if item == null:
		return 1
	if item.use_levels <= 1:
		return 1
	var generator := rng
	if generator == null:
		generator = RandomNumberGenerator.new()
		generator.randomize()
	return LevelTuning.shared().roll_level(generator, item.use_levels)
