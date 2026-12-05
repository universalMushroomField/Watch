extends SceneTree

## 战斗里「拖需要目标的牌时，鼠标所指的敌人被点亮」的测试。
##
## 覆盖：目标套上选中环、其余存活敌人被压暗、移开鼠标后一切复原、
## 拖的不是目标牌时不点亮任何敌人。

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://fight/templates/base_fight.tscn")
	var fight := scene.instantiate() as BaseFight
	root.add_child(fight)
	await process_frame
	await process_frame

	var gui := fight.fight_ui as FightingGui
	_check(gui != null, "战斗界面存在")
	_check(fight.enemies.size() >= 2, "战场上至少有两个敌人（%d 个）" % fight.enemies.size())
	if gui == null or fight.enemies.size() < 2:
		_finish(fight)
		return

	var target: Enemy = fight.enemies[0]
	var other: Enemy = fight.enemies[1]
	var other_material: Material = other.sprite.material
	_check(not target.is_targeted(), "默认没有敌人被选中")

	gui._highlight_enemy(target)
	_check(target.is_targeted(), "鼠标所指的敌人被指定为目标")
	var ring := target._target_ring as TargetRing
	_check(ring != null and ring.visible, "目标身上出现选中环")
	var radius := ring.radius if ring != null else 0.0
	_check(ring != null and radius > 0.0, "选中环按精灵尺寸定位（半径 %.1f）" % radius)
	_check(other.sprite.material != other_material, "其余敌人被压暗")
	_check(gui._highlighted_enemy == target, "界面记住了当前目标")

	gui._highlight_enemy(target)
	_check(other.sprite.material != other_material, "重复指向同一个敌人不会把压暗还原")

	gui._highlight_enemy(other)
	_check(other.is_targeted() and not target.is_targeted(), "目标换人时只点亮新的那个")
	_check(other.sprite.material == other_material, "新目标保持原样不压暗")

	gui._clear_target_highlight()
	_check(not target.is_targeted() and not other.is_targeted(), "取消后没有敌人被点亮")
	_check(not ring.visible, "取消后选中环消失")
	_check(other.sprite.material == other_material, "取消后所有材质复原")
	_check(gui._dimmed_enemies.is_empty(), "取消后不再记录被压暗的敌人")

	var attack := _find_card(fight.card_manager, &"attack")
	if attack != null:
		gui._dragging_card = attack
		gui._process(0.0)
		_check(not target.is_targeted() and not other.is_targeted(),
			"拖不需要点名的牌时不点亮任何敌人")
		gui._dragging_card = null

	_finish(fight)


func _find_card(manager: CardManager, card_id: StringName) -> CardInstance:
	for card in manager.hand:
		if card.card.id == card_id and not card.card.requires_target():
			return card
	return null


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL - %s" % message)


func _finish(fight: BaseFight) -> void:
	fight.queue_free()
	await process_frame
	if _failures == 0:
		print("TARGET HIGHLIGHT TEST PASSED")
		quit(0)
	else:
		print("TARGET HIGHLIGHT TEST FAILED: %d" % _failures)
		quit(1)
