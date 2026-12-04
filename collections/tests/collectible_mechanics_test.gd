extends SceneTree

## 收藏品机制回归：数据完整、战斗数值、卡牌标记与地图限定。
var _failures: Array[String] = []


func _init() -> void:
	_test_catalog()
	_test_bonuses()
	_test_card_marks()
	_test_battle_stats()
	_test_card_manager()
	_test_confusion()
	_test_one_shot_and_map_filter()
	if _failures.is_empty():
		print("COLLECTIBLE MECHANICS TEST PASSED")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: ", failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _test_catalog() -> void:
	var names := [
		"shrapnel_shell", "guerrilla_helmet", "crystal_limb", "bloodstained_scroll",
		"supply_list", "swarm_survey", "rusty_blade", "acute_suppressant",
		"calcified_mycelium", "eye_of_ignorance", "surging_amber", "watchers_torn_banner",
		"useless_key", "bio_saw",
	]
	for name in names:
		var path := "res://collections/data/%s.tres" % name
		_check(ResourceLoader.exists(path), "%s 资源存在" % name)
		var item := load(path) as Collectible
		_check(item != null, "%s 是 Collectible" % name)
		if item != null:
			_check(item.card_scene != null, "%s 配置卡面" % name)
			_check(not item.display_name.is_empty(), "%s 有名称" % name)
	var pool := CollectionPool.new()
	_check(pool.catalog.size() >= 15, "收藏品池包含 14 件提案藏品与旧哨所徽章")
	var eye := load("res://collections/data/eye_of_ignorance.tres") as Collectible
	_check(eye.required_map == 1, "无知之眼限制在喉舌地图")
	_check(eye.effects.size() == 1 and eye.effects[0].repeat_every_rounds == 2, "无知之眼每 2 回合触发")
	_check(eye.effects[0].target_mode == CollectionTrigger.TargetMode.HIGHEST_INTENT, "无知之眼选择最高意图伤害")
	var surge := load("res://collections/data/surging_amber.tres") as Collectible
	_check(surge.required_map == 0 and surge.bonuses[0].battle_power_per_two_battles == 1, "涌动之珀限制与永久成长")
	var banner := load("res://collections/data/watchers_torn_banner.tres") as Collectible
	_check(banner.effects[0].decay_per_trigger == 1, "碎旗每次触发衰减")
	var key := load("res://collections/data/useless_key.tres") as Collectible
	_check(key.one_shot and key.use_action == &"useless_key", "无用密钥为地图一次性藏品")
	var saw := load("res://collections/data/bio_saw.tres") as Collectible
	_check(saw.effects.size() == 1 and saw.effects[0].repeat_every_rounds == 2, "拟生锯盘每两回合耦合")
	var supply := load("res://collections/data/supply_list.tres") as Collectible
	_check(supply.one_shot and supply.use_action == &"supply_list", "补给清单为一次性选择")


func _test_bonuses() -> void:
	var player := RunPlayerState.new()
	player.deck = CardDeck.new()
	var ammo := load("res://collections/data/shrapnel_shell.tres") as Collectible
	ammo.bonuses[0].apply(player)
	_check(player.battle_power == 1, "碎弹壳写入战斗能力")
	var helmet := load("res://collections/data/guerrilla_helmet.tres") as Collectible
	helmet.bonuses[0].apply(player)
	_check(player.logistics_power == 1, "头盔写入后勤能力")
	var limb := load("res://collections/data/crystal_limb.tres") as Collectible
	limb.bonuses[0].apply(player)
	_check(player.armored_damage_bonus == 2, "结晶尖肢写入护盾加伤")


func _test_card_marks() -> void:
	var player := RunPlayerState.new()
	player.deck = CardDeck.new()
	var first := CardData.new()
	first.display_name = "测试一"
	var second := CardData.new()
	second.display_name = "测试二"
	player.deck.cards = [first, second]
	player.mark_attack_cards(1)
	_check(player.deck.cards[0].has_meta(&"attack_mark"), "锈刀具标记第一张牌")
	_check(not first.has_meta(&"attack_mark"), "标记复制卡牌，不污染原资源")
	_check(player.deck.cards[1] == second, "只标记指定数量")


func _test_battle_stats() -> void:
	var source := Character.new()
	source.health = 10
	source.damage_bonus = 2
	source.armored_damage_bonus = 2
	var target := Character.new()
	target.health = 10
	target.armor = 3
	var hit := DamageEffect.new()
	hit.amount = 1
	hit.prepare(null, {&"player": source, &"target": target}).call()
	_check(target.health == 8, "战斗能力 + 尖肢在护盾前结算")
	var armored := Character.new()
	armored.health = 10
	armored.armor_bonus = 1
	var guard := ArmorEffect.new()
	guard.amount = 2
	guard.apply(null, {&"player": armored})
	_check(armored.armor == 3, "后勤能力加到护甲")


func _test_card_manager() -> void:
	var manager := CardManager.new()
	get_root().add_child(manager)
	var player := Character.new()
	player.health = 10
	var assist := CardData.new()
	assist.display_name = "援助测试牌"
	assist.set_meta(&"assist", true)
	var deck := CardDeck.new()
	deck.turn_draw_count = 1
	deck.cards = [assist]
	manager.get_deck(deck, player)
	manager.draw(1)
	manager.play(0)
	_check(player.health == 11, "援助第一次打出提高当前生命与上限")

	var marked := CardData.new()
	marked.display_name = "标记测试牌"
	marked.set_meta(&"attack_mark", true)
	var marked_deck := CardDeck.new()
	marked_deck.turn_draw_count = 1
	marked_deck.cards = [marked]
	manager.get_deck(marked_deck, player)
	manager.draw(1)
	manager.play(0)
	_check(manager.sequence.get_symbols() == [CardSequence.Symbol.RED], "攻标记在打出后压入攻符号")
	manager.queue_free()


func _test_confusion() -> void:
	var enemy := Enemy.new()
	enemy.health = 10
	var strike := EnemyActionState.new()
	var damage := DamageEffect.new()
	damage.amount = 3
	strike.effects.append(damage)
	strike.next_state = 0
	enemy.action_states = [strike]
	enemy.current_state = 0
	enemy.confused = true
	var target := Character.new()
	target.health = 10
	enemy.take_turn(target, CardSequence.new())
	_check(enemy.health == 4, "混乱让攻击双倍打向敌人自己")
	_check(target.health == 10, "混乱攻击不伤害玩家")
	_check(not enemy.confused, "混乱只持续一次行动")

	var guard := Enemy.new()
	guard.health = 10
	var defend := EnemyActionState.new()
	var armor := ArmorEffect.new()
	armor.amount = 3
	defend.effects.append(armor)
	defend.next_state = 0
	guard.action_states = [defend]
	guard.current_state = 0
	guard.confused = true
	var player := Character.new()
	player.health = 10
	guard.take_turn(player, CardSequence.new())
	_check(player.armor == 3, "混乱把敌人防御转给玩家")
	_check(guard.armor == 0, "混乱防御不给敌人自己")


func _test_one_shot_and_map_filter() -> void:
	var bag := RunBackpack.new()
	var pool := CollectionPool.new()
	pool.backpack = bag
	pool.current_map_type = 0
	var available := pool.available()
	var names := available.map(func(item: Collectible) -> String: return item.display_name)
	_check(not names.has("无知之眼"), "百人斩不出现喉舌藏品")
	_check(names.has("涌动之珀"), "百人斩出现涌动之珀")
	pool.current_map_type = 1
	names = pool.available().map(func(item: Collectible) -> String: return item.display_name)
	_check(names.has("无知之眼"), "喉舌出现无知之眼")
	var scroll := load("res://collections/data/bloodstained_scroll.tres") as Collectible
	bag.acquire(scroll)
	bag.mark_used(scroll)
	_check(not pool.available().has(scroll), "一次性藏品使用后退出候选池")
