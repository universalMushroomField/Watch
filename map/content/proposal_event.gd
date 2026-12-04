extends VBoxContainer

signal closed
enum Kind { REMOVE, UPGRADE, THORNS, AIRDROP, SUPPLY, BLOOD }
const EVENTS := preload("res://map/res/data/events/proposal_events.json")
const BAD_DROP := preload("res://map/res/data/events/crystal_residue.tres")
const CARD_CHOICE := preload("res://ui/rewards/card_choice_popup.tscn")

var player: RunPlayerState
var rng := RandomNumberGenerator.new()
var entry: Dictionary
var resolved := false
var _choice_open := false

func present(state: RunPlayerState, encounter_seed: int) -> String:
	player = state
	rng.seed = encounter_seed
	var kind := rng.randi_range(0, Kind.size() - 1)
	entry = EVENTS.data[kind]
	_line(entry.body)
	match kind:
		Kind.REMOVE, Kind.SUPPLY:
			_cards(kind)
		Kind.UPGRADE:
			_action("前往瞭望塔", _visit_tower)
			_action("绕行", _finish.bind("你们继续前进。"))
		Kind.THORNS:
			_action("穿过荆棘（失去 1 生命，最低保留 1）", _thorns)
		Kind.AIRDROP:
			_action("打开空投箱（75% 2 级牌，25% 污染）", _airdrop)
			_action("直接绕过", _finish.bind("你们没有碰空投箱，继续前进。"))
		Kind.BLOOD:
			var accept := _action("接受交易（获得 12 晶珀，50% 失去 2 生命）", _blood)
			accept.disabled = player.health <= 2
			_action("拒绝", _finish.bind(entry.branch.get_slice("拒绝：", 1)))
	return entry.title

func _visit_tower() -> void:
	_clear()
	_line(entry.branch)
	_cards(Kind.UPGRADE)

func _cards(kind: int) -> void:
	var deck := player.deck
	var source: Array[CardData] = deck.reward_pool if kind == Kind.SUPPLY else deck.cards
	var candidates: Array[int] = []
	for i in source.size():
		if source[i] != null and (kind != Kind.UPGRADE or not source[i].has_meta("reinforced")):
			candidates.append(i)
	var picked: Array[int] = []
	for step in mini(3, candidates.size()):
		var slot := rng.randi_range(0, candidates.size() - 1)
		picked.append(candidates[slot])
		candidates.remove_at(slot)

	if not picked.is_empty() and (kind != Kind.REMOVE or source.size() > 1):
		_action(_loadout_caption(kind), _open_card_choice.bind(kind, picked))
	elif kind == Kind.REMOVE:
		_line("卡组至少需要保留一张牌。")
	_action("跳过", _finish.bind("你们收拾行装，继续前进。"))


func _loadout_caption(kind: int) -> String:
	match kind:
		Kind.REMOVE:
			return "选择要丢弃的牌"
		Kind.UPGRADE:
			return "选择要强化的牌（附加 1 护甲）"
		Kind.SUPPLY:
			return "翻找补给"
	return "选择一张牌"


func _choice_title(kind: int) -> String:
	match kind:
		Kind.REMOVE:
			return "选择要丢弃的牌"
		Kind.UPGRADE:
			return "选择要强化的牌"
		Kind.SUPPLY:
			return "选择一张补给牌"
	return "选择一张牌"


## 先打开卡牌弹窗；玩家在弹窗里看清说明后再决定是否领取/强化/丢弃。
func _open_card_choice(kind: int, indices: Array[int]) -> void:
	if _choice_open:
		return
	var source: Array[CardData] = player.deck.reward_pool if kind == Kind.SUPPLY else player.deck.cards
	var cards: Array[CardData] = []
	for index in indices:
		if index >= 0 and index < source.size() and source[index] != null:
			cards.append(source[index])
	var popup = CARD_CHOICE.instantiate()
	var tree := get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(popup)
	_choice_open = true
	popup.canceled.connect(func() -> void: _choice_open = false)
	popup.present(cards, _choice_title(kind), kind == Kind.SUPPLY)
	popup.chosen.connect(_on_card_chosen.bind(kind, indices))


func _on_card_chosen(card: CardData, kind: int, indices: Array[int]) -> void:
	_choice_open = false
	var source: Array[CardData] = player.deck.reward_pool if kind == Kind.SUPPLY else player.deck.cards
	var index := -1
	for candidate in indices:
		if candidate >= 0 and candidate < source.size() and source[candidate] == card:
			index = candidate
			break
	if index < 0:
		return
	_apply_card_choice(kind, index)


func _apply_card_choice(kind: int, index: int) -> void:
	var deck := player.deck
	var name_text: String
	if kind == Kind.SUPPLY:
		name_text = deck.reward_pool[index].display_name
		player.add_card(deck.reward_pool[index])
	else:
		name_text = deck.cards[index].display_name
		if kind == Kind.REMOVE:
			deck.cards.remove_at(index)
		else:
			var card := deck.cards[index].duplicate() as CardData
			var armor := ArmorEffect.new()
			armor.amount = 1
			card.effects = card.effects.duplicate()
			card.effects.append(armor)
			card.set_meta("reinforced", true)
			card.display_name += "＋"
			card.description += " 额外获得 1 点护甲。"
			deck.cards[index] = card
	_finish("已%s「%s」。" % [["移除", "强化", "", "", "领取"][kind], name_text])

func _thorns() -> void:
	var lost := player.lose_health(mini(1, player.health - 1))
	_finish("穿过荆棘，失去 %d 生命。" % lost)

func _airdrop() -> void:
	if _choice_open:
		return
	# 保留 25% 的坏结果：箱子里直接是污染结晶。
	if rng.randf() < 0.25:
		_open_airdrop_choice([BAD_DROP], "空投箱：污染结晶")
		return
	var pool: Array[CardData] = []
	for card in player.deck.reward_pool:
		if card != null and card.level == 2 and not pool.has(card):
			pool.append(card)
	if pool.is_empty():
		_finish("空投箱里没有可用的 2 级牌。")
		return
	var cards: Array[CardData] = []
	while cards.size() < mini(3, pool.size()):
		var index := rng.randi_range(0, pool.size() - 1)
		cards.append(pool[index])
		pool.remove_at(index)
	_open_airdrop_choice(cards, "空投箱：选择一张 2 级牌")


## 空投箱不提供返回：点击卡牌直接领取。坏牌也走同一个不可取消的选择框。
func _open_airdrop_choice(cards: Array[CardData], title: String) -> void:
	var popup := CARD_CHOICE.instantiate()
	var tree := get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(popup)
	_choice_open = true
	popup.canceled.connect(func() -> void: _choice_open = false)
	popup.chosen.connect(func(card: CardData) -> void:
		_choice_open = false
		player.add_card(card)
		_finish("你们从空投箱里找到了「%s」，加入牌组。" % card.display_name))
	popup.present(cards, title, false, false)


func _blood() -> void:
	var loss := player.lose_health(2) if rng.randf() < 0.5 else 0
	player.add_gold(12)
	_finish("%s\n获得 12 活性晶珀，失去 %d 生命。" % [entry.branch.get_slice("拒绝：", 0).trim_prefix("同意："), loss])

func _finish(message: String) -> void:
	resolved = true
	_clear()
	_line(message)
	_action("返回地图", func(): closed.emit())

func _line(message: String) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = message
	add_child(label)

func _action(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	var final_action := resolved
	button.pressed.connect(func():
		if button.get_parent() == self and resolved == final_action and not button.disabled:
			callback.call())
	add_child(button)
	return button

func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
