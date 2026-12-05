extends ColorRect

signal departed
const BUTTON := preload("res://ui/rewards/reward_button.tscn")
const CARD_CHOICE := preload("res://ui/rewards/card_choice_popup.tscn")
const AMBER := preload("res://collections/templates/living_amber.tscn")
const POOL := preload("res://map/res/data/map_content_pool.tres")

const CARD_PITCH := 278.0
var moving_cards: Array[Button] = []
var starts: Array[float] = []
var ends: Array[float] = []
var slide_progress := 0.0:
	set(value):
		slide_progress = value
		for i in moving_cards.size():
			var fraction := smoothstep(0.12 * i, 0.76 + 0.12 * i, value)
			moving_cards[i].position.x = lerpf(starts[i], ends[i], fraction)

func _ready() -> void:
	# 引导关靠这个分组找到结算界面并把它高亮。
	add_to_group("settlement")

func _close_gap() -> void:
	# 保留正在播放的实际位置，避免停止动画时重新采样旧起点。
	$Motion.stop(true)
	moving_cards.clear()
	starts.clear()
	ends.clear()
	var slot := 0
	for button in %Rewards.get_children():
		if not button.visible:
			continue
		var target := slot * CARD_PITCH
		if not is_equal_approx(button.position.x, target):
			moving_cards.append(button)
			starts.append(button.position.x)
			ends.append(target)
		slot += 1
	if not moving_cards.is_empty():
		$Motion.play("slide")
	if slot == 0:
		%Leave.grab_focus()

func populate(player: RunPlayerState, encounter_seed: int, pool: CollectionPool, config: CollectionRewardConfig, node_type: int = MapNode.Type.BATTLE) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = encounter_seed
	var amount := POOL.roll_gold(node_type, rng)
	_offer("物资", "%s × %d" % [GameText.shared().currency_name, amount], AMBER, player.add_gold.bind(amount))
	if not player.deck.reward_pool.is_empty():
		var cards := pick_cards(player.deck.reward_pool, rng, 3)
		if not cards.is_empty():
			var placeholder := CardData.new()
			placeholder.display_name = "三选一"
			placeholder.display_note = "点击后从三张战术卡牌中选择一张加入卡组。"
			_offer("战术卡牌", "三选一", null, _offer_card_choice.bind(cards, player), placeholder)
	var item := pool.offer(config, rng)
	if item != null:
		# 一次性藏品的档位在展示时就定下来，奖励卡上能直接看到升到几级。
		var item_level := pool.roll_use_level(item, rng)
		var item_title := item.display_name + CardText.level_suffix(item_level)
		var claim := func() -> bool: return pool.claim(item, null, item_level)
		_offer("收藏品", item_title, null, claim, null, item)
	%Leave.pressed.connect(func(): departed.emit(), CONNECT_ONE_SHOT)
	%Rewards.get_child(0).grab_focus()


## 从奖励池中抽取 [param count] 张互不相同的牌，每一张独立按 55/35/10 定档。
static func pick_cards(source: Array[CardData], rng: RandomNumberGenerator, count: int) -> Array[CardData]:
	var candidates: Array[CardData] = []
	for card in source:
		if card != null and not candidates.has(card):
			candidates.append(card)
	var result: Array[CardData] = []
	while result.size() < count and not candidates.is_empty():
		var index := rng.randi_range(0, candidates.size() - 1)
		result.append(LevelTuning.roll_card(candidates[index], rng))
		candidates.remove_at(index)
	return result


## 奖励按钮只负责打开弹窗；真正加入卡组发生在玩家选中一张牌之后。
func _offer_card_choice(cards: Array[CardData], player: RunPlayerState) -> void:
	var popup = CARD_CHOICE.instantiate()
	var tree := get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(popup)
	popup.present(cards, "选择一张战术卡牌")
	popup.chosen.connect(player.add_card)


func _offer(category: String, title: String, scene: PackedScene, grant: Callable, card: CardData = null, item: Collectible = null) -> void:
	var button = BUTTON.instantiate()
	button.position.x = %Rewards.get_child_count() * CARD_PITCH
	%Rewards.add_child(button)
	button.taken.connect(_close_gap)
	button.configure(category, title, scene, grant, card, item)
