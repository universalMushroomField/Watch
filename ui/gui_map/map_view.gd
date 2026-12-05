## 地图视图。
##
## 显示当前幕的六边形蜂巢和崩解度，点击已探索节点的未探索邻居前进。战斗节点切到
## [BaseFight]，胜利后进入奖励结算；休息点、未知事件和商店各自带自己的面板。
## 既作为 run.tscn 的子场景使用，也可以单独运行调试（此时会自己创建一份 [RunState]）。
extends Control

const Sfx := preload("res://components/ui_sfx.gd")

@export var content_scenes: Dictionary[MapNode.Type, PackedScene] = {
	MapNode.Type.BATTLE: preload("res://fight/templates/base_fight.tscn"),
	MapNode.Type.BOSS: preload("res://ui/gui_map/content/boss.tscn"),
	MapNode.Type.ELITE: preload("res://ui/gui_map/content/elite.tscn"),
	MapNode.Type.EVENT: preload("res://ui/gui_map/content/event.tscn"),
	MapNode.Type.REST: preload("res://ui/gui_map/content/rest.tscn"),
	MapNode.Type.SHOP: preload("res://ui/gui_map/content/shop.tscn"),
	MapNode.Type.START: preload("res://ui/gui_map/content/start.tscn"),
}

## 单局状态。留空时自己创建一份，方便单独运行地图场景调试。
@export var run_state: RunState

## 普通节点面板尺寸；商店需要更宽的左右布局。
const DEFAULT_PANEL_SIZE := Vector2(600, 440)
const SHOP_PANEL_SIZE := Vector2(1280, 820)


@onready var _act_label: Label = %ActLabel
@onready var _health_label: Label = %HealthLabel
@onready var _gold_label: Label = %GoldLabel
@onready var _deck_label: Label = %DeckLabel
@onready var _seed_label: Label = %SeedLabel
@onready var _decay_label: Label = %DecayLabel
@onready var _decay_bar: ProgressBar = %DecayBar
@onready var _hex_layer: MapHexLayer = %MapLayer0
@onready var _board_input: MapBoardInput = %BoardInput
@onready var _status_label: Label = %StatusLabel
@onready var _overlay: Control = %Overlay
@onready var _panel: PanelContainer = $Overlay/Panel
@onready var _panel_title: Label = %PanelTitle
@onready var _choices: VBoxContainer = %Choices
@onready var _collection_bar = %CollectionBar
@onready var _guide_layer: Control = %GuideCorners
var _guide_markers: Dictionary[int, TextureRect] = {}
var _guide_frame := 0
var _guide_elapsed := 0.0

## 当前的地图进度。
var run: MapRun
var _status_tween: Tween
var _panel_open := false
const CALCIUM_STACK_CAP := 5
const GUIDE_CORNERS := preload("res://public/ui/kit/guide_corners_fix.png")
const GUIDE_FRAME_COUNT := 12
const GUIDE_FRAME_SIZE := Vector2(48, 48)
const GUIDE_FRAME_TIME := 0.08
var _inspector_button: Button
var _battle_layer: CanvasLayer
var _battle_transitioning := false


func _ready() -> void:
	$Overlay/DeckView/%ClosePile.pressed.connect(_close_panel)
	add_to_group("debug_map_views")
	if run_state == null:
		run_state = RunState.new()
		run_state.name = "RunState"
		add_child(run_state)

	run_state.prepare()
	_status_label.text = GameText.shared().travel_hint
	run = run_state.map
	if run == null:
		run = run_state.create_map(_hex_layer.make_layout(run_state.map_config))
	_collection_bar.bind(run_state.backpack, Callable(), true)
	_collection_bar.use_requested.connect(_on_collectible_use)

	run_state.act_started.connect(_on_act_started)
	run.node_entered.connect(_on_node_entered)
	run.node_travel_rejected.connect(_on_node_travel_rejected)
	_board_input.node_pressed.connect(_on_node_pressed)
	%DeckButton.pressed.connect(_open_inspector.bind(%DeckButton))
	%StageButton.pressed.connect(_open_inspector.bind(%StageButton))
	%CopySeedButton.pressed.connect(_on_copy_seed_pressed)
	_apply_region_art()
	_hex_layer.show_run(run)
	_board_input.set_run(run)
	_refresh()
	if not run_state.battle_pending and not run.location_pending:
		_play_map_entrance()
	if run_state.battle_pending and run.get_current_node().enemy_group != null:
		_start_battle()
	elif run.location_pending:
		_enter_content(run.get_current_node(), true)


func _apply_region_art() -> void:
	$RegionBackdrop.texture = RunState.REGION_BACKDROPS[run_state.map_type]
	_hex_layer.get_node("MeshInstance3D2").hide()
	var terrain := _hex_layer.terrain as MapTerrainModel
	terrain.apply_region_palette(run_state.map_type == RunState.MapType.喉舌)


func _refresh() -> void:
	var copy := GameText.shared()
	_act_label.text = copy.act_label_format % (run_state.act_index + 1) + " · " + RunState.MapType.keys()[run_state.map_type]
	_health_label.text = copy.health_label_format % [
		run_state.player.health, run_state.player.max_health]
	_gold_label.text = copy.currency_amount_format % [copy.currency_name, run_state.player.gold]
	_deck_label.text = copy.deck_label_format % run_state.player.get_deck_size()
	_seed_label.text = copy.seed_label_format % SeedGenerator.format_seed(run_state.run_seed)
	var stage := run.get_extreme_stage()
	_decay_label.text = copy.decay_label_format % [run.extreme_steps, stage, copy.stage_names[stage]]
	_decay_bar.value = run.get_decay_ratio()
	_hex_layer.refresh()
	_sync_guide_markers()


func _on_act_started(_act_index: int, _graph: MapGraph) -> void:
	_apply_region_art()
	_hex_layer.show_run(run)
	_board_input.set_run(run)
	_refresh()
	_play_map_entrance()
	_show_status(GameText.shared().act_started_format % (run_state.act_index + 1))


func _on_node_entered(node: MapNode) -> void:
	if node.special_marker:
		node.special_marker = false
		_grant_special_marker_reward()
		_hex_layer.refresh()
	if node.type not in [MapNode.Type.BATTLE, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		var calcium := run_state.player.calcium_damage_per_non_battle
		if calcium > 0:
			run_state.player.next_battle_damage_bonus = mini(
				CALCIUM_STACK_CAP,
				run_state.player.next_battle_damage_bonus + calcium)
	run_state.battle_pending = node.enemy_group != null
	_refresh()
	if run.stage_changed:
		_show_stage_toast()
	_enter_content(node)


## 用掉一件一次性藏品：标记已用并刷新藏品栏（控件右下角会变成「已用」）。
func _consume(item: Collectible) -> void:
	if run_state.backpack == null:
		return
	run_state.backpack.mark_used(item)
	_collection_bar.bind(run_state.backpack, Callable(), true)


## 玩家在藏品详情面板里点了「使用」：在这里分派一次性藏品的效果。
## 拿到藏品不会自动触发，玩家想什么时候用就什么时候用。
func _on_collectible_use(item: Collectible) -> void:
	if item == null or run == null or _battle_layer != null or _panel_open:
		return
	# 正在选落点时再点一次同一件藏品 = 取消，不用去碰键盘。
	if _board_input.is_picking():
		_cancel_pick()
		return
	if run_state.backpack == null or not run_state.backpack.can_use(item):
		_show_status("这件收藏品现在用不了。")
		return
	match item.use_action:
		&"random_battle":
			if run_state.backpack.level_of(item) >= 2:
				_choose_battle_destination(item)
			else:
				_use_random_battle(item)
		&"supply_list":
			_use_supply_list(item)
		&"useless_key":
			_use_useless_key(item)
		_:
			_consume(item)
			_show_status("这件收藏品没有可执行的效果。")


## 未探索的战斗/精英节点：随机传送与自选落点共用同一份候选。
func _battle_destinations() -> Array[MapNode]:
	var candidates: Array[MapNode] = []
	for node in run.graph.nodes:
		if not node.visited and node.type in [MapNode.Type.BATTLE, MapNode.Type.ELITE]:
			candidates.append(node)
	return candidates


## 2 级及以上的染血卷轴：让玩家直接在地图上点一个落点。
## 按钮列表要玩家对照坐标找节点，节点一多就挑不准，所以改成在图上选：
## 候选节点会先点亮，鼠标移上去换成悬停色，Esc 取消且不消耗藏品。
func _choose_battle_destination(item: Collectible) -> void:
	var candidates := _battle_destinations()
	if candidates.is_empty():
		_consume(item)
		_show_status("没有可移动到的战斗节点。")
		return
	var ids: Array[int] = []
	for node in candidates:
		ids.append(node.id)
	_begin_pick(item, ids)
	_show_status(GameText.shared().collectible_pick_hint)


## 进入选点模式：点亮候选，地图本身的点击由输入层接手。
func _begin_pick(item: Collectible, ids: Array[int]) -> void:
	_board_input.begin_pick(item, ids)


## 退回普通地图交互。藏品只在 ``_travel_to_destination`` 里扣除，取消不消耗。
func _end_pick() -> void:
	_board_input.end_pick()


## 选点模式下点了地图上的某个节点。
func _resolve_destination_pick(node: MapNode) -> void:
	if not _board_input.is_picking():
		return
	if not _battle_destinations().has(node):
		_show_status(GameText.shared().collectible_pick_invalid)
		return
	var item := _board_input.pick_item
	_end_pick()
	_travel_to_destination(item, node)


## 取消选点（Esc 或点击藏品栏里同一件东西）。
func _cancel_pick() -> void:
	if not _board_input.is_picking():
		return
	var label := run_state.backpack.label_of(_board_input.pick_item)
	_end_pick()
	_show_status(GameText.shared().collectible_pick_cancelled_format % label)


func _travel_to_destination(item: Collectible, node: MapNode) -> void:
	if node == null or not _battle_destinations().has(node):
		_show_status("这个节点已经不能去了。")
		return
	_autosave()
	_consume(item)
	run.debug_free_move = true
	var moved := run.travel_to(node.id)
	run.debug_free_move = false
	if not moved:
		_show_status("移动失败。")
		run_state.backpack.used.erase(item)
		return
	_autosave()


func _use_useless_key(item: Collectible) -> void:
	var candidates: Array[MapNode] = []
	for node in run.graph.nodes:
		if not node.visited and node.id != run.current_id and not node.special_marker:
			candidates.append(node)
	if candidates.is_empty():
		_consume(item)
		_show_status("地图上没有可标记的节点。")
		return
	var target: MapNode = candidates[run.encounter_rng.randi_range(0, candidates.size() - 1)]
	target.special_marker = true
	_consume(item)
	_hex_layer.refresh()
	_show_status("无用密钥标记了「%s」节点。" % target.get_type_label())
	_autosave()


func _grant_special_marker_reward() -> void:
	var pool := run_state.collection_pool
	if pool == null or run_state.backpack == null:
		return
	var candidates := pool.available()
	var gained: Array[Collectible] = []
	while gained.size() < 2 and not candidates.is_empty():
		var item := CollectionPool.pick_weighted(candidates, run.encounter_rng)
		if item != null:
			candidates.erase(item)
		if item != null and pool.claim(item, run.encounter_rng):
			gained.append(item)
	if gained.is_empty():
		_show_status("标记节点里没有可获得的收藏品。")
		return
	var names: Array[String] = []
	for item in gained:
		names.append(run_state.backpack.label_of(item))
	_show_status("标记节点：获得 %s。" % "、".join(names))


func _use_random_battle(item: Collectible) -> void:
	var candidates: Array[MapNode] = []
	for node in run.graph.nodes:
		if not node.visited and node.type in [MapNode.Type.BATTLE, MapNode.Type.ELITE]:
			candidates.append(node)
	if candidates.is_empty():
		_consume(item)
		_show_status("没有可移动到的战斗节点。")
		return
	var target: MapNode = candidates[run.encounter_rng.randi_range(0, candidates.size() - 1)]
	_autosave()
	_consume(item)
	run.debug_free_move = true
	var moved := run.travel_to(target.id)
	run.debug_free_move = false
	if not moved:
		_show_status("随机移动失败。")
		return
	if _battle_layer != null:
		return


func _use_supply_list(item: Collectible) -> void:
	var pool: Array[CardData] = []
	for card in run_state.player.deck.reward_pool:
		if card != null and card.max_level() >= 2 and not pool.has(card):
			pool.append(card)
	if pool.is_empty():
		_consume(item)
		_show_status("奖励池里没有可用的牌。")
		return
	# 补给清单固定给 2 级牌。
	var cards: Array[CardData] = []
	while cards.size() < 3 and not pool.is_empty():
		var index := run.encounter_rng.randi_range(0, pool.size() - 1)
		cards.append(pool[index].duplicate_slot(2))
		pool.remove_at(index)
	var popup := preload("res://ui/rewards/card_choice_popup.tscn").instantiate() as CardChoicePopup
	add_child(popup)
	popup.canceled.connect(func() -> void:
		_consume(item)
	)
	popup.chosen.connect(func(card: CardData) -> void:
		if run_state.player.add_card(card):
			run_state.player.mark_assist(run_state.player.deck.cards[-1])
		_consume(item)
		_refresh())
	popup.present(cards, "补给清单：选择一张 2 级牌")


func debug_can_advance_stage() -> bool:
	return run != null and _battle_layer == null and not _panel_open and run.get_extreme_stage() + 1 < MapRun.STAGE_COUNT


func debug_advance_stage() -> void:
	if not debug_can_advance_stage():
		return
	run.extreme_steps = run.get_stage_step(run.get_extreme_stage() + 1)
	run.decay_changed.emit(run.get_decay_ratio())
	_refresh()
	_show_stage_notice()


## 步数文案：整数不带小数点，重访攒出来的 .25 才显示小数。
static func _format_steps(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return "%.2f" % value


## 崩解度升一档时用不打断的状态提示报一句，详情留给顶栏的阶段按钮。
func _show_stage_toast() -> void:
	var copy := GameText.shared()
	var stage := run.get_extreme_stage()
	_show_status("%s%s　%s" % [copy.stage_caption, copy.stage_names[stage], copy.stage_effects[stage]])


func _show_stage_notice(after_close := Callable()) -> void:
	var copy := GameText.shared()
	var stage := run.get_extreme_stage()
	_open_panel(copy.stage_names[stage])
	var lines := [copy.stage_caption, copy.stage_effects[stage], copy.stage_quotes[stage]]
	for index in lines.size():
		var label := Label.new()
		label.text = lines[index]
		label.add_theme_font_size_override("font_size", [12, 24, 12][index])
		if index == 2:
			label.add_theme_color_override("font_color", ArtPalette.color(29))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_choices.add_child(label)
	_add_action(copy.continue_action, func():
		_close_panel()
		if after_close.is_valid():
			after_close.call())


func _enter_content(node: MapNode, resume := false) -> void:
	if node.enemy_group != null:
		_start_battle()
		return
	# 枢纽有两种形态：本幕第一个枢纽给一次支援，之后的枢纽只是传送点。
	if node.type == MapNode.Type.HUB:
		_show_hub(node)
		return
	var is_shop := node.type == MapNode.Type.SHOP
	_open_panel(node.get_type_label(), SHOP_PANEL_SIZE if is_shop else DEFAULT_PANEL_SIZE)
	var content: PackedScene = content_scenes.get(node.type)
	if content != null:
		var panel := content.instantiate()
		_choices.add_child(panel)
		if is_shop and panel.has_method("present"):
			panel.farewell.connect(_show_status)
			panel.closed.connect(_finish_location, CONNECT_ONE_SHOT)
			panel.present(run_state.player, run_state.collection_pool, node.shop_state, resume)
			return
		if node.type == MapNode.Type.EVENT and panel.has_method("present"):
			panel.closed.connect(_finish_location, CONNECT_ONE_SHOT)
			_panel_title.text = panel.present(run_state.player, run_state.encounter_seed())
			return
		if node.type == MapNode.Type.REST and panel.has_method("present"):
			panel.closed.connect(_finish_location, CONNECT_ONE_SHOT)
			_panel_title.text = panel.present(run_state.player)
			return
	if node.support_available:
		_show_support(node)
		return
	_add_action(GameText.shared().close_panel_action, _finish_location)


## 枢纽面板：给过支援时把说明和支援动作放在一起，用掉之后只留传送说明。
func _show_hub(node: MapNode) -> void:
	if node.support_available:
		_show_support(node)
		return
	_open_panel(node.get_type_label(), DEFAULT_PANEL_SIZE)
	_support_line(GameText.shared().hub_activated_text)
	_add_action(GameText.shared().close_panel_action, _finish_location)


## 支援面板。首个枢纽和支援节点共用同一套动作，只是标题与顶行说明不同。
func _show_support(node: MapNode) -> void:
	var texts := GameText.shared()
	var is_hub := node.type == MapNode.Type.HUB
	_open_panel("枢纽" if is_hub else "支援", DEFAULT_PANEL_SIZE)
	var remaining := maxi(node.support_choices - node.support_choices_used, 0)
	if is_hub:
		_support_line(texts.hub_support_intro)
	var remaining_hint := (texts.support_single_hint if remaining <= 1
			else texts.support_remaining_format % remaining)
	_support_line(remaining_hint)
	_support_group("卡组")
	var supply := _add_captioned_action("补给支援：从六张牌中选择一张",
			"从奖励池随机展示六张牌，选择一张加入卡组。", _support_supply.bind(node))
	supply.name = "SupportSupply"
	var upgradable := run_state.player.upgradable_slots()
	var upgrade := _add_captioned_action("强化支援：免费升级一张牌",
			"选择一张未满 3 级的牌免费升 1 级。" if not upgradable.is_empty() else "卡组里没有可升级的牌。",
			_support_upgrade.bind(node))
	upgrade.name = "SupportUpgrade"
	upgrade.disabled = upgradable.is_empty()
	_support_group("战场")
	var stage := run.get_extreme_stage()
	if stage >= 1:
		_add_captioned_action("燃烧支援：下一场战斗敌方失去一半生命",
				"进入下一个战斗节点时，所有敌人当前生命减半。", _support_fire.bind(node))
	else:
		_add_captioned_action("燃烧弹扫荡：清剿一个非 Boss 战斗节点",
				"不进入战斗，直接把一个未访问的普通/精英战斗节点清空。", _support_sweep.bind(node))
	_support_group("收获")
	var pool := run_state.collection_pool
	var can_collect := pool != null and not pool.available().is_empty()
	var collectible := _add_captioned_action("获得一件收集品",
			"从当前可获得的收藏品中随机获得一件。" if can_collect else "当前没有可获得的收藏品。",
			_support_collectible.bind(node))
	collectible.disabled = not can_collect
	# 枢纽只是给一次支援，不叫「支援」；按钮也跟着换文案。
	_add_action("离开" if is_hub else "离开支援", _leave_support.bind(node))


## 强化支援：列出卡组里所有未满级的牌，选中一张免费升 1 级，占用本次支援次数。
func _support_upgrade(node: MapNode) -> void:
	var player := run_state.player
	var slots := player.upgradable_slots()
	if slots.is_empty():
		_show_status("卡组里没有可升级的牌。")
		return
	_open_panel("强化支援", DEFAULT_PANEL_SIZE)
	_support_line("选择一张牌免费升 1 级，本次选择计入支援次数。")
	for index in slots:
		var card := player.deck.cards[index]
		if card == null:
			continue
		var preview := card.upgraded()
		var button := _add_action("%s → %s" % [card.face_name(), preview.face_name()],
				_support_upgrade_at.bind(node, index))
		button.tooltip_text = preview.description_text()
	_add_action("返回支援", _show_support.bind(node))


func _support_upgrade_at(node: MapNode, index: int) -> void:
	var upgraded := run_state.player.upgrade_card_at(index)
	if upgraded == null:
		_show_status("这张牌已经无法升级。")
		return
	_complete_support(node, "强化支援：「%s」。" % upgraded.face_name())


## 支援面板的分组小标题。
func _support_group(title: String) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", ArtPalette.color(29))
	_choices.add_child(label)


## 动作按钮 + 直接露在下面的效果说明（不再只挂在 tooltip 上）。
func _add_captioned_action(text: String, caption: String, callback: Callable) -> Button:
	var button := _add_action(text, callback)
	button.tooltip_text = caption
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.modulate.a = 0.78
	_choices.add_child(label)
	return button


func _support_line(message: String) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = message
	_choices.add_child(label)


func _support_supply(node: MapNode) -> void:
	var pool: Array[CardData] = []
	for card in run_state.player.deck.reward_pool:
		if card != null and not pool.has(card):
			pool.append(card)
	var rng := RandomNumberGenerator.new()
	rng.seed = run_state.get_reward_seed(node.id)
	# 六个候选各自独立按 55/35/10 定档。
	var cards: Array[CardData] = []
	while cards.size() < mini(6, pool.size()):
		var index := rng.randi_range(0, pool.size() - 1)
		cards.append(LevelTuning.roll_card(pool[index], rng))
		pool.remove_at(index)
	if cards.is_empty():
		_show_status("奖励池里没有可用的牌。")
		return
	var popup := preload("res://ui/rewards/card_choice_popup.tscn").instantiate() as CardChoicePopup
	var tree := get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(popup)
	popup.present(cards, "补给支援：从 %d 张牌中选择一张" % cards.size())
	popup.chosen.connect(func(card: CardData) -> void:
		if run_state.player.add_card(card):
			_complete_support(node, "补给支援：获得「%s」。" % card.face_name()))


func _support_sweep(node: MapNode) -> void:
	var targets: Array[MapNode] = []
	for target in run.graph.nodes:
		if not target.visited and target.type in [MapNode.Type.BATTLE, MapNode.Type.ELITE]:
			targets.append(target)
	if targets.is_empty():
		_show_status("当前没有可清剿的战斗节点。")
		return
	_open_panel("燃烧弹扫荡", DEFAULT_PANEL_SIZE)
	_support_line("选择一个非 Boss 战斗节点直接清剿。")
	for target in targets:
		_add_action("清剿%s节点" % target.get_type_label(), _sweep_target.bind(node, target))
	_add_action("返回支援", _show_support.bind(node))


func _sweep_target(node: MapNode, target: MapNode) -> void:
	if run.clear_battle_node(target.id):
		_hex_layer.refresh()
		_complete_support(node, "燃烧弹扫荡：已清剿%s节点。" % target.get_type_label())
	else:
		_show_status("该节点已无法清剿。")


func _support_fire(node: MapNode) -> void:
	run_state.fire_support_pending = true
	_complete_support(node, "燃烧支援：下一场战斗开始时敌方失去一半生命。")


func _support_collectible(node: MapNode) -> void:
	var pool := run_state.collection_pool
	if pool == null:
		return
	var candidates := pool.available()
	if candidates.is_empty():
		_show_status("当前没有可获得的收藏品。")
		return
	var item := CollectionPool.pick_weighted(candidates, run.encounter_rng)
	if item == null or not pool.claim(item, run.encounter_rng):
		_show_status("收藏品领取失败。")
		return
	var one_shot := item.one_shot
	var usage := "可在藏品栏里点它使用。" if one_shot else "已生效。"
	_complete_support(node, "支援：获得收藏品「%s」，%s" % [run_state.backpack.label_of(item), usage])


func _complete_support(node: MapNode, message: String) -> void:
	node.support_choices_used += 1
	_show_status(message)
	if node.support_choices_used < node.support_choices:
		_show_support(node)
		return
	node.support_available = false
	run.location_pending = false
	node.finish_exploration()
	_close_panel()
	_autosave()


func _leave_support(node: MapNode) -> void:
	node.support_choices_used = node.support_choices
	node.support_available = false
	_finish_location()


func _finish_location() -> void:
	run.location_pending = false
	run.get_current_node().support_available = false
	run.get_current_node().finish_exploration()
	_close_panel()
	_autosave()


func _start_battle() -> void:
	if _battle_layer != null or _battle_transitioning:
		return
	_battle_transitioning = true
	SceneTransition.show_transition(get_tree(), _enter_battle)


func _enter_battle() -> void:
	var battle := content_scenes[MapNode.Type.BATTLE].instantiate() as BaseFight
	run_state.prepare_battle(battle)
	battle.finished.connect(_on_battle_finished.bind(battle), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	_battle_layer = CanvasLayer.new()
	_battle_layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_battle_layer)
	_battle_layer.add_child(battle)
	_battle_transitioning = false


func _on_battle_finished(victory: bool, battle: BaseFight) -> void:
	if _battle_transitioning:
		return
	_battle_transitioning = true
	SceneTransition.show_transition(get_tree(), func() -> void:
		_battle_transitioning = false
		_finish_battle(victory, battle))


func _finish_battle(victory: bool, battle: BaseFight) -> void:
	run_state.battle_pending = false
	run_state.finish_battle(battle)
	battle.hide()
	battle.queue_free()
	if victory:
		if not run_state.tutorial and run_state.allow_autosave:
			SaveManager.record_battle_won()
		if _is_final_boss():
			# 最后一幕的 Boss：不给常规战利品，直接进本局结算。
			run_state.completed = true
			if not run_state.tutorial:
				SaveManager.finish_run(true, run_state.act_index)
			_show_run_summary(true)
			return
		var settlement := preload("res://ui/rewards/settlement.tscn").instantiate()
		_battle_layer.add_child(settlement)
		settlement.populate(run_state.player, run_state.get_reward_seed(run.current_id), run_state.collection_pool, battle.collection_reward, run.get_current_node().type)
		settlement.departed.connect(_leave_settlement, CONNECT_ONE_SHOT)
		return
	if not run_state.tutorial and run_state.allow_autosave:
		SaveManager.finish_run(false, run_state.act_index)
	_show_run_summary(false)


## 是不是最后一幕的 Boss（打完这局就结束）。
func _is_final_boss() -> bool:
	var node := run.get_current_node()
	if node == null or node.type != MapNode.Type.BOSS:
		return false
	return run_state.act_index >= RunState.MapType.size() - 1


## 一局结束：本体总结画面替代奖励结算与失败面板。
func _show_run_summary(victory: bool) -> void:
	var summary := preload("res://ui/rewards/run_summary.tscn").instantiate() as RunSummary
	_battle_layer.add_child(summary)
	summary.populate(run_state, victory)


func _leave_settlement() -> void:
	if _battle_transitioning:
		return
	_battle_transitioning = true
	SceneTransition.show_transition(get_tree(), func() -> void:
		_battle_transitioning = false
		_finish_settlement())


func _finish_settlement() -> void:
	run.get_current_node().finish_exploration()
	_return_to_map()
	var finished := false
	if run.current_id == run.graph.boss_id:
		# 先推进到下一幕再写档，避免留下「Boss 已清理、act_index 仍是旧幕」的死档。
		run_state.advance_act()
		if run_state.completed:
			finished = true
			if run_state.allow_autosave:
				SaveManager.finish_run(true, run_state.act_index)
			_open_panel(GameText.shared().victory_title)
			_add_action(GameText.shared().menu_action, func(): get_tree().change_scene_to_file("res://ui/start_menu/start_menu.tscn"))
	if not finished:
		_autosave()
		_refresh()


func _return_to_map() -> void:
	_battle_layer.queue_free()
	_battle_layer = null
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	_refresh()
	_play_map_entrance()


func _play_map_entrance() -> void:
	_hex_layer.play_entrance()
	_guide_layer.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(MapHexLayer.ENTRANCE_TERRAIN_TIME
			+ MapHexLayer.ENTRANCE_GUIDE_DELAY / MapHexLayer.ENTRANCE_SPEED)
	tween.tween_property(_guide_layer, "modulate:a", 1.0,
			MapHexLayer.AUX_FADE_TIME / MapHexLayer.ENTRANCE_SPEED).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_node_travel_rejected(_node_id: int) -> void:
	_show_status(GameText.shared().travel_rejected_message)


func _on_node_pressed(node: MapNode) -> void:
	if _battle_layer != null or _battle_transitioning or _panel_open:
		return
	if _board_input.is_picking():
		_resolve_destination_pick(node)
		return
	if node.id == run.current_id:
		return
	if not node.visited and run.can_travel_to(node.id):
		_autosave()
	var revisiting := node.visited
	if run.travel_to(node.id) and revisiting:
		_refresh()
		var open_content := Callable()
		if node.has_repeatable_content():
			open_content = _enter_content.bind(node)
		if run.stage_changed:
			_show_stage_toast()
		if open_content.is_valid():
			open_content.call()


func _open_inspector(button: Button) -> void:
	if _panel_open or _battle_layer != null:
		return
	_inspector_button = button
	if button == %StageButton:
		_show_stage_notice()
		var stage := run.get_extreme_stage()
		var progress := "累计 %s 步" % _format_steps(run.extreme_steps)
		if stage + 1 < run.stage_steps.size():
			var gap := run.get_stage_step(stage + 1) - run.extreme_steps
			progress += " · 距下一阶段 %s 步" % _format_steps(gap)
		else:
			progress += " · 最终阶段"
		_panel_title.text += "　" + progress
		(_choices.get_child(-1) as Button).grab_focus(true)
		return
	_open_panel(_deck_label.text)
	$Overlay/Panel.hide()
	var viewer := $Overlay/DeckView as Control
	var grid := viewer.get_node("%PileGrid") as GridContainer
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	viewer.show()
	grid.columns = maxi(1, int((viewer.size.x - 70.0) / 204.0))
	for card in run_state.player.deck.cards:
		if card == null:
			continue
		var preview := preload("res://shop/scripts/product_button.gd").new()
		preview.setup_card(card, 1.5)
		preview.mouse_default_cursor_shape = Control.CURSOR_ARROW
		Sfx.tag(preview, Sfx.NONE)
		grid.add_child(preview)
	viewer.get_node("%PileTitle").text = _deck_label.text
	viewer.get_node("%EmptyMessage").visible = grid.get_child_count() == 0
	viewer.get_node("%PileScroll").scroll_vertical = 0
	viewer.get_node("%ClosePile").grab_focus(true)



func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _board_input.is_picking():
		get_viewport().set_input_as_handled()
		_cancel_pick()
		return
	if _inspector_button != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_panel()


func _on_copy_seed_pressed() -> void:
	DisplayServer.clipboard_set(SeedGenerator.format_seed(run_state.run_seed))
	_show_status(GameText.shared().copy_seed_message)


func debug_can_advance() -> bool:
	return run != null and _battle_layer == null and run_state.player.health > 0 and run_state.act_index + 1 < run_state.region_order.size()


func debug_set_free_move(enabled: bool) -> void:
	run.debug_free_move = enabled
	_refresh()


func _advance_act() -> void:
	run_state.advance_act()
	_close_panel()


func _set_panel_size(size: Vector2) -> void:
	_panel.offset_left = -size.x * 0.5
	_panel.offset_top = -size.y * 0.5
	_panel.offset_right = size.x * 0.5
	_panel.offset_bottom = size.y * 0.5


func _open_panel(title: String, panel_size: Vector2 = DEFAULT_PANEL_SIZE) -> void:
	_set_panel_size(panel_size)
	_panel_title.text = title
	_clear_choices()
	_overlay.visible = true
	_panel_open = true


func _close_panel() -> void:
	_set_panel_size(DEFAULT_PANEL_SIZE)
	$Overlay/DeckView.hide()
	$Overlay/Panel.show()
	_overlay.visible = false
	_panel_open = false
	if _inspector_button != null:
		_inspector_button.grab_focus(true)
		_inspector_button = null
	_refresh()


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


func _add_action(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.pressed.connect(callback)
	_choices.add_child(button)
	return button


## 棋盘层，引导关用来把地点位置换算成屏幕矩形。
func _process(delta: float) -> void:
	if run == null or _guide_markers.is_empty():
		return
	_guide_elapsed += delta
	if _guide_elapsed >= GUIDE_FRAME_TIME:
		_guide_elapsed = 0.0
		_guide_frame = (_guide_frame + 1) % GUIDE_FRAME_COUNT
		for marker in _guide_markers.values():
			marker.texture = _guide_texture(_guide_frame)
	_update_guide_markers()


func _sync_guide_markers() -> void:
	if run == null or _guide_layer == null:
		return
	var wanted := {}
	for node in run.get_reachable_nodes():
		# 角框只提示尚未探索的目标；已访问节点可以点，但不再重复画引导。
		if node.visited:
			continue
		wanted[node.id] = true
		if not _guide_markers.has(node.id):
			var marker := TextureRect.new()
			marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			marker.stretch_mode = TextureRect.STRETCH_SCALE
			marker.texture = _guide_texture(_guide_frame)
			marker.size = Vector2(64, 64)
			_guide_layer.add_child(marker)
			_guide_markers[node.id] = marker
	for id in _guide_markers.keys():
		if not wanted.has(id):
			var old: TextureRect = _guide_markers[id]
			old.queue_free()
			_guide_markers.erase(id)
	_update_guide_markers()


func _update_guide_markers() -> void:
	if run == null or _hex_layer == null or _hex_layer.camera == null:
		return
	var camera := _hex_layer.camera as Camera3D
	for node in run.get_reachable_nodes():
		if node.visited:
			continue
		var marker: TextureRect = _guide_markers.get(node.id)
		var location := _hex_layer.get_location(node.id)
		if marker == null or location == null:
			continue
		var rect := location.get_icon_screen_rect(camera)
		if not rect.has_area():
			marker.hide()
			continue
		var size := maxf(56.0, maxf(rect.size.x, rect.size.y) * 1.55)
		marker.size = Vector2.ONE * size
		marker.position = rect.get_center() - marker.size * 0.5
		marker.show()


func _guide_texture(frame: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = GUIDE_CORNERS
	atlas.region = Rect2(frame * GUIDE_FRAME_SIZE.x, 0, GUIDE_FRAME_SIZE.x, GUIDE_FRAME_SIZE.y)
	return atlas


func get_hex_layer() -> MapHexLayer:
	return _hex_layer


## 引导关不写档：这一局的进度和统计都不应该留下来。
func _autosave() -> void:
	if run_state.tutorial:
		return
	# 战斗中写档会被 SaveManager 拒绝（支援拿走一次性藏品后可能立刻开打），先跳过。
	if SaveManager.is_battle_active():
		return
	SaveManager.autosave_run(run_state)


## 在底部状态栏显示提示，1.5 秒后淡出。
func _show_status(message: String) -> void:
	_status_label.text = message
	_status_label.modulate.a = 1.0
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	_status_tween = create_tween()
	_status_tween.tween_interval(1.5)
	_status_tween.tween_property(_status_label, "modulate:a", 0.0, 0.5)
