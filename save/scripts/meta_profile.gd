## 局外档案：跨单局保留的货币、统计与卡牌解锁。
##
## 收集品按当前设计只在本局生效、局外只解锁图鉴，而图鉴尚未实现，因此这里
## **不记录收集品**。存档里的局外部分只来自这个类。
class_name MetaProfile
extends RefCounted

const VERSION := 1

var version := VERSION
## 局外货币，暂定与局内活性晶珀分开记账。
var currency := 0
var runs_started := 0
var runs_completed := 0
var runs_failed := 0
var battles_won := 0
## 到达过的最高幕序号（从 1 开始）。
var best_act := 0
## 已解锁卡牌的 id 列表。
var unlocked_cards: Array[String] = []


func add_currency(amount: int) -> void:
	currency = maxi(currency + amount, 0)


func spend_currency(amount: int) -> bool:
	if amount < 0 or currency < amount:
		return false
	currency -= amount
	return true


func record_run_started() -> void:
	runs_started += 1


func record_run_finished(victory: bool, act_index: int) -> void:
	best_act = maxi(best_act, act_index + 1)
	if victory:
		runs_completed += 1
	else:
		runs_failed += 1


func record_battle_won() -> void:
	battles_won += 1


## 解锁一张卡；返回是否为新解锁。
func unlock_card(card: CardData) -> bool:
	if card == null:
		return false
	var key := String(card.id)
	if key.is_empty():
		key = card.resource_path
	if key.is_empty() or unlocked_cards.has(key):
		return false
	unlocked_cards.append(key)
	return true


func is_card_unlocked(card: CardData) -> bool:
	if card == null:
		return false
	var key := String(card.id)
	if key.is_empty():
		key = card.resource_path
	return unlocked_cards.has(key)


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"currency": currency,
		"runs_started": runs_started,
		"runs_completed": runs_completed,
		"runs_failed": runs_failed,
		"battles_won": battles_won,
		"best_act": best_act,
		"unlocked_cards": unlocked_cards.duplicate(),
	}


static func from_dict(data: Dictionary) -> RefCounted:
	var profile = (load("res://save/scripts/meta_profile.gd") as GDScript).new()
	profile.version = int(data.get("version", VERSION))
	profile.currency = maxi(int(data.get("currency", 0)), 0)
	profile.runs_started = maxi(int(data.get("runs_started", 0)), 0)
	profile.runs_completed = maxi(int(data.get("runs_completed", 0)), 0)
	profile.runs_failed = maxi(int(data.get("runs_failed", 0)), 0)
	profile.battles_won = maxi(int(data.get("battles_won", 0)), 0)
	profile.best_act = maxi(int(data.get("best_act", 0)), 0)
	for key in data.get("unlocked_cards", []):
		profile.unlocked_cards.append(String(key))
	return profile
