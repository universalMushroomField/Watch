## 战斗场景的回合流程。
class_name BaseFight
extends Node2D

signal finished(victory: bool)

const CARD_VIEW := preload("res://cards/templates/sprite_tscn/default_card.tscn")

@export var card_manager: CardManager
@export var player_character: CharacterSelectable
## 敌人按数组顺序行动。
@export var enemies: Array[Enemy] = []

@export var fight_ui: Control

## 敌人的定位位置
@export var enemy_pos: Node2D
## 玩家的定位位置
@export var player_pos: Node2D
## 相邻敌人精灵边缘之间的水平间距（像素）。
@export_range(0.0, 256.0, 1.0) var enemy_gap: float = 20.0

@export var collection_reward := CollectionRewardConfig.new()
## 战斗界面藏品栏读取的本局背包；由 RunState.prepare_battle 注入。
var collection_backpack: RunBackpack
## 燃烧支援：下一场战斗开场时敌方生命减半。由 RunState 注入，开场后消费。
var fire_support_pending := false
var collection_rules: Array[CollectionTrigger] = []
var _collection_trigger_counts := {}

var round_count: int = 0
var cur_stage: BattlePhase.Stage = BattlePhase.Stage.START


func set_backdrop(texture: Texture2D) -> void:
	$Backdrop.texture = texture
	$Backdrop.visible = texture != null


## 使用区域色板，不根据背景文件名推断区域。
func set_ground_region(mouthpiece: bool) -> void:
	var material := $BattleGround.material as ShaderMaterial
	if material == null:
		return
	var colors := [6, 5, 0] if mouthpiece else [27, 26, 20]
	material.set_shader_parameter("center_color", ArtPalette.color(colors[0]))
	material.set_shader_parameter("middle_color", ArtPalette.color(colors[1]))
	material.set_shader_parameter("edge_color", ArtPalette.color(colors[2]))


func load_group(group: EnemyGroup) -> void:
	for enemy in enemies:
		enemy.free()
	enemies.clear()
	var count := group.enemies.size()
	for index in count:
		var enemy := group.enemies[index].instantiate() as Enemy
		if enemy.use_encounter_budget:
			var attack := floori(float(group.attack_budget) / count) + int(index < group.attack_budget % count)
			var guard := floori(float(group.armor_budget) / count) + int(index < group.armor_budget % count)
			enemy.configure_patrol(attack, guard, index % 2)
		add_child(enemy)
		enemies.append(enemy)


func _ready() -> void:
	add_to_group("active_battles")
	# 走 /root 路径取自动加载，不直接引用 AudioManager 标识符：
	# `godot -s script.gd` 启动时自动加载还没注册成全局标识符，直接引用会让本脚本编译失败。
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.enter_battle(self)
	get_viewport().size_changed.connect(prepare)
	if fight_ui != null:
		var end_button := fight_ui.get_node_or_null("OverRoundButton") as Button
		if end_button != null:
			end_button.pressed.connect(end_player_turn)
	if player_character != null:
		player_character.coupling_pending = 0
		start_fight(player_character)


func start_fight(player: CharacterSelectable) -> bool:
	if cur_stage != BattlePhase.Stage.START or player == null or player.deck == null or card_manager == null:
		return false
	player_character = player
	prepare()
	if fire_support_pending:
		fire_support_pending = false
		for enemy in enemies:
			if is_instance_valid(enemy):
				enemy.health = maxi(1, ceili(float(enemy.health) * 0.5))
	card_manager.hand_changed.connect(_refresh_hand)
	if fight_ui is FightingGui:
		# 先绑定 UI，再发初始手牌，让卡面按扇形布局并播放抽牌动画。
		fight_ui.bind_fight(self)
	# 引导关要能规定开局手牌，否则「打出无费用牌」「用符号出牌」这两步可能没牌可打。
	var director := get_tree().get_first_node_in_group("tutorial_director")
	if director != null and director.has_method("apply_opening_hand"):
		director.call("apply_opening_hand", card_manager)
	card_manager.get_deck(player.deck, player)
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.reset_action_state()
	if fight_ui != null:
		fight_ui.show()
	_collection_trigger_counts.clear()
	_enter_stage(BattlePhase.Stage.START)
	_begin_player_turn()
	return true


## 敌人从右向左排开；首领固定在敌人队列最右侧，其他敌人保持原行动顺序。
func _enemy_spacing(count: int) -> float:
	return roundf(lerpf(enemy_gap, -50.0, clampf((count - 2) / 3.0, 0.0, 1.0)))


func _enemy_visual_order() -> Array[int]:
	var order: Array[int] = []
	var boss_index := -1
	for index in enemies.size():
		if is_instance_valid(enemies[index]) and enemies[index].is_boss:
			boss_index = index
			break
	for index in enemies.size():
		if index != boss_index:
			order.append(index)
	if boss_index >= 0:
		order.append(boss_index)
	return order


## 玩家放在玩家锚点，敌人从最右侧锚点向左排开。
func prepare() -> void:
	var viewport_size := get_viewport_rect().size
	$Backdrop.size = viewport_size
	$BattleGround.size = viewport_size
	var battle_line := (viewport_size.y - 372.0 + 92.0) * 0.5
	var material := $BattleGround.material as ShaderMaterial
	if material != null and viewport_size.y > 0.0:
		material.set_shader_parameter("center_y", (battle_line + 160.0) / viewport_size.y)
	if player_pos != null:
		player_pos.position = Vector2(viewport_size.x * 0.18, battle_line)
	if enemy_pos != null:
		enemy_pos.position = Vector2(viewport_size.x * 0.82, battle_line)
	if is_instance_valid(player_character) and is_instance_valid(player_character.sprite) and is_instance_valid(player_pos):
		player_character.fit_battle_sprite(256.0)
		player_character.sprite.global_position = player_pos.global_position

	if not is_instance_valid(enemy_pos):
		return
	var order := _enemy_visual_order()
	var count := order.size()
	if count == 0:
		return
	# 先取每个精灵的显示宽度，再从右向左按「右边缘 → 左边缘」排开。
	var widths: Array[float] = []
	widths.resize(count)
	for slot_index in count:
		var enemy := enemies[order[slot_index]]
		widths[slot_index] = enemy.get_sprite_rect().size.x \
				if is_instance_valid(enemy) and is_instance_valid(enemy.sprite) else 0.0
	var gap := _enemy_spacing(count)
	var anchor := enemy_pos.global_position
	var centers: Array[float] = []
	centers.resize(count)
	centers[count - 1] = anchor.x
	for slot_index in range(count - 2, -1, -1):
		centers[slot_index] = centers[slot_index + 1] - widths[slot_index + 1] * 0.5 \
				- gap - widths[slot_index] * 0.5
	for slot_index in count:
		var enemy := enemies[order[slot_index]]
		if not is_instance_valid(enemy) or not is_instance_valid(enemy.sprite):
			continue
		var slot := enemy.sprite.get_parent() as Node2D
		slot.global_position = Vector2(centers[slot_index], anchor.y)
		# 越靠右的敌人绘制在越前面，重叠时不会被左侧敌人盖住。
		enemy.z_index = slot_index + 1


func _refresh_hand() -> void:
	if fight_ui == null:
		return
	if fight_ui is FightingGui:
		fight_ui.update_hand(card_manager.hand)
		return
	var hand_container := fight_ui.get_node_or_null("%HandContainer") as HBoxContainer
	if hand_container == null:
		return
	for view in hand_container.get_children():
		hand_container.remove_child(view)
		view.queue_free()
	for instance in card_manager.hand:
		var view := CARD_VIEW.instantiate() as CardView
		view.show_card(instance.card)
		view.hand_card = instance
		hand_container.add_child(view)


func end_player_turn() -> void:
	if cur_stage != BattlePhase.Stage.PLAYER:
		return
	if fight_ui is FightingGui:
		fight_ui.cancel_play()
	_enter_stage(BattlePhase.Stage.END)
	if _finish_if_decided():
		return
	card_manager.end_turn()
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.armor = 0
	_enter_stage(BattlePhase.Stage.ENEMYTURN)
	if _finish_if_decided():
		return
	for enemy in enemies.duplicate():
		if not is_instance_valid(player_character) or player_character.health <= 0:
			break
		if is_instance_valid(enemy):
			enemy.take_turn(player_character, card_manager.sequence, card_manager.effect_processor)
	_begin_player_turn()


func play_card(instance: CardInstance, target: Enemy, sequence_start: int) -> bool:
	if cur_stage != BattlePhase.Stage.PLAYER or not is_instance_valid(instance):
		return false
	if instance.card.requires_target():
		if not is_instance_valid(target) or target.health <= 0 or not enemies.has(target):
			return false
	var living_enemies: Array[Enemy] = []
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			living_enemies.append(enemy)
	var context := {&"target": target, &"enemies": living_enemies}
	if not card_manager.play(card_manager.hand.find(instance), context, sequence_start):
		return false
	if is_instance_valid(player_character):
		player_character.play_card_animation(instance.card)
	_finish_if_decided()
	return true


func _begin_player_turn() -> void:
	if _finish_if_decided():
		return
	if round_count > 0:
		player_character.armor = 0
	_enter_stage(BattlePhase.Stage.DRAW)
	if _finish_if_decided():
		return
	round_count += 1
	card_manager.start_turn()
	_resolve_round_collections()
	if fight_ui != null and fight_ui.has_method("update_collection_round"):
		fight_ui.call("update_collection_round", round_count)
	if fight_ui != null:
		var round_label := fight_ui.get_node_or_null("RoundCount") as Label
		if round_label != null:
			round_label.text = "回合数 %d" % round_count
	_enter_stage(BattlePhase.Stage.PLAYER)
	_finish_if_decided()


func debug_win() -> void:
	if not ProjectSettings.get_setting("watch/debug/enabled", false) or cur_stage == BattlePhase.Stage.FINISHED:
		return
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.health = 0
	_finish_if_decided()


func _finish_if_decided() -> bool:
	if is_instance_valid(player_character) and player_character.health > 0 and _has_living_enemy():
		return false
	if cur_stage != BattlePhase.Stage.FINISHED:
		_enter_stage(BattlePhase.Stage.FINISHED)
		finished.emit(is_instance_valid(player_character) and player_character.health > 0)
	return true


func _enter_stage(next_stage: BattlePhase.Stage) -> void:
	cur_stage = next_stage
	card_manager.effect_processor.enter_stage(next_stage)
	var target: Enemy
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			target = enemy
			break
	card_manager.effect_processor.resolve_collections(collection_rules, next_stage, card_manager.sequence,
		{&"player": player_character, &"target": target, &"enemies": enemies, &"card_manager": card_manager, &"round": round_count})


## 处理按回合间隔触发的收藏品规则。
func _resolve_round_collections() -> void:
	if card_manager == null:
		return
	for rule in collection_rules:
		if rule == null or rule.repeat_every_rounds <= 0:
			continue
		if round_count % rule.repeat_every_rounds != 0:
			continue
		var count := int(_collection_trigger_counts.get(rule, 0))
		if rule.max_triggers >= 0 and count >= rule.max_triggers:
			continue
		var target: Enemy
		if rule.target_mode == CollectionTrigger.TargetMode.HIGHEST_INTENT:
			target = _highest_intent_enemy()
			if target == null:
				continue
		var effects := _trigger_effects_for(rule, count)
		var context := {
			&"player": player_character,
			&"target": target,
			&"enemies": enemies,
			&"card_manager": card_manager,
			&"round": round_count,
		}
		if card_manager.effect_processor.process_effects(effects, card_manager.sequence, context):
			_collection_trigger_counts[rule] = count + 1


func _trigger_effects_for(rule: CollectionTrigger, trigger_count: int) -> Array[Effect]:
	if rule.decay_per_trigger <= 0:
		return rule.effects
	var effects: Array[Effect] = []
	for effect in rule.effects:
		var copy := effect.duplicate() as Effect
		if copy is ArmorEffect:
			copy.amount = maxi(0, (copy as ArmorEffect).amount - rule.decay_per_trigger * trigger_count)
		effects.append(copy)
	return effects


func _highest_intent_enemy() -> Enemy:
	var best: Enemy
	var best_damage := -1
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.health <= 0:
			continue
		var damage := enemy.get_intent_damage()
		if damage > best_damage:
			best_damage = damage
			best = enemy
	return best


func _has_living_enemy() -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			return true
	return false
