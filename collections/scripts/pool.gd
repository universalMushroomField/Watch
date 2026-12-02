class_name CollectionPool
extends Node

@export var catalog: Array[Collectible] = [
	preload("res://collections/data/field_notes.tres"),
	preload("res://collections/data/field_badge.tres"),
]
var backpack: RunBackpack

func available() -> Array[Collectible]:
	var result: Array[Collectible] = []
	for item in catalog:
		if item != null and not backpack.items.has(item) and not result.has(item):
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
	return catalog.has(item) and backpack.acquire(item)
