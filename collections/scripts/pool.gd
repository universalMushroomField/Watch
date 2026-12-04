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
	return candidates[rng.randi_range(0, candidates.size() - 1)]

func claim(item: Collectible) -> bool:
	return catalog.has(item) and backpack != null and backpack.acquire(item)
