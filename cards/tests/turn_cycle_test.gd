extends SceneTree

## 回合循环测试：回合结束手牌全部进弃牌堆，下回合重新抽满，
## 序列只保留继承长度的尾部符号。

const CHARACTER_SCENE := "res://character/templates/character_a.tscn"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var character: Node = load(CHARACTER_SCENE).instantiate()
	var deck := character.get("deck") as CardDeck
	_check(deck != null, "角色绑定了卡组资源")
	if deck == null:
		character.free()
		_finish()
		return

	var manager := CardManager.new()
	manager.get_deck(deck)
	var first := manager.start_turn()
	_check(first.size() == 5, "首回合抽 5 张（实际 %d）" % first.size())
	_check(manager.hand.size() == 5, "手牌 5 张")

	for index in range(4):
		manager.sequence.push(CardSequence.Symbol.RED)

	manager.end_turn()
	_check(manager.hand.is_empty(), "回合结束手牌全部进弃牌堆（剩 %d 张）" % manager.hand.size())
	_check(
		manager.get_discard_pile().size() == 5,
		"弃牌堆收到 5 张（实际 %d）" % manager.get_discard_pile().size()
	)
	_check(
		manager.sequence.get_symbols().size() == 2,
		"序列只留 2 个继承符号（实际 %d）" % manager.sequence.get_symbols().size()
	)

	var second := manager.start_turn()
	_check(second.size() == 5, "第二回合重新抽满 5 张（实际 %d）" % second.size())
	_check(
		manager.get_draw_pile().size() + manager.get_discard_pile().size() == 7,
		"牌堆总数守恒：抽牌堆 %d + 弃牌堆 %d = 7"
		% [manager.get_draw_pile().size(), manager.get_discard_pile().size()]
	)

	# 抽牌堆抽空时把弃牌堆洗回，不能因为全弃而把牌吞掉。
	manager.end_turn()
	manager.start_turn()
	manager.end_turn()
	manager.start_turn()
	var total: int = (
		manager.hand.size()
		+ manager.get_draw_pile().size()
		+ manager.get_discard_pile().size()
		+ manager.get_exhaust_pile().size()
	)
	_check(total == 12, "四堆合计仍是 12 张（实际 %d）" % total)

	manager.free()
	character.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  FAIL %s" % message)


func _finish() -> void:
	if _failures == 0:
		print("TURN CYCLE TEST PASSED")
		quit(0)
		return
	printerr("TURN CYCLE TEST FAILED (%d)" % _failures)
	quit(1)
