extends SceneTree

const Sfx := preload("res://components/ui_sfx.gd")

## UI 音效测试：普通按钮播 btn_select，卡牌选择按钮播 card_select，
## 标记 none 的按钮静音；按钮重入树不会重复播放。

const AUDIO := preload("res://components/audio_manager.gd")
const POPUP := preload("res://ui/rewards/card_choice_popup.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var audio = root.get_node_or_null("AudioManager")
	var own_audio := false
	if audio == null:
		audio = AUDIO.new()
		audio.name = "AudioManager"
		root.add_child(audio)
		own_audio = true
		await process_frame
	var played: Array[AudioStream] = []
	audio.sfx_played.connect(func(sound: AudioStream) -> void: played.append(sound))

	var button := Button.new()
	root.add_child(button)
	button.pressed.emit()
	_check(played.size() == 1 and played[0] == AUDIO.UI_BUTTON_SFX, "普通按钮播放按钮音效")
	var sfx_players: Array[Node] = []
	for child in audio.get_children():
		if child is AudioStreamPlayer:
			sfx_players.append(child)
	_check(not sfx_players.is_empty() and (sfx_players[-1] as AudioStreamPlayer).bus == &"SFX",
		"UI 音效走 SFX 总线")

	var card := Button.new()
	Sfx.tag(card, Sfx.CARD)
	root.add_child(card)
	card.pressed.emit()
	_check(played.size() == 2 and played[1] == AUDIO.UI_CARD_SFX, "卡牌选择按钮播放卡牌音效")

	var silent := Button.new()
	Sfx.tag(silent, Sfx.NONE)
	root.add_child(silent)
	silent.pressed.emit()
	_check(played.size() == 2, "none 标记的按钮不播放")

	var late := Button.new()
	root.add_child(late)
	Sfx.tag(late, Sfx.CARD)
	late.pressed.emit()
	_check(played.size() == 3 and played[2] == AUDIO.UI_CARD_SFX, "入树后再打标记仍然生效")

	root.remove_child(late)
	root.add_child(late)
	late.pressed.emit()
	_check(played.size() == 4 and played[3] == AUDIO.UI_CARD_SFX, "按钮重入树不会重复播放")

	audio.play_ui(Sfx.NONE)
	_check(played.size() == 4, "play_ui 的 none 不播放")

	var popup = POPUP.instantiate()
	root.add_child(popup)
	var cards: Array[CardData] = [_card("破阵", "造成 5 点伤害。")]
	popup.present(cards, "选择一张牌", false)
	await process_frame
	var choice := popup.get_node("%Cards").get_child(0) as Button
	_check(choice != null and StringName(choice.get_meta(Sfx.META, &"")) == Sfx.CARD,
		"三选一卡牌按钮标记为卡牌音效")
	choice.pressed.emit()
	_check(played.size() == 5 and played[4] == AUDIO.UI_CARD_SFX, "三选一按下播放卡牌音效")
	choice.mouse_entered.emit()
	_check(played.size() == 6 and played[5] == AUDIO.UI_CARD_SFX,
		"鼠标进入三选一卡牌按钮播放卡牌音效")

	var card_view = load("res://cards/templates/sprite_tscn/default_card.tscn").instantiate()
	root.add_child(card_view)
	await process_frame
	card_view.mouse_entered.emit()
	_check(played.size() == 7 and played[6] == AUDIO.UI_CARD_SFX,
		"鼠标进入独立卡面播放卡牌音效")

	var reward = load("res://ui/rewards/reward_button.tscn").instantiate()
	root.add_child(reward)
	await process_frame
	reward.configure("卡牌", "测试", null, func() -> void: pass, cards[0])
	reward.mouse_entered.emit()
	_check(played.size() == 8 and played[7] == AUDIO.UI_CARD_SFX,
		"鼠标进入奖励卡播放卡牌音效")

	var hover_button := Button.new()
	root.add_child(hover_button)
	hover_button.mouse_entered.emit()
	_check(played.size() == 9 and played[8] == AUDIO.UI_BUTTON_HOVER_SFX,
		"鼠标进入普通按钮播放 btn_into")

	for node in [button, card, silent, late, card_view, reward, hover_button]:
		node.queue_free()
	await process_frame
	if own_audio:
		audio.queue_free()
		await process_frame
	_finish()


func _card(card_name: String, note: String) -> CardData:
	var card := CardData.new()
	card.display_name = card_name
	card.display_note = note
	return card


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("UI SFX TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
