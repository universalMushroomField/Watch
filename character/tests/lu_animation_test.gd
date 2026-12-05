extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var fight := (load("res://fight/templates/base_fight.tscn") as PackedScene).instantiate() as BaseFight
	root.add_child(fight)
	await process_frame
	var player := fight.player_character
	_check(player.sprite.sprite_frames.resource_path == "res://public/sprites/player/sp_lu.tres", "使用陆的精灵帧")
	_check(player.sprite.animation == &"idle" and player.sprite.is_playing(), "初始播放待机")
	var attack := _give_card(fight.card_manager, "res://cards/templates/character_a/card_tres/attack.tres")
	_check(fight.play_card(attack, fight.enemies[0], 0), "攻击牌成功打出")
	_check(player.sprite.animation == &"attack", "攻击牌播放开火")
	player.sprite.frame = 5
	player.play_card_animation(attack.card)
	_check(player.sprite.frame == 0, "连续出牌重新播放动作")
	await create_timer(1.4).timeout
	_check(player.sprite.animation == &"idle", "开火结束返回待机")
	var defense := _give_card(fight.card_manager, "res://cards/templates/character_a/card_tres/defense.tres")
	_check(fight.play_card(defense, null, 0), "防御牌成功打出")
	_check(player.sprite.animation == &"skill", "防御牌播放技能")
	player.armor = 0
	player.persistent_armor = 0
	player.apply_resolved_damage(1)
	_check(player.sprite.animation == &"hurt", "受伤打断技能并播放受击")
	await create_timer(0.9).timeout
	_check(player.sprite.animation == &"idle", "受击结束返回待机")
	fight.queue_free()
	await process_frame
	print("LU ANIMATION TEST ", "PASSED" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

func _give_card(manager: CardManager, path: String) -> CardInstance:
	var instance := CardInstance.new()
	instance.card = load(path) as CardData
	manager.add_child(instance)
	manager.hand.append(instance)
	return instance

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
