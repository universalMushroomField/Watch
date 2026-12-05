extends SceneTree

const Sfx := preload("res://components/ui_sfx.gd")

## 商店冒烟测试：货架数量、购买、刷新、恢复/销毁、价格档位与存档字段。

const SHOP := preload("res://ui/gui_map/content/shop.tscn")
const DECK := preload("res://cards/templates/character_a/deck.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := RunPlayerState.new(30, 500, DECK)
	var bag := RunBackpack.new()
	bag.gold = player.gold
	player.backpack = bag
	var pool := CollectionPool.new()
	pool.backpack = bag

	var shop = SHOP.instantiate()
	root.add_child(shop)
	await process_frame
	var node := MapNode.new()
	shop.present(player, pool, node.shop_state)
	var first_cards: Array = shop._card_stock.duplicate()
	var first_items: Array = shop._collectible_stock.duplicate()
	await process_frame

	var cards_row: HBoxContainer = shop.get_node("%CardsRow")
	var collectibles_row: HBoxContainer = shop.get_node("%CollectiblesRow")
	_check(cards_row.get_child_count() == 3, "商店展示三张卡牌")
	_check(collectibles_row.get_child_count() == 2, "商店展示两个收藏品")
	var item_product = collectibles_row.get_child(0).get_child(0)
	var item_card = item_product.find_child("CollectibleCard", true, false)
	_check(item_card != null and item_card.size.x <= item_product.face.size.x + 0.5,
		"收藏品图标不超出商品按钮")
	if item_card != null and item_card.picture != null and item_card.picture.texture != null:
		var icon_width: float = item_card.picture.texture.get_width() * absf(item_card.picture.scale.x)
		_check(icon_width <= item_product.face.size.x + 0.5,
			"收藏品图标与商品按钮同宽（图标 %.1f / 按钮 %.1f）"
			% [icon_width, item_product.face.size.x])
	for row in [cards_row, collectibles_row]:
		var product = row.get_child(0).get_child(0)
		var move := InputEventMouseMotion.new()
		move.position = product.get_global_rect().get_center()
		root.push_input(move, true)
		await create_timer(0.22).timeout
		_check(product.glow.modulate.a > 0.95 and product.face.position.y < -4.9, "商品悬停高亮并上移")
		move.position = Vector2.ZERO
		root.push_input(move, true)
		await create_timer(0.22).timeout
		_check(product.glow.modulate.a < 0.05 and absf(product.face.position.y) < 0.1, "移出后商品复位")
	var refresh: Button = shop.get_node("%RefreshButton")
	_check(not refresh.disabled, "刷新按钮初始可用")

	var gold_before := player.gold
	refresh.pressed.emit()
	await process_frame
	_check(player.gold == gold_before - 12, "刷新扣除活性晶珀")
	_check(refresh.disabled, "刷新只能用一次")

	cards_row = shop.get_node("%CardsRow")
	var deck_size := player.get_deck_size()
	var card_buy := cards_row.get_child(0).get_child(0) as Button
	var card_price: int = shop._card_price(shop._card_stock[0])
	_check(cards_row.get_child(0).get_child(1).text == str(card_price), "卡牌下方只显示档位价格")
	_check(card_price >= 40, "卡牌售价不低于 1 级价（实际 %d）" % card_price)
	gold_before = player.gold
	card_buy.pressed.emit()
	get_first_node_in_group("acquisition_details").find_child("Cancel", true, false).pressed.emit()
	await process_frame
	_check(player.gold == gold_before and player.get_deck_size() == deck_size and not card_buy.disabled, "返回不消耗货物和晶珀")
	card_buy.pressed.emit()
	_check(player.gold == gold_before, "查看详情不扣费")
	get_first_node_in_group("acquisition_details").find_child("Confirm", true, false).pressed.emit()
	await process_frame
	_check(player.get_deck_size() == deck_size + 1, "购买卡牌加入卡组")
	_check(player.gold == gold_before - card_price, "购买卡牌按档位扣费")
	_check(card_buy.disabled, "已售出的卡牌不可重复购买")

	collectibles_row = shop.get_node("%CollectiblesRow")
	var items_before := bag.items.size()
	var item_buy := collectibles_row.get_child(0).get_child(0) as Button
	_check(collectibles_row.get_child(0).get_child(1).text == "50", "收藏品下方只显示价格")
	gold_before = player.gold
	item_buy.pressed.emit()
	_check(player.gold == gold_before, "查看详情不扣费")
	get_first_node_in_group("acquisition_details").find_child("Confirm", true, false).pressed.emit()
	await process_frame
	_check(bag.items.size() == items_before + 1, "购买收藏品进入背包")
	_check(player.gold == gold_before - 50, "购买收藏品扣费")

	player.health = 10
	gold_before = player.gold
	var heal: Button = shop.get_node("%HealButton")
	heal.pressed.emit()
	await process_frame
	_check(player.health == 30, "恢复服务回复生命")
	_check(player.gold == gold_before - 25, "恢复服务扣费")
	_check(player.shop_heal_tier == 1, "恢复服务涨到下一档")
	_check(heal.disabled, "恢复服务每店限一次")

	var deck_before := player.get_deck_size()
	gold_before = player.gold
	var destroy: Button = shop.get_node("%DestroyButton")
	destroy.pressed.emit()
	await process_frame
	var popup = get_first_node_in_group("shop_destroy_popup")
	_check(popup != null, "销毁牌打开选牌弹窗")
	var destroy_choices := get_nodes_in_group("shop_destroy_card")
	_check(destroy_choices.size() == deck_before, "选牌弹窗展示全部手牌")
	if not destroy_choices.is_empty():
		_check(StringName(destroy_choices[0].get_meta(Sfx.META, &"")) == Sfx.CARD,
			"销毁选牌按钮标记卡牌音效")
	if not destroy_choices.is_empty():
		var slot = destroy_choices[0]
		var move := InputEventMouseMotion.new()
		move.position = slot.get_global_rect().get_center()
		root.push_input(move, true)
		await create_timer(0.22).timeout
		_check(slot.face.position.y < -4.9 and slot.glow.modulate.a > 0.95, "销毁选牌悬停上移并发光")
		move.position = Vector2.ZERO
		root.push_input(move, true)
		await create_timer(0.22).timeout
		_check(absf(slot.face.position.y) < 0.1 and slot.glow.modulate.a < 0.05, "销毁选牌移出后复位")
		slot.pressed.emit()
		await process_frame
	_check(player.get_deck_size() == deck_before - 1, "销毁后卡组少一张")
	_check(player.gold == gold_before - 20, "销毁扣费")
	_check(player.shop_destroy_tier == 1, "销毁服务涨到下一档")
	_check(not is_instance_valid(popup), "销毁后弹窗关闭")

	player.health = 10
	var restored_node := MapNode.from_dict(node.to_dict())
	shop.present(player, pool, restored_node.shop_state)
	_check(_stock_keys(shop._card_stock) == _stock_keys(first_cards), "重访恢复初次货单（卡）")
	_check(_item_keys(shop._collectible_stock) == _item_keys(first_items), "重访恢复初次货单（收藏品）")
	_check(not cards_row.get_child(0).get_child(0).disabled, "卡牌已补货")
	_check(heal.disabled and destroy.disabled, "重访保留已用服务")
	var next_shop = SHOP.instantiate()
	root.add_child(next_shop)
	await process_frame
	next_shop.present(player, pool)
	await process_frame
	_check((next_shop.get_node("%HealButton") as Button).text.contains("40"), "下次恢复使用第二档价格")
	_check((next_shop.get_node("%DestroyButton") as Button).text.contains("35"), "下次销毁使用第二档价格")

	var restored := RunPlayerState.from_dict(player.to_dict())
	_check(restored.shop_heal_tier == 1 and restored.shop_destroy_tier == 1, "价格档位写入存档")

	shop.queue_free()
	next_shop.queue_free()
	await process_frame
	pool.free()
	bag.free()
	_finish()


func _stock_keys(cards: Array) -> Array:
	var keys := []
	for card in cards:
		keys.append("%s|%d" % [card.origin_path(), card.slot_level()])
	return keys


func _item_keys(items: Array) -> Array:
	var keys := []
	for item in items:
		keys.append(item.display_name)
	return keys


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("SHOP TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
