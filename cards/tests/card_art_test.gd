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
	var rare := load("res://cards/templates/character_a/card_tres/A1.tres") as CardData
	card.show_card(rare)
	_check(card.get_node("Artwork/CardFrame").texture == load("res://cards/art/frame_uncommon.png"), "2 级卡使用 uncommon 卡框")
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
