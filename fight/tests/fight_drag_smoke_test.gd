extends SceneTree

## 战斗拖放冒烟测试：目标牌必须拖到敌人，非目标牌拖到空白出牌区。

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
	var empty_point := play_zone.get_global_transform_with_canvas() * Vector2(8, play_zone.size.y * 0.5)
	_check(gui._enemy_at(empty_point) == null, "出牌区左侧测试点没有敌人")
	var zone_local := gui.get_global_transform_with_canvas().affine_inverse() * empty_point
	_check(not gui._can_drop_data(zone_local, attack), "目标牌不能落在空白出牌区")

	# 命中判定带富裕：贴着立绘边缘一点点（12px 外）仍算命中，太远（60px 外）不算。
	var sprite_rect: Rect2 = enemy.get_sprite_rect()
	var near_edge := sprite_rect.position + Vector2(sprite_rect.size.x + 12.0, sprite_rect.size.y * 0.5)
	var far_away := sprite_rect.position + Vector2(sprite_rect.size.x + 60.0, sprite_rect.size.y * 0.5)
	_check(enemy.has_sprite_at(near_edge), "立绘外 12px 仍算命中敌人")
	_check(not enemy.has_sprite_at(far_away), "立绘外 60px 不再算命中敌人")

	var hand_before := fight.card_manager.hand.size()
	var health_before := enemy.health
	_check(gui._can_drop_data(gui_local, attack), "目标牌拖到敌人身上可以出牌")
	gui._drop_data(gui_local, attack)
	_check(fight.card_manager.hand.size() == hand_before - 1, "拖到敌人后打出攻牌")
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
