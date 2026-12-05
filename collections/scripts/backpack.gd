class_name RunBackpack
extends Node

signal acquired(item: Collectible)
var gold := 0
var items: Array[Collectible] = []
## 已消耗的一次性藏品；仍留在 items 中，但不会再次进入候选池。
var used: Dictionary = {}
## 本局的藏品档位：一次性藏品在拾取时掷出，按键是资源本身。
## 不在表里的藏品一律用它资源自带的等级。
var levels: Dictionary = {}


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


## 记下一次性藏品本局的档位。
func assign_level(item: Collectible, level: int) -> void:
	if item != null:
		levels[item] = clampi(level, 1, maxi(item.use_levels, 1))


## 藏品在本局的实际档位：掷出的档位优先，否则用资源自带的等级。
func level_of(item: Collectible) -> int:
	if item == null:
		return 1
	return int(levels.get(item, item.level))


func has_level(item: Collectible) -> bool:
	return item != null and levels.has(item)


## 界面上的藏品名（带本局档位后缀）。
func label_of(item: Collectible) -> String:
	if item == null:
		return ""
	return item.display_name + CardText.level_suffix(level_of(item))


## 悬停提示：本局名称 + 本局档位的说明 + 风味文本。
func tooltip_of(item: Collectible) -> String:
	if item == null:
		return ""
	var text := label_of(item) + "\n" + item.description_at(level_of(item))
	if not item.lore.is_empty():
		text += "\n\n" + item.lore
	return text


## 还没用掉的一次性藏品，按拾取顺序。
func held_one_shots() -> Array[Collectible]:
	var result: Array[Collectible] = []
	for item in items:
		if item != null and item.one_shot and not is_used(item):
			result.append(item)
	return result


## 藏品详情面板里那行「本局状态」。
func status_of(item: Collectible) -> String:
	var texts := GameText.shared()
	if item == null:
		return ""
	if not item.one_shot:
		return texts.collectible_status_passive
	return texts.collectible_status_used if is_used(item) else texts.collectible_status_unused


## 一次性藏品是否还能用（战斗中不可用，由调用方判断时机）。
func can_use(item: Collectible) -> bool:
	return item != null and item.one_shot and not is_used(item) and not item.use_action.is_empty()


## 读档后恢复档位；[param entries] 形如 [{path, level}]。
func restore_levels(entries: Array) -> void:
	levels.clear()
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var item := load(String(entry.get("path", ""))) as Collectible
		if item != null:
			levels[item] = clampi(int(entry.get("level", item.level)), 1, maxi(item.use_levels, 1))


## 存档用：本局掷出过档位的藏品清单。
func level_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for item in levels:
		var collectible := item as Collectible
		if collectible == null or collectible.resource_path.is_empty():
			continue
		entries.append({"path": collectible.resource_path, "level": int(levels[item])})
	return entries
