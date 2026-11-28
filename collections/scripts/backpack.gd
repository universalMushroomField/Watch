class_name RunBackpack
extends Node

signal acquired(item: Collectible)
var gold := 0
var items: Array[Collectible] = []

func acquire(item: Collectible) -> bool:
	if item == null or items.has(item):
		return false
	items.append(item)
	acquired.emit(item)
	return true
