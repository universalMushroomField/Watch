class_name CollectionEffectRelay
extends Node

func attach(bag: RunBackpack, battle: BaseFight) -> void:
	for item in bag.items:
		battle.collection_rules.append_array(item.effects)
