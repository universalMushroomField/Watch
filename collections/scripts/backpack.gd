class_name RunBackpack
extends Node

signal acquired(item: Collectible)
var gold := 0
var items: Array[Collectible] = []
## 已消耗的一次性藏品；仍留在 items 中，但不会再次进入候选池。
var used: Dictionary = {}


func acquire(item: Collectible) -> bool:
	if item == null or items.has(item):
		return false
	items.append(item)
	acquired.emit(item)
	return true


func mark_used(item: Collectible) -> void:
	if item != null:
		used[item] = true


func is_used(item: Collectible) -> bool:
	return item != null and used.has(item)
