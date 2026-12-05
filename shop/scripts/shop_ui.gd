extends Control

const Sfx := preload("res://components/ui_sfx.gd")

## 商店界面。玩家进入商店时由地图视图调用 [method present]；货架从本局奖励卡池
## 与全局收藏品池抽取，所有价格和数量读取 [ShopConfig]。

signal shop_changed
signal closed
signal farewell(line: String)

const GREETINGS := ["【难以辨识的嘟囔声】", "我们……友善……互助【古怪的咕哝】"]
const BROWSING := ["商品……我们……寻找【渴望的咕哝】", "晶珀……我们……需要【诱惑的咕哝】"]
const PURCHASED := ["交换……我们……公平【赞许的咕哝】", "商品……帮助……【赞许的咕哝】", "你会……需要……我们【诱惑的咕哝】"]
const EMPTY_FAREWELL := ["……为何……商品……需要【不解的咕哝】", "我们……继续……搜寻【失落的咕哝】"]
const BUYER_FAREWELL := ["你会……感激……【赞许的咕哝】", "我们……再见【难以辨识的嘟囔声】"]

const ProductButton := preload("res://shop/scripts/product_button.gd")
const CARD_VIEW := preload("res://cards/templates/sprite_tscn/default_card.tscn")
const SHOP_CONFIG := preload("res://shop/res/shop_config.tres")
const DETAIL := preload("res://ui/rewards/acquisition_detail.gd")

@export var config: ShopConfig = SHOP_CONFIG

@onready var _gold_label: Label = %GoldLabel
@onready var _refresh_button: Button = %RefreshButton
@onready var _status_label: Label = %Status
@onready var _cards_row: HBoxContainer = %CardsRow
@onready var _collectibles_row: HBoxContainer = %CollectiblesRow
@onready var _heal_button: Button = %HealButton
@onready var _destroy_button: Button = %DestroyButton
@onready var _leave_button: Button = %LeaveButton

var player: RunPlayerState
var collection_pool: CollectionPool

var _shop_state: Dictionary
var _rng := RandomNumberGenerator.new()
var _card_stock: Array[CardData] = []
var _collectible_stock: Array[Collectible] = []
## 货架上每件收藏品本局的使用档位（一次性藏品才有差别）。
var _collectible_levels := {}
var _sold_cards := {}
var _sold_collectibles := {}
var _refreshed := false
var _healed := false
var _destroyed := false


func _ready() -> void:
	_refresh_button.pressed.connect(_on_refresh)
	_heal_button.pressed.connect(_on_heal)
	_destroy_button.pressed.connect(_on_destroy)
	_leave_button.pressed.connect(_leave)
	_update_ui()


## 绑定本局玩家与全局收藏品池，然后刷新货架。
func present(state: RunPlayerState, pool: CollectionPool, shop_state: Dictionary = {}, resume := false) -> void:
	_shop_state = shop_state
	player = state
	collection_pool = pool
	if config == null:
		config = SHOP_CONFIG
	_rng.randomize()
	_refreshed = false
	_healed = _shop_state.get("healed", false)
	_destroyed = _shop_state.get("destroyed", false)
	_sold_cards.clear()
	_sold_collectibles.clear()
	if not resume:
		_shop_state.erase("visit")
	var visit: Dictionary = _shop_state.get("visit", {})
	_refreshed = visit.get("refreshed", false)
	for key in visit.get("sold_cards", []):
		_sold_cards[String(key)] = true
	for path in visit.get("sold_items", []):
		_sold_collectibles[load(path)] = true
	if _shop_state.has("cards"):
		_card_stock.clear()
		_collectible_stock.clear()
		for entry in visit.get("cards", _shop_state.cards):
			var card := _load_card_state(entry)
			if card != null:
				_card_stock.append(card)
		_collectible_levels.clear()
		for entry in visit.get("items", _shop_state.collectibles):
			var loaded := _load_item_entry(entry)
			if loaded.is_empty():
				continue
			var stock_item: Collectible = loaded.item
			_collectible_stock.append(stock_item)
			_collectible_levels[stock_item] = int(loaded.level)
	else:
		_roll_stock()
		_shop_state.cards = _card_stock.map(_card_state)
		_shop_state.collectibles = _collectible_stock.map(_item_state)
	_rebuild_stock_ui()
	_update_ui()
	_status("血腥味……我们……提供……帮助【渴望的咕哝】" if player.health * 3 <= player.max_health else GREETINGS.pick_random())


func _roll_stock() -> void:
	_card_stock.clear()
	_collectible_stock.clear()
	if player == null or config == null:
		return

	var sold_origins := _sold_origins()
	var card_candidates: Array[CardData] = []
	for card in player.deck.reward_pool:
		if card != null and not sold_origins.has(card.origin_path()) and not card_candidates.has(card):
			card_candidates.append(card)
	_card_stock = _pick_cards(card_candidates, config.card_slots)

	var collectible_candidates: Array[Collectible] = []
	if collection_pool != null and collection_pool.backpack != null:
		for item in collection_pool.available():
			if item != null and not _sold_collectibles.has(item) and not collectible_candidates.has(item):
				collectible_candidates.append(item)
	_collectible_stock = _pick_collectibles(collectible_candidates, config.collectible_slots)
	_collectible_levels.clear()
	for item in _collectible_stock:
		_collectible_levels[item] = collection_pool.roll_use_level(item, _rng)


## 抽 [param count] 个货位，每个货位独立按 55/35/10 定档。
func _pick_cards(source: Array[CardData], count: int) -> Array[CardData]:
	var pool := source.duplicate()
	var result: Array[CardData] = []
	while result.size() < count and not pool.is_empty():
		var index := _rng.randi_range(0, pool.size() - 1)
		result.append(LevelTuning.roll_card(pool[index], _rng))
		pool.remove_at(index)
	return result


## 已售出记录里出现过的卡牌来源路径；刷新货架时整张牌都不再上架。
func _sold_origins() -> Dictionary:
	var origins := {}
	for key in _sold_cards:
		origins[String(key).get_slice("|", 0)] = true
	return origins


## 货架卡与「已售出」记录的存档键：来源路径 + 等级。
static func _card_key(card: CardData) -> String:
	return "%s|%d" % [card.origin_path(), card.slot_level()]


## 货架卡的存档结构。
static func _card_state(card: CardData) -> Dictionary:
	return card.to_storage_dict()


## 从存档结构或旧版路径还原一张货架卡。
static func _load_card_state(entry: Variant) -> CardData:
	if entry is Dictionary:
		return CardData.from_storage_dict(entry)
	if entry is String:
		var loaded := load(entry) as CardData
		if loaded != null:
			return loaded.duplicate_slot(1)
	return null


## 按档位换算的售价。
func _card_price(card: CardData) -> int:
	return LevelTuning.shared().scaled_price(config.card_price, card.slot_level())


## 抽 [param count] 件收藏品，每件按等级权重（55/35/10）独立抽选。
func _pick_collectibles(source: Array[Collectible], count: int) -> Array[Collectible]:
	var pool := source.duplicate()
	var result: Array[Collectible] = []
	while result.size() < count and not pool.is_empty():
		var picked := CollectionPool.pick_weighted(pool, _rng)
		if picked == null:
			break
		result.append(picked)
		pool.erase(picked)
	return result


func _rebuild_stock_ui() -> void:
	_clear_row(_cards_row)
	_clear_row(_collectibles_row)
	for card in _card_stock:
		_cards_row.add_child(_make_card_slot(card))
	if _card_stock.is_empty():
		_cards_row.add_child(_empty_label("本局奖励卡池为空"))
	for item in _collectible_stock:
		_collectibles_row.add_child(_make_collectible_slot(item))
	if _collectible_stock.is_empty():
		_collectibles_row.add_child(_empty_label("暂无可售收藏品"))


func _clear_row(row: HBoxContainer) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()


func _empty_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(200, 48)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", ArtPalette.color(28))
	return label


func _make_card_slot(card: CardData) -> VBoxContainer:
	var view := CARD_VIEW.instantiate() as CardView
	view.show_card(card)
	_ignore_mouse(view)
	var price := _card_price(card)
	var buy := ProductButton.new()
	buy.setup(view, 1.0, card.face_name())
	Sfx.tag(buy, Sfx.CARD)
	if _sold_cards.has(_card_key(card)):
		buy.mark_unavailable("已售出")
	buy.pressed.connect(_browse.bind(card, _buy_card.bind(card, buy), price))
	return _priced_slot(buy, price)


func _make_collectible_slot(item: Collectible) -> VBoxContainer:
	var visual: Control
	if item.card_scene != null:
		var instance := item.card_scene.instantiate()
		if instance is Control:
			visual = instance
			if visual is CollectibleCard:
				visual.item = item
		else:
			instance.free()
	if visual == null:
		visual = _empty_label(item.display_name)
	_ignore_mouse(visual)
	var buy := ProductButton.new()
	var item_level := _item_level(item)
	buy.setup(visual, 0.75, item.display_name + CardText.level_suffix(item_level))
	if collection_pool.backpack.items.has(item):
		buy.mark_unavailable("已拥有")
	buy.pressed.connect(_browse.bind(item, _buy_collectible.bind(item, buy),
		config.collectible_price, item_level))
	return _priced_slot(buy, config.collectible_price)


func _leave() -> void:
	var bought := not _sold_cards.is_empty() or not _sold_collectibles.is_empty()
	farewell.emit(BUYER_FAREWELL.pick_random() if bought else EMPTY_FAREWELL.pick_random())
	closed.emit()


func _browse(entry: Resource, confirm: Callable, price: int, level := -1) -> void:
	var prompt := "%s\n是否消耗 %d %s购买？" % [BROWSING.pick_random(), price, _currency()]
	DETAIL.present(self, entry, confirm, price, "", level, prompt)


func _priced_slot(buy: Button, price: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 200
	box.add_theme_constant_override("separation", 8)
	box.add_child(buy)
	var label := Label.new()
	label.text = str(price)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	return box


func _buy_card(card: CardData, button: ProductButton) -> void:
	var price := _card_price(card)
	if button.disabled or not _spend(price):
		return
	if player.add_card(card):
		_sold_cards[_card_key(card)] = true
		button.mark_unavailable("已售出")
		_status("%s\n已获得「%s」。" % [PURCHASED.pick_random(), card.face_name()])
	else:
		player.add_gold(price)
		_status("无法加入卡组。")


func _buy_collectible(item: Collectible, button: ProductButton) -> void:
	if button.disabled or not _spend(config.collectible_price):
		return
	if collection_pool != null and collection_pool.backpack != null \
			and collection_pool.claim(item, null, _item_level(item)):
		_sold_collectibles[item] = true
		button.mark_unavailable("已售出")
		_status("%s\n已获得「%s」，可以在藏品栏使用。" % [PURCHASED.pick_random(), collection_pool.backpack.label_of(item)])
	else:
		player.add_gold(config.collectible_price)
		_status("无法获得该收藏品。")


func _on_refresh() -> void:
	if _refreshed or player == null:
		return
	if not _spend(config.refresh_price):
		return
	_refreshed = true
	_roll_stock()
	_rebuild_stock_ui()
	_update_ui()
	_status("货架已刷新。")


func _on_heal() -> void:
	if _healed or player == null:
		return
	if player.health >= player.max_health:
		_status("生命已满，不需要恢复。")
		return
	var price := config.price_at(config.heal_prices, player.shop_heal_tier)
	if not _spend(price):
		return
	var healed := player.heal(config.heal_amount)
	_shop_state.healed = true
	_healed = true
	player.shop_heal_tier = mini(player.shop_heal_tier + 1, config.max_price_tier() - 1)
	_update_ui()
	_status("恢复了 %d 点生命。" % healed)


func _on_destroy() -> void:
	if _destroyed or player == null:
		return
	if player.deck.cards.size() <= 1:
		_status("卡组至少需要保留一张牌。")
		return
	var price := config.price_at(config.destroy_prices, player.shop_destroy_tier)
	if player.gold < price:
		_status("活性晶珀不足。")
		return
	_open_destroy_picker(price)


func _open_destroy_picker(price: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	layer.add_to_group("shop_destroy_popup")

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.07843137, 0.09019608, 0.12156863, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1000, 720)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title := Label.new()
	title.text = "销毁一张牌 · %d %s" % [price, _currency()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)

	var hint := Label.new()
	hint.text = "选择一张牌销毁；取消不会扣除活性晶珀。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override(&"font_color", ArtPalette.color(43))
	box.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(920, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	for index in player.deck.cards.size():
		var card := player.deck.cards[index]
		var slot := ProductButton.new()
		var view := CARD_VIEW.instantiate() as CardView
		view.show_card(card)
		_ignore_mouse(view)
		slot.setup(view, 0.9, card.face_name())
		Sfx.tag(slot, Sfx.CARD)
		slot.add_to_group("shop_destroy_card")
		slot.pressed.connect(_choose_destroy.bind(index, price, layer))
		var cell := CenterContainer.new()
		cell.custom_minimum_size = Vector2(170, 230)
		cell.add_child(slot)
		grid.add_child(cell)

	var cancel := Button.new()
	cancel.custom_minimum_size = Vector2(160, 44)
	cancel.text = "取消"
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(layer.queue_free)
	box.add_child(cancel)


func _choose_destroy(index: int, price: int, layer: CanvasLayer) -> void:
	layer.queue_free()
	if player == null or index < 0 or index >= player.deck.cards.size():
		return
	if not _spend(price):
		return
	player.deck.cards.remove_at(index)
	_shop_state.destroyed = true
	_destroyed = true
	player.shop_destroy_tier = mini(player.shop_destroy_tier + 1, config.max_price_tier() - 1)
	_update_ui()
	_status("已销毁一张牌。")


func _spend(price: int) -> bool:
	if player == null or not player.spend_gold(price):
		_status("活性晶珀不足。")
		return false
	_update_ui()
	return true


func _update_ui() -> void:
	if player == null or config == null:
		return
	_gold_label.text = "%s：%d" % [_currency(), player.gold]

	if _refreshed:
		_refresh_button.text = "已刷新"
		_refresh_button.disabled = true
	else:
		_refresh_button.text = "刷新货架 · %d %s" % [config.refresh_price, _currency()]
		_refresh_button.disabled = false

	if _healed:
		_heal_button.text = "本店已使用"
		_heal_button.disabled = true
	elif player.health >= player.max_health:
		_heal_button.text = "生命已满"
		_heal_button.disabled = true
	else:
		var heal_price := config.price_at(config.heal_prices, player.shop_heal_tier)
		_heal_button.text = "恢复 %d 生命 · %d %s" % [config.heal_amount, heal_price, _currency()]
		_heal_button.disabled = false

	if _destroyed:
		_destroy_button.text = "本店已使用"
		_destroy_button.disabled = true
	elif player.deck.cards.size() <= 1:
		_destroy_button.text = "至少保留一张牌"
		_destroy_button.disabled = true
	else:
		var destroy_price := config.price_at(config.destroy_prices, player.shop_destroy_tier)
		_destroy_button.text = "销毁一张牌 · %d %s" % [destroy_price, _currency()]
		_destroy_button.disabled = false


## 收藏品的存档结构：来源路径 + 本局档位。
func _item_state(item: Collectible) -> Dictionary:
	return {"path": item.resource_path, "level": _item_level(item)}


func _item_level(item: Collectible) -> int:
	if item == null:
		return 1
	return int(_collectible_levels.get(item, item.level))


## 从存档结构（或旧版的纯路径）还原一件货架收藏品。
static func _load_item_entry(entry: Variant) -> Dictionary:
	var item: Collectible = null
	if entry is Dictionary:
		item = load(String(entry.get("path", ""))) as Collectible
		if item == null:
			return {}
		return {"item": item, "level": clampi(int(entry.get("level", item.level)), 1, maxi(item.use_levels, 1))}
	item = load(String(entry)) as Collectible
	if item == null:
		return {}
	return {"item": item, "level": item.level}


func _status(text: String) -> void:
	_shop_state.visit = {
		"cards": _card_stock.map(_card_state),
		"items": _collectible_stock.map(_item_state),
		"sold_cards": _sold_cards.keys(),
		"sold_items": _sold_collectibles.keys().map(func(item: Collectible): return item.resource_path),
		"refreshed": _refreshed,
	}
	shop_changed.emit()
	_status_label.text = text
	if player != null and config != null:
		_gold_label.text = "%s：%d" % [_currency(), player.gold]


func _currency() -> String:
	return GameText.shared().currency_name


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
