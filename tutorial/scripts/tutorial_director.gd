## 引导关的步骤驱动。
##
## 挂在一局引导关的 [RunState] 下：读地图与战斗的当前状态推进步骤，把文案和高亮
## 交给 [TutorialOverlay]，并在讲解类步骤上暂时挡住不该做的操作。所有文案来自
## [GameText]；高亮矩形由各界面自己算（[method FightingGui.get_focus_rects]、
## [method MapHexLayer.get_node_screen_rect]、[method Enemy.get_intent_rect]），
## 找不到目标时只显示文案，不中断流程。
class_name TutorialDirector
extends Node

## 引导流程结束（完成或跳过），随后由玩家进入正式局。
signal finished

const OVERLAY := preload("res://tutorial/templates/tutorial_overlay.tscn")
## 步骤条件都读当前状态，不需要每帧判断。
const POLL_INTERVAL := 0.12

## 步骤顺序即推进顺序，[method _next_step] 按这个顺序往下走。
enum Step {
	MAP_FORWARD,
	BATTLE_INTENT,
	FREE_PLAY,
	COST_PLAY,
	END_TURN,
	SETTLEMENT,
	MAP_SECOND,
	SECOND_BATTLE,
	FINISH,
}

const TOTAL_STEPS := 9
## 「先看清敌人再动手」这类步骤需要玩家点「继续」。
const ACK_STEPS := [Step.BATTLE_INTENT]
## 要玩家自己打很久的步骤：文案上给「知道了」，点了就收起来，别一直挡在屏幕上。
const DISMISS_STEPS := [Step.END_TURN]

## 教学两场战斗共用的开局手牌（按 [member CardData.id]，顺序即抽牌顺序）。
##
## 必须包含：能直接打的「攻」「守」，和一张「转守」（费用只要一个红符号，
## 打出一张「攻」之后一定付得起），这样第 3、4 步永远有牌可打。
const OPENING_HAND: Array[StringName] = [&"attack", &"defense", &"A3", &"attack", &"defense"]

var run_state: RunState

var _overlay: TutorialOverlay
var _map_view: Control
var _fight: BaseFight
var _gui: FightingGui
var _sequence_original_top := 0.0
var _sequence_original_bottom := 0.0
var _step: Step = Step.MAP_FORWARD
var _poll := 0.0
var _free_plays := 0
var _costed_plays := 0
var _targeted_plays := 0
var _settlement_seen := false
var _completed := false


func _ready() -> void:
	add_to_group("tutorial_director")
	if run_state == null:
		push_warning("引导导演没有绑定单局状态，引导关不会推进。")
		set_process(false)
		return
	_map_view = run_state.get_node_or_null("UI/MapView") as Control
	_overlay = OVERLAY.instantiate() as TutorialOverlay
	add_child(_overlay)
	_overlay.continued.connect(_on_continued)
	_overlay.dismissed.connect(_on_dismissed)
	_overlay.skipped.connect(_finish)
	_enter(Step.MAP_FORWARD)


func _process(delta: float) -> void:
	if _completed:
		return
	_poll += delta
	if _poll < POLL_INTERVAL:
		return
	_poll = 0.0
	if run_state.player != null and run_state.player.health <= 0:
		_abort()
		return
	_sync_fight()
	_adjust_sequence_position()
	# 手牌一直在变，「能不能结束回合」要跟着重算。
	_apply_gate()
	_overlay.set_highlights(_highlights(), _outlines())
	if _is_step_done():
		if _step == Step.FINISH:
			_complete()
		else:
			_enter(_next_step())


## 当前步骤是否已经做完。讲解类步骤永远返回 false，靠「继续」推进。
func _is_step_done() -> bool:
	if _step in ACK_STEPS:
		return false
	match _step:
		Step.MAP_FORWARD, Step.MAP_SECOND:
			return is_instance_valid(_fight)
		Step.FREE_PLAY:
			return _free_plays > 0 or not is_instance_valid(_fight)
		Step.COST_PLAY:
			return _costed_plays > 0 or not is_instance_valid(_fight)
		Step.END_TURN:
			# 结束回合 ≠ 打赢：要等结算界面（=这一场真赢了）出现才往下走，
			# 否则玩家还没赢就被教「三选一进卡组」，然后永远等不到结算界面。
			return _settlement_node() != null or not is_instance_valid(_fight)
		Step.SETTLEMENT:
			return _settlement_gone()
		Step.FINISH:
			# 第二场打赢后结算界面出现过又关掉，或者干脆已经回到地图。
			return _settlement_gone() or (not is_instance_valid(_fight) and _settlement_node() == null)
		Step.SECOND_BATTLE:
			return _targeted_plays > 0 or not is_instance_valid(_fight)
	return false


func _next_step() -> Step:
	match _step:
		Step.MAP_FORWARD:
			return Step.BATTLE_INTENT
		Step.BATTLE_INTENT:
			return Step.FREE_PLAY
		Step.FREE_PLAY:
			return Step.COST_PLAY
		Step.COST_PLAY:
			return Step.END_TURN
		Step.END_TURN:
			return Step.SETTLEMENT
		Step.SETTLEMENT:
			return Step.MAP_SECOND
		Step.MAP_SECOND:
			return Step.SECOND_BATTLE
		Step.SECOND_BATTLE:
			return Step.FINISH
	return Step.FINISH


func _enter(step: Step) -> void:
	_step = step
	_free_plays = 0
	_costed_plays = 0
	_targeted_plays = 0
	_settlement_seen = _settlement_node() != null
	_apply_gate()
	_overlay.show_step(
		_step + 1,
		TOTAL_STEPS,
		_step_text(),
		_highlights(),
		_step in ACK_STEPS,
		_step in DISMISS_STEPS,
		_outlines(),
	)


func _on_dismissed() -> void:
	_overlay.dismiss()


func _on_continued() -> void:
	if _completed:
		_start_real_run()
		return
	_enter(_next_step())


## 让 [BaseFight] 在发牌前把开局手牌换成 [constant OPENING_HAND]。
func apply_opening_hand(manager: CardManager) -> void:
	if _completed or manager == null:
		return
	manager.forced_opening_hand = OPENING_HAND.duplicate()


## 回合结束时序列保留的符号数，取当前卡组的配置。
func _sequence_carryover() -> int:
	if run_state == null or run_state.player == null:
		return 0
	return run_state.player.deck.sequence_carryover


## 讲解文案。文字全部来自 [GameText]，这里只决定「哪一步用哪一条」。
func _step_text() -> String:
	var copy := GameText.shared()
	match _step:
		Step.MAP_FORWARD:
			return copy.tutorial_map_forward
		Step.BATTLE_INTENT:
			return copy.tutorial_battle_intent
		Step.FREE_PLAY:
			return copy.tutorial_free_play
		Step.COST_PLAY:
			return copy.tutorial_cost_play
		Step.END_TURN:
			# 序列在回合结束时只保留尾部几个符号，数量写在卡组里，文案跟着数据走。
			return copy.tutorial_end_turn % _sequence_carryover()
		Step.SETTLEMENT:
			return copy.tutorial_settlement
		Step.MAP_SECOND:
			return copy.tutorial_map_second
		Step.SECOND_BATTLE:
			return copy.tutorial_second_battle
		Step.FINISH:
			return copy.tutorial_finish
	return ""


## 当前步骤要留亮的区域。
func _highlights() -> Array[Rect2]:
	var result: Array[Rect2] = []
	match _step:
		Step.MAP_FORWARD, Step.MAP_SECOND:
			return _map_highlights()
		Step.BATTLE_INTENT:
			return _intent_highlights()
		Step.FREE_PLAY:
			_push_rect(result, _gui_rect(&"hand"))
			# 文案让玩家注意「序列左端会多一个符号」，那就得让序列条亮着，否则看不到变化。
			_push_rect(result, _gui_rect(&"sequence"))
			_target_highlights(result)
		Step.SECOND_BATTLE, Step.FINISH:
			# 剩下的仗要玩家自己打：不再压暗屏幕、也不圈任何东西，
			# 只留一句「交给你自己」，让玩家从这一步开始真正自主操作。
			return result
		Step.COST_PLAY:
			# 有牌在等选符号时，直接圈出能点的那几个符号；还没拿起牌就圈整条序列。
			var candidates := _sequence_candidates()
			if candidates.is_empty():
				_push_rect(result, _gui_rect(&"sequence"))
			result.append_array(candidates)
			_push_rect(result, _gui_rect(&"hand"))
		Step.END_TURN:
			# 这一步要玩家真打赢，中间可能打好几回合：不压暗屏幕，
			# 只把「结束回合」画个框指一下，其余区域全都亮着方便操作。
			return result
		Step.SETTLEMENT:
			var settlement := _settlement_node()
			if settlement != null:
				_push_rect(result, _rect_of(settlement))
	return result


## 只画框、不点亮的目标：牌要拖进去的地方。屏幕中部整块点亮就看不出「高亮」了。
##
## 第一次教出牌的步骤不给中间这个框：那一步只需要玩家看到「敌人是可以拖上去的目标」，
## 再框一块空地反而把注意力从敌人身上带走。
func _outlines() -> Array[Rect2]:
	var result: Array[Rect2] = []
	match _step:
		Step.COST_PLAY:
			_push_rect(result, _play_hint_rect())
		Step.END_TURN:
			_push_rect(result, _gui_rect(&"end_turn"))
	return result


## 出牌区是整块战场：整个框起来会把两边的角色一起圈进去，看着像「框了一块空地」。
## 这里只框中间那段「牌落下去的地方」，仍然在说「拖到这里就行」。
func _play_hint_rect() -> Rect2:
	var area := _gui_rect(&"play_zone")
	if area.size.x <= 1.0 or area.size.y <= 1.0:
		return Rect2()
	return Rect2(
		area.position.x + area.size.x * 0.26,
		area.position.y + area.size.y * 0.22,
		area.size.x * 0.48,
		area.size.y * 0.50,
	)


func _push_rect(target: Array[Rect2], rect: Rect2) -> void:
	if rect.size.x > 1.0 and rect.size.y > 1.0:
		target.append(rect)


## 地图上可前往的下一个地点。
func _map_highlights() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not is_instance_valid(_map_view) or run_state.map == null:
		return result
	if not _map_view.has_method("get_hex_layer"):
		return result
	var layer: Variant = _map_view.call("get_hex_layer")
	if layer == null or not layer.has_method("get_node_screen_rect"):
		return result
	# 只指前面的地点：地图是连通的，站过的地方也能走回去，
	# 把「来路」也点亮的话玩家会来回横跳，以为走不动。
	var current: MapNode = run_state.map.get_current_node()
	for node in run_state.map.get_reachable_nodes():
		if current != null and node.column <= current.column:
			continue
		_push_rect(result, layer.call("get_node_screen_rect", node.id))
	return result


## 敌人头顶的意图标签。
func _intent_highlights() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not is_instance_valid(_fight):
		return result
	for enemy in _fight.enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			_push_rect(result, enemy.get_intent_rect())
	return result


## 敌人本体：攻击牌要拖到这个范围里才算选中目标。
func _target_highlights(target: Array[Rect2]) -> void:
	if not is_instance_valid(_fight):
		return
	for enemy in _fight.enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			_push_rect(target, enemy.get_sprite_rect())


## 序列里当前能点的符号。玩家还没拿起牌时为空（那时只能圈整条序列）。
func _sequence_candidates() -> Array[Rect2]:
	if not is_instance_valid(_gui):
		var none: Array[Rect2] = []
		return none
	return _gui.get_sequence_candidate_rects()


func _gui_rect(key: StringName) -> Rect2:
	if not is_instance_valid(_gui):
		return Rect2()
	var rects: Dictionary = _gui.get_focus_rects()
	return rects.get(key, Rect2())


func _rect_of(control: Control) -> Rect2:
	if control == null or not control.is_visible_in_tree():
		return Rect2()
	return control.get_global_rect()


## 战斗实例换了就重新绑定：拖放限制和出牌信号都挂在战斗界面上。
func _sync_fight() -> void:
	var fight := run_state.fight_system
	if fight == _fight and (_fight == null or _gui != null):
		return
	_restore_sequence_position()
	if is_instance_valid(_gui) and _gui.card_played.is_connected(_on_card_played):
		_gui.card_played.disconnect(_on_card_played)
	_fight = fight
	_gui = null
	if is_instance_valid(_fight) and _fight.fight_ui is FightingGui:
		_gui = _fight.fight_ui as FightingGui
		var bar := _gui.get_node("SequenceBar") as Control
		_sequence_original_top = bar.offset_top
		_sequence_original_bottom = bar.offset_bottom
		_gui.card_played.connect(_on_card_played)
	_apply_gate()


func _adjust_sequence_position() -> void:
	if not is_instance_valid(_gui) or not is_instance_valid(_overlay):
		return
	var bar := _gui.get_node("SequenceBar") as Control
	var panel := _overlay.get_node("Panel") as Control
	var original_screen_top := bar.get_global_rect().position.y - (bar.offset_top - _sequence_original_top)
	var shift := maxf(0.0, panel.get_global_rect().end.y + 16.0 - original_screen_top) if panel.visible else 0.0
	bar.offset_top = _sequence_original_top + shift
	bar.offset_bottom = _sequence_original_bottom + shift


func _restore_sequence_position() -> void:
	if not is_instance_valid(_gui):
		return
	var bar := _gui.get_node("SequenceBar") as Control
	bar.offset_top = _sequence_original_top
	bar.offset_bottom = _sequence_original_bottom


## 按当前步骤限制可打出的牌，并决定「结束回合」能不能点。
func _apply_gate() -> void:
	if not is_instance_valid(_gui):
		return
	match _step:
		Step.BATTLE_INTENT:
			_gui.play_gate = _deny_card
		Step.FREE_PLAY:
			_gui.play_gate = _gate_free_card
		_:
			_gui.play_gate = Callable()
	_gui.set_end_turn_enabled(_end_turn_allowed())


func _deny_card(_instance: CardInstance) -> bool:
	return false


func _gate_free_card(instance: CardInstance) -> bool:
	return instance != null and instance.card != null and instance.card.sequence_cost.is_empty()


## 手里还有能打的牌时不允许结束回合；否则（凑不出费用）放行，避免卡死。
func _end_turn_allowed() -> bool:
	match _step:
		Step.END_TURN, Step.SECOND_BATTLE, Step.FINISH:
			return true
		Step.FREE_PLAY:
			return not _has_playable(func(card: CardData) -> bool: return card.sequence_cost.is_empty())
		Step.COST_PLAY:
			return not _has_playable(func(card: CardData) -> bool: return not card.sequence_cost.is_empty())
	return false


func _has_playable(match_card: Callable) -> bool:
	if not is_instance_valid(_gui) or _gui.card_manager == null:
		return false
	var hand := _gui.card_manager.hand
	for index in hand.size():
		var instance: CardInstance = hand[index]
		if instance == null or instance.card == null:
			continue
		if not match_card.call(instance.card):
			continue
		if not _gui.card_manager.get_play_positions(index).is_empty():
			return true
	return false


func _on_card_played(instance: CardInstance) -> void:
	if instance == null or instance.card == null:
		return
	if instance.card.sequence_cost.is_empty():
		_free_plays += 1
	else:
		_costed_plays += 1
	if instance.card.requires_target():
		_targeted_plays += 1


## 结算界面出现过又离开，说明玩家已经选完奖励回到地图。
func _settlement_gone() -> bool:
	if _settlement_node() != null:
		_settlement_seen = true
		return false
	if _settlement_seen:
		return true
	# 一次都没看到结算界面它就没了：玩家手快关掉、或以后奖励改成异步弹窗。
	# 这时战斗也已经结束（战斗节点已释放），当成「已经离开」，别把引导卡在这里。
	return not is_instance_valid(_fight)


func _settlement_node() -> Control:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("settlement") as Control


func _complete() -> void:
	if _completed:
		return
	_completed = true
	_mark_seen()
	_release()
	var copy := GameText.shared()
	# 单存档：已经有进行中的一局就不能踩掉它，收尾文案也得说清「回主菜单继续」。
	if _has_saved_run():
		_overlay.show_message(
			copy.tutorial_complete_title,
			copy.tutorial_complete_body_saved,
			copy.tutorial_complete_action_saved,
		)
	else:
		_overlay.show_message(copy.tutorial_complete_title, copy.tutorial_complete_body, copy.tutorial_complete_action)
	finished.emit()


## 单存档里是否已经有一局进行中的探索。
func _has_saved_run() -> bool:
	var save_manager := get_node_or_null("/root/SaveManager")
	return save_manager != null and bool(save_manager.has_run())


## 「跳过引导」：直接进正式局，同样记为已看过。
func _finish() -> void:
	if _completed:
		return
	_completed = true
	_mark_seen()
	_release()
	_overlay.hide_all()
	finished.emit()
	# 战斗中跳过时这一场还在树里，[method SaveManager.begin_run] 会因为
	# 「战斗中无法存档」被拒，新局就没有开局存档。先把它标成待删除。
	if is_instance_valid(_fight):
		_fight.queue_free()
	_start_real_run()


## 记下「已看过引导」。这里用 /root 取单例而不是直接写名字，免得这个脚本在
## 解析阶段就依赖自动加载（headless 测试在单例注册之前就会编译它）。
func _mark_seen() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings == null:
		push_warning("找不到 SettingsManager，引导标记没写入。")
		return
	settings.set_value("gameplay/tutorial_done", true)


## 教学局战败：收起引导，交给地图视图显示原本的失败面板。
##
## 收尾时要把门禁放回去、并退出分组：引导不再推进，但这场战斗（或之后
## 可能加的「重试」）不该继续被引导限制出牌、也不该继续拿规定好的开局手牌。
func _abort() -> void:
	if _completed:
		return
	_completed = true
	_release()
	_overlay.hide_all()


## 交还所有被引导接管的东西。
func _release() -> void:
	_restore_sequence_position()
	if is_instance_valid(_gui):
		_gui.play_gate = Callable()
		_gui.set_end_turn_enabled(true)
		if _gui.card_played.is_connected(_on_card_played):
			_gui.card_played.disconnect(_on_card_played)
	remove_from_group("tutorial_director")


## 用同一个角色开正式局。教学局不写档，正式局才记录开局。
func _start_real_run() -> void:
	# 单存档下重玩引导不能踩掉正在进行的这一局，直接回主菜单让人继续。
	if _has_saved_run():
		get_tree().change_scene_to_file("res://ui/start_menu/start_menu.tscn")
		return
	var path := run_state.character_scene_path
	if path.is_empty() and run_state.player_character != null:
		path = run_state.player_character.scene_file_path
	var character := load(path) as PackedScene if not path.is_empty() else null
	if character == null:
		push_warning("引导关结束时找不到角色场景：%s" % path)
		get_tree().change_scene_to_file("res://ui/character_select/character_select.tscn")
		return
	# 同样用运行时 load，避免解析期依赖角色选择脚本（它用 SaveManager/SeedGenerator）。
	var select_script := load("res://ui/character_select/character_select.gd") as GDScript
	if select_script == null:
		push_warning("引导关结束时找不到角色选择脚本。")
		return
	select_script.begin_run(get_tree(), character, false)
