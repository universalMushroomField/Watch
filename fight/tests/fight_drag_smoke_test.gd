extends SceneTree

## 战斗拖放冒烟测试：目标牌可以拖到敌人，也可以拖到出牌区后再点击敌人。

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://fight/templates/base_fight.tscn")
	var fight := scene.instantiate() as BaseFight
	root.add_child(fight)
	await process_frame
	await process_frame

	_check(fight.cur_stage == BattlePhase.Stage.PLAYER, "战斗进入玩家阶段")
	var gui := fight.fight_ui as FightingGui
	var attack := _find_attack(fight.card_manager)
	_check(attack != null, "手牌或抽牌堆中有攻牌")
	if attack == null or gui == null:
		_finish(fight)
		return

	var enemy: Enemy = fight.enemies[0]
	var viewport_position := enemy.sprite.global_position
	var gui_local := gui.get_global_transform_with_canvas().affine_inverse() * viewport_position
	_check(gui._can_drop_data(gui_local, attack), "攻牌拖到敌人身上可以出牌")

	var play_zone := gui.get_node("%PlayZone") as Control
	var zone_center := play_zone.get_global_transform_with_canvas() * (play_zone.size * 0.5)
	var zone_local := gui.get_global_transform_with_canvas().affine_inverse() * zone_center
	_check(gui._can_drop_data(zone_local, attack), "攻牌拖到出牌区不再显示禁止")

	var hand_before := fight.card_manager.hand.size()
	var health_before := enemy.health
	gui._drop_data(zone_local, attack)
	_check(gui.get("_pending_card") == attack, "在出牌区松手后进入选择目标")
	_check(gui.get("_pending_target") == null, "选择目标前不指定敌人")

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = viewport_position
	gui._input(click)
	_check(fight.card_manager.hand.size() == hand_before - 1, "点击敌人后打出攻牌")
	_check(enemy.health < health_before, "攻牌对敌人造成伤害")
	_check(gui.get("_pending_card") == null, "出牌后清除待定卡牌")

	_finish(fight)


func _find_attack(manager: CardManager) -> CardInstance:
	for card in manager.hand:
		if card.card.id == &"attack":
			return card
	for card in manager.draw_pile:
		if card.card.id == &"attack":
			manager.draw_pile.erase(card)
			manager.hand.append(card)
			return card
	return null


func _finish(fight: BaseFight) -> void:
	fight.queue_free()
	await process_frame
	if _failures == 0:
		print("FIGHT DRAG SMOKE TEST PASSED")
		quit(0)
	else:
		print("FIGHT DRAG SMOKE TEST FAILED: %d" % _failures)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok - ", message)
	else:
		_failures += 1
		printerr("  FAIL - ", message)
