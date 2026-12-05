extends SceneTree

var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var card := (load("res://cards/templates/sprite_tscn/default_card.tscn") as PackedScene).instantiate()
	root.add_child(card)
	await process_frame
	var attack := load("res://cards/templates/character_a/card_tres/attack.tres") as CardData
	card.show_card(attack)
	_check(card.get_node("Artwork/CardFrame").texture == load("res://cards/art/frame_common.png"), "普通卡使用 common 卡框")
	_check(card.get_node("Artwork/ArtFrame/ArtTexture").texture == load("res://cards/art/ill_attack.png"), "攻卡使用攻插图")
	_check(card.get_node("Artwork/CardGem").texture == load("res://cards/art/gem_attack.png"), "攻卡使用攻宝石")
	# 资源本身永远是 1 级；档位写在卡组副本上，卡框跟着副本的档位走。
	var break_deck := load("res://cards/templates/character_a/card_tres/A1.tres") as CardData
	card.show_card(break_deck)
	_check(card.get_node("Artwork/CardFrame").texture == load("res://cards/art/frame_common.png"), "1 级战术牌使用 common 卡框")
	card.show_card(break_deck.duplicate_slot(2))
	_check(card.get_node("Artwork/CardFrame").texture == load("res://cards/art/frame_uncommon.png"), "2 级卡使用 uncommon 卡框")
	_check(card.get_node("Artwork/CardName").text == "破阵 Lv2", "卡名带档位（%s）" % card.get_node("Artwork/CardName").text)
	card.show_card(break_deck.duplicate_slot(3))
	_check(card.get_node("Artwork/CardFrame").texture == load("res://cards/art/frame_rare.png"), "3 级卡使用 rare 卡框")
	var curse := load("res://map/res/data/events/crystal_residue.tres") as CardData
	card.show_card(curse)
	_check(card.get_node("Artwork/CardFrame").texture == load("res://cards/art/frame_curse.png"), "污染结晶使用 curse 卡框")
	_check(card.get_node("Artwork/ArtFrame/ArtTexture").texture == load("res://cards/art/ill_empty.png"), "污染结晶使用空槽插图")
	card.queue_free()
	if _failures == 0:
		print("CARD ART TEST PASSED")
		quit(0)
	else:
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
