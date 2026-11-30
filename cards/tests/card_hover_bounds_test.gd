extends SceneTree

## 卡牌悬停上移的可见性测试：卡牌上移 60px，滚动容器必须在顶部留出同样高度的余量，
## 否则第一排卡牌的上移部分会被 ScrollContainer 裁掉（#40）。
## 覆盖角色选择的初始卡组预览、战斗中的手牌与牌堆三处滚动区。

const CARD_SCENE := "res://cards/templates/sprite_tscn/default_card_sprite.tscn"
const UP := "card_animation/card_up_move"
const DOWN := "card_animation/card_down_move"

var _failures := 0
var _lift := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _measure_lift()
	await _check_character_select()
	await _check_fighting()
	_finish()


## 从动画资源本身读出上移距离，避免测试里再抄一份 60。
func _measure_lift() -> void:
	var card := (load(CARD_SCENE) as PackedScene).instantiate() as CardView
	root.add_child(card)
	await process_frame
	var player := card.get_node("AnimationPlayer") as AnimationPlayer
	var animation := player.get_animation(UP)
	for track in range(animation.get_track_count()):
		if animation.track_get_path(track) == NodePath("Artwork:position:y"):
			_lift = animation.bezier_track_get_key_value(track, animation.track_get_key_count(track) - 1)
	_check(_lift < 0.0, "悬停动画向上移动卡面（实际 %.1f）" % _lift)
	card.queue_free()
	await process_frame


func _hover(card: Control, up: bool) -> void:
	var player := card.get_node("AnimationPlayer") as AnimationPlayer
	player.play(UP if up else DOWN)
	player.seek(player.current_animation_length, true)
	await process_frame


## 悬停后卡面必须完整落在最近的裁剪容器内。
func _check_card(tag: String, card: Control) -> void:
	await _hover(card, true)
	var artwork := card.get_node("Artwork") as Control
	var clipper := _clip_ancestor(card)
	_check(clipper != null, "%s 的卡牌位于某个裁剪容器内" % tag)
	if clipper == null:
		return
	var art_rect := artwork.get_global_rect()
	var clip_rect := clipper.get_global_rect()
	_check(art_rect.position.y >= clip_rect.position.y - 0.01,
		"%s 上移后卡面没有被顶部裁掉（卡面 %s，裁剪区 %s）" % [tag, art_rect, clip_rect])
	_check(clip_rect.encloses(art_rect),
		"%s 上移后卡面整体可见（卡面 %s，裁剪区 %s）" % [tag, art_rect, clip_rect])
	await _hover(card, false)
	var rest := artwork.get_global_rect()
	_check(clip_rect.encloses(rest), "%s 复位后卡面整体可见（卡面 %s）" % [tag, rest])


func _clip_ancestor(node: Node) -> Control:
	var current := node.get_parent()
	while current != null:
		var control := current as Control
		if control != null and control.clip_contents:
			return control
		current = current.get_parent()
	return null


func _check_character_select() -> void:
	var view := (load("res://ui/character_select/character_select.tscn") as PackedScene).instantiate() as Control
	root.add_child(view)
	await process_frame
	var roster: Node = view.get_node("%Roster")
	_check(roster.get_child_count() > 0, "角色列表里至少有一个角色")
	if roster.get_child_count() > 0:
		(roster.get_child(0) as Button).pressed.emit()
	await process_frame
	await process_frame
	var cards: Node = view.get_node("%Cards")
	_check(cards.get_child_count() > 0, "初始卡组预览里有卡牌")
	if cards.get_child_count() > 0:
		await _check_card("角色选择首排卡牌", cards.get_child(0) as Control)
	view.queue_free()
	await process_frame


func _check_fighting() -> void:
	var view := (load("res://ui/gui/fighting_gui.tscn") as PackedScene).instantiate() as Control
	root.add_child(view)
	await process_frame
	var card_scene := load(CARD_SCENE) as PackedScene

	var pile: Node = view.get_node("PileView")
	pile.show()
	var grid: Node = view.get_node("%PileGrid")
	for index in range(8):
		var card := card_scene.instantiate() as CardView
		card.show_card(null)
		grid.add_child(card)
	await process_frame
	await process_frame
	_check(grid.get_child_count() == 8, "牌堆里放进了 8 张牌")
	await _check_card("牌堆首排卡牌", grid.get_child(0) as Control)

	var hand: Node = view.get_node("%HandContainer")
	for index in range(3):
		var card := card_scene.instantiate() as CardView
		card.show_card(null)
		hand.add_child(card)
	await process_frame
	await process_frame
	_check(hand.get_child_count() == 3, "手牌里放进了 3 张牌")
	await _check_card("手牌首张卡牌", hand.get_child(0) as Control)

	view.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL: %s" % message)


func _finish() -> void:
	if _failures == 0:
		print("卡牌悬停可见性测试通过（上移 %.1fpx）" % _lift)
		quit(0)
	else:
		printerr("卡牌悬停可见性测试失败：%d 项" % _failures)
		quit(1)
