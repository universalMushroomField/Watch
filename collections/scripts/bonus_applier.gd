class_name CollectionBonusApplier
extends Node

func bind(bag: RunBackpack, player: RunPlayerState) -> void:
	var apply_item := func(item: Collectible):
		for bonus in item.bonuses:
			if bonus != null:
				bonus.apply(player)
	for item in bag.items:
		apply_item.call(item)
	bag.acquired.connect(apply_item)
