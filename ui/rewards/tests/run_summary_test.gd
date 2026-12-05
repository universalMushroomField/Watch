extends SceneTree

## 本局结算画面：只验证它在拿到 RunState 之后能把该显示的东西算出来。
##
## 不驱动整局流程（那是 `map_view_smoke_test` 的事），这里直接拼一个最小 RunState。
## 场景一律用 `load()`：`preload` 会在自动加载注册前编译依赖脚本，`SeedGenerator` 会找不到。

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state: Node = _make_state()
	var summary: Node = await _make_summary(state, true)
	_check(summary.get("_title").text == GameText.shared().victory_title, "通关标题用 GameText 的胜利标题")
	_check(summary.get("_subtitle").text.contains("第 1 / 2 幕"),
		"副标题带上幕数（%s）" % summary.get("_subtitle").text)
	var lines := _lines_text(summary)
	_check(lines.contains("生命 41 / 70"), "显示生命（%s）" % lines)
	_check(lines.contains("晶珀 37"), "显示晶珀（%s）" % lines)
	_check(lines.contains("战斗胜场 3"), "显示本局胜场（%s）" % lines)
	_check(lines.contains("Lv1 3") and lines.contains("Lv2 2") and lines.contains("Lv3 1"),
		"卡组按档位分桶统计（%s）" % lines)
	_check(lines.contains("藏品 2 件"), "显示藏品件数（%s）" % lines)
	_check(lines.contains("Lv2"), "藏品列表带档位（%s）" % lines)
	summary.queue_free()

	var defeat: Node = await _make_summary(state, false)
	_check(defeat.get("_title").text == "本局结束", "阵亡标题是「本局结束」（%s）" % defeat.get("_title").text)
	defeat.queue_free()

	var empty: Node = await _make_summary(_make_empty_state(), false)
	_check(_lines_text(empty).contains("藏品 0 件"), "没有藏品时写 0 件")
	empty.queue_free()

	state.free()
	if _failures > 0:
		printerr("RUN SUMMARY TEST FAILED: %d 项" % _failures)
		quit(1)
		return
	print("RUN SUMMARY TEST PASSED")
	quit(0)


func _make_state() -> Node:
	var state: Node = load("res://run/templates/run.tscn").instantiate()
	state.player = RunPlayerState.new(70, 50)
	state.player.health = 41
	state.player.gold = 37
	state.player.battles_won = 3
	state.backpack = RunBackpack.new()
	var deck = load("res://cards/templates/character_a/deck.tres")
	var attack = deck.cards[0]
	var defense = deck.cards[4]
	state.player.deck = CardDeck.new()
	state.player.deck.cards.append(attack.duplicate_slot())
	state.player.deck.cards.append(defense.duplicate_slot())
	state.player.deck.cards.append(attack.duplicate_slot())
	state.player.deck.cards.append(attack.duplicate_slot(2))
	state.player.deck.cards.append(defense.duplicate_slot(2))
	state.player.deck.cards.append(attack.duplicate_slot(3))
	var scroll = load("res://collections/data/bloodstained_scroll.tres")
	state.backpack.acquire(scroll)
	state.backpack.assign_level(scroll, 2)
	state.backpack.acquire(load("res://collections/data/useless_key.tres"))
	state.map = MapRun.new(load("res://map/res/data/map_config.tres"), null)
	state.act_index = 0
	state.map_type = RunState.MapType.百人斩
	return state


func _make_empty_state() -> Node:
	var state: Node = load("res://run/templates/run.tscn").instantiate()
	state.player = RunPlayerState.new(70, 50)
	state.backpack = RunBackpack.new()
	state.player.deck = CardDeck.new()
	return state


func _make_summary(state: Node, victory: bool) -> Node:
	var summary: Node = load("res://ui/rewards/run_summary.tscn").instantiate()
	root.add_child(summary)
	# `_ready`（@onready 赋值）要等这一帧，之后再填内容。
	await process_frame
	summary.populate(state, victory)
	return summary


func _lines_text(summary: Node) -> String:
	var parts := PackedStringArray()
	for child in summary.get("_rows").get_children():
		if child is Label and not child.is_queued_for_deletion():
			parts.append(child.text)
	return "\n".join(parts)


func _check(condition: bool, message: String) -> void:
	if condition:
		print(" ok  %s" % message)
		return
	_failures += 1
	printerr("FAIL - %s" % message)
