extends SceneTree

## 卡牌等级系统测试：档位替换、标记保留、概率权重、卡组存档往返。
## 覆盖「12 张牌 → 升级/标记 → 存 → 读 → 仍 12 张且等级与标记都在」这条验收线。

const DECK := preload("res://cards/templates/character_a/deck.tres")
const ATTACK := preload("res://cards/templates/character_a/card_tres/attack.tres")
const A1 := preload("res://cards/templates/character_a/card_tres/A1.tres")
const A3 := preload("res://cards/templates/character_a/card_tres/A3.tres")
const A5 := preload("res://cards/templates/character_a/card_tres/A5.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_test_slots()
	_test_tiers()
	_test_marks()
	_test_roll()
	_test_storage()
	_finish()


## 卡组里每一格都是独立副本，升级一张不会影响其他格。
func _test_slots() -> void:
	var player := RunPlayerState.new(70, 50, DECK)
	_check(player.get_deck_size() == 12, "初始卡组 12 张（实际 %d）" % player.get_deck_size())
	_check(player.deck.cards[0] != player.deck.cards[1], "同种牌在卡组里是不同副本")
	_check(player.deck.reward_pool.size() == 7, "奖励池 7 张")
	player.upgrade_card_at(0)
	_check(player.deck.cards[0].slot_level() == 2, "第一张升到 2 级")
	_check(player.deck.cards[1].slot_level() == 1, "同种牌的其它副本仍是 1 级")
	_check(player.deck.reward_pool[0].slot_level() == 1, "奖励池里的原始资源不受影响")
	_check(ATTACK.slot_level() == 1, "全局 .tres 资源不被写入等级")
	_check(ATTACK.effects[0].amount == 2, "攻 1 级仍是 2 点伤害")


## 2/3 级整套替换效果与生成符号，且不会叠加 1 级的效果。
func _test_tiers() -> void:
	var attack := ATTACK.duplicate_slot(2)
	_check(attack.effects_at().size() == 1, "攻 2 级只有一个效果")
	_check(attack.effects_at()[0].amount == 3, "攻 2 级造成 3 点伤害")
	_check(attack.effects.size() == 1 and attack.effects[0].amount == 2, "1 级效果没被改掉")
	var maxed := ATTACK.duplicate_slot(3)
	_check(maxed.effects_at()[0].amount == 4, "攻 3 级造成 4 点伤害")
	_check(maxed.is_max_level(), "3 级是上限")
	_check(maxed.upgraded().slot_level() == 3, "满级后再升仍是 3 级")
	var a1 := A1.duplicate_slot(3)
	_check(a1.effects_at()[0].amount == 12, "破阵 3 级造成 12 点伤害")
	_check(a1.description_text().contains("12"), "说明跟着档位变化（%s）" % a1.description_text())
	var a3 := A3.duplicate_slot(3)
	_check(a3.replacement_at().size() == 4, "转守 3 级生成四个守")
	_check(a3.description_text().contains("四个守"), "转守 3 级说明写四个守（%s）" % a3.description_text())
	var a5 := A5.duplicate_slot(2)
	_check(a5.effects_at()[0] is DrawCardsEffect, "灵活 2 级改成抽牌")
	_check(not a5.description_text().contains("YI"), "说明不泄漏枚举名 YI（%s）" % a5.description_text())
	_check(A5.description_text().contains(GameText.shared().symbol_yi_name), "灵活 1 级说明使用符号名")


## 攻标记、援助标记跟着副本走，存读档后仍在，并且不再手写描述。
func _test_marks() -> void:
	var player := RunPlayerState.new(70, 50, DECK)
	player.mark_attack_cards(2)
	var marked := 0
	for card in player.deck.cards:
		if card.has_meta(CardData.META_ATTACK_MARK):
			marked += 1
	_check(marked == 2, "锈刀具标记两张牌（实际 %d）" % marked)
	var first := player.deck.cards[0]
	_check(first.description_text().contains("攻"), "标记写进自动说明")
	_check(player.upgrade_card_at(0) != null, "带标记的牌可以升级")
	_check(player.deck.cards[0].has_meta(CardData.META_ATTACK_MARK), "升级后保留攻标记")
	_check(player.deck.cards[0].slot_level() == 2, "升级后是 2 级")
	player.add_card(A1)
	_check(player.mark_assist(player.deck.cards[-1]), "援助标记打在新牌上")
	_check(player.deck.cards[-1].description_text().contains("援助"), "援助写进自动说明")


## 等级权重：1 级约 55%，2 级约 35%，3 级约 10%。
func _test_roll() -> void:
	var tuning := LevelTuning.shared()
	_check(tuning.weights_by_level == [55, 35, 10], "权重表是 55/35/10")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205
	var counts := [0, 0, 0]
	var rounds := 20000
	for i in rounds:
		counts[LevelTuning.roll_card(A1, rng).slot_level() - 1] += 1
	var ratio_1 := float(counts[0]) / rounds
	var ratio_2 := float(counts[1]) / rounds
	var ratio_3 := float(counts[2]) / rounds
	_check(absf(ratio_1 - 0.55) < 0.02, "1 级占比接近 55%%（实际 %.3f）" % ratio_1)
	_check(absf(ratio_2 - 0.35) < 0.02, "2 级占比接近 35%%（实际 %.3f）" % ratio_2)
	_check(absf(ratio_3 - 0.10) < 0.015, "3 级占比接近 10%%（实际 %.3f）" % ratio_3)
	_check(tuning.scaled_price(45, 1) == 45, "1 级卡价不涨价")
	_check(tuning.scaled_price(45, 2) == 68, "2 级卡价 ×1.5（向上取整）")
	_check(tuning.scaled_price(45, 3) == 90, "3 级卡价 ×2")


## 卡组存档往返：张数、等级、标记、奖励池都不丢。
func _test_storage() -> void:
	var player := RunPlayerState.new(70, 50, DECK)
	player.upgrade_card_at(4)
	player.upgrade_card_at(4)
	player.mark_attack_cards(1)
	player.add_card(A1)
	player.mark_assist(player.deck.cards[-1])
	var before := player.get_deck_size()
	var saved := player.to_dict()
	var restored := RunPlayerState.from_dict(saved)
	var after := restored.get_deck_size()
	_check(after == before, "读档后仍是 %d 张（实际 %d）" % [before, after])
	_check(restored.deck.cards[4].slot_level() == 3, "读档保留 3 级")
	_check(restored.deck.cards[4].display_name == player.deck.cards[4].display_name, "读档保留牌名")
	_check(restored.deck.cards[0].has_meta(CardData.META_ATTACK_MARK), "读档保留攻标记")
	_check(restored.deck.cards[-1].has_meta(CardData.META_ASSIST), "读档保留援助标记")
	_check(restored.deck.reward_pool.size() == 7, "读档保留奖励池")
	var mid_path := CardData.from_storage_dict(saved.deck.cards[4]).origin_path()
	_check(mid_path == "res://cards/templates/character_a/card_tres/defense.tres",
			"副本记住了来源路径（%s）" % mid_path)
	# 再存一次，确保读回来的副本还能继续保存（不会因为不再指向 .tres 而丢牌）。
	var round_trip := CardDeck.from_dict(restored.deck.to_dict())
	_check(round_trip.cards.size() == before, "二次存读仍然不丢牌")
	_check(round_trip.cards[4].slot_level() == 3, "二次存读保留等级")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("CARD LEVEL TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
