class_name FightingGui
extends Control

## 打出一张牌后发出（在牌已经结算之后），引导关用来逐步推进。
signal card_played(instance: CardInstance)

const CARD_VIEW := preload("res://cards/templates/sprite_tscn/default_card.tscn")
const ICON_PILES := preload("res://public/ui/kit/ic-piles_fix.png")
const ICON_CLOSE := preload("res://public/ui/kit/ic-close_fix.png")
const DESATURATE_SPRITE := preload("res://public/shaders/ui/desaturate_sprite.gdshader")
const DESATURATE_OVERLAY := preload("res://public/shaders/ui/desaturate_overlay.gdshader")

const HAND_CARD_SCALE := 2.0
const CARD_WIDTH := 128.0 * HAND_CARD_SCALE
const CARD_HEIGHT := 192.0 * HAND_CARD_SCALE
const MAX_FAN_WIDTH := 1600.0
const MAX_CARD_STEP := 192.0
const MIN_CARD_STEP := 68.0
const HAND_TWEEN_TIME := 0.22

## 牌堆浏览每行最多五张：五张加间距正好铺满一行，单张大小只随窗口宽度变化。
const PILE_MAX_COLUMNS := 5
const PILE_CARD_SIZE := Vector2(128.0, 192.0)

var card_manager: CardManager
## 引导关的拖放限制：返回 false 时这张牌不能打出；空 [Callable] 表示不限制。
var play_gate: Callable = Callable()
var _fight
var _pending_card: CardInstance
var _pending_target: Enemy
var _selected_start := -1
var _selected_count := 0

var _hand_views := {}
var _hand_tweens := {}
var _max_hand_count := 0
var _hovered_view: CardView
var _drag_origin: Vector2
var _drop_center: Vector2
var _drop_factor := 1.0
var _dragging_card: CardInstance
var _highlighted_enemy: Enemy
## 被压暗的非目标敌人与它们原来的材质，松手/移开时逐个还原。
var _dimmed_enemies := {}
var _desat_material: ShaderMaterial
var _sequence_dim: ColorRect

@onready var _play_zone: Control = %PlayZone
@onready var _sequence: SequenceSelector = %SequenceSelector
@onready var _cancel_button: Button = %CancelPlay
@onready var _status_label: Label = %PlayStatus
@onready var _collection_bar = %CollectionBar
@onready var _hand_layer: Control = %HandLayer
@onready var _drop_hint: ColorRect = %DropHint

@onready var _draw_button: Button = %DrawButton
@onready var _discard_button: Button = %DiscardButton
@onready var _exhaust_button: Button = %ExhaustButton
@onready var _end_turn_button: Button = get_node_or_null("OverRoundButton") as Button

@onready var pile_view: Control = $PileView
@onready var pile_title: Label = $PileView/%PileTitle
@onready var pile_scroll: ScrollContainer = $PileView/%PileScroll
@onready var pile_grid: GridContainer = $PileView/%PileGrid
@onready var empty_message: Label = $PileView/%EmptyMessage


func _ready() -> void:
	_sequence_dim = ColorRect.new()
	_sequence_dim.name = "SequenceDim"
	_sequence_dim.color = Color(0.0, 0.0, 0.0, 0.65)
	_sequence_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_sequence_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sequence_dim.z_index = 250
	_sequence_dim.hide()
	add_child(_sequence_dim)
	# Control 的鼠标命中顺序由场景树决定，z_index 只影响绘制。
	# 把序列栏放到蒙版之后，才能既挡住其余控件又让序列按钮收到点击。
	var sequence_bar := _sequence.get_parent() as Control
	move_child(sequence_bar, get_child_count() - 1)
	move_child(_status_label, get_child_count() - 1)
	sequence_bar.z_index = 251
	_status_label.z_index = 300
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_button.pressed.connect(_show_draw_pile)
	_discard_button.pressed.connect(_show_discard_pile)
	_exhaust_button.pressed.connect(_show_exhaust_pile)
	$PileView/%ClosePile.pressed.connect(pile_view.hide)
	_cancel_button.pressed.connect(cancel_play)
	_sequence.position_selected.connect(_select_sequence_position)
	_hand_layer.resized.connect(_on_hand_layer_resized)
	pile_view.resized.connect(_on_pile_view_resized)

	_desat_material = ShaderMaterial.new()
	_desat_material.shader = DESATURATE_SPRITE
	var overlay_material := ShaderMaterial.new()
	overlay_material.shader = DESATURATE_OVERLAY
	_drop_hint.material = overlay_material
	_drop_hint.hide()
	_apply_ui_icons()


func _apply_ui_icons() -> void:
	_draw_button.icon = _atlas_icon(ICON_PILES, 0, Vector2(160, 160))
	_discard_button.icon = _atlas_icon(ICON_PILES, 1, Vector2(160, 160))
	_exhaust_button.icon = _atlas_icon(ICON_PILES, 2, Vector2(160, 160))
	for button in [_draw_button, _discard_button, _exhaust_button]:
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 28)
	var close := $PileView/%ClosePile as Button
	close.icon = _atlas_icon(ICON_CLOSE, 0, Vector2(160, 160))
	close.expand_icon = true
	close.add_theme_constant_override("icon_max_width", 22)


func _atlas_icon(texture: Texture2D, index: int, cell: Vector2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(index * cell.x, 0, cell.x, cell.y)
	return atlas


func _show_draw_pile() -> void:
	if is_instance_valid(card_manager):
		_show_pile("抽牌堆", card_manager.get_draw_pile())


func _show_discard_pile() -> void:
	if is_instance_valid(card_manager):
		_show_pile("弃牌区", card_manager.get_discard_pile())


func _show_exhaust_pile() -> void:
	if is_instance_valid(card_manager):
		_show_pile("除外区", card_manager.get_exhaust_pile())


func _show_pile(title: String, cards: Array[CardInstance]) -> void:
	for view in pile_grid.get_children():
		pile_grid.remove_child(view)
		view.queue_free()
	# 各牌堆的读取方法返回副本，浏览顺序独立于战斗顺序。
	cards.shuffle()
	pile_title.text = title
	empty_message.visible = cards.is_empty()
	pile_scroll.visible = not cards.is_empty()
	pile_view.show()
	pile_grid.columns = mini(PILE_MAX_COLUMNS, maxi(1, cards.size()))
	# 先按目标尺寸加牌，避免面板打开时卡面先按原始大小排一遍再跳大。
	var scale := _pile_card_scale()
	for instance in cards:
		var view := CARD_VIEW.instantiate() as CardView
		view.show_card(instance.card)
		view.set_preview_scale(scale)
		pile_grid.add_child(view)
	pile_scroll.scroll_vertical = 0
	_refresh_pile_counts()
	# ScrollContainer 要等一帧才有真实尺寸，布局稳定后再按窗口宽度校准一次。
	await get_tree().process_frame
	await get_tree().process_frame
	_layout_pile_cards()


## 按窗口宽度给牌堆浏览定单张大小：五张加间距正好占满一行，超出部分换行。
func _layout_pile_cards() -> void:
	if not pile_view.visible or pile_grid.get_child_count() == 0:
		return
	pile_grid.columns = mini(PILE_MAX_COLUMNS, pile_grid.get_child_count())
	var scale := _pile_card_scale()
	for child in pile_grid.get_children():
		if child is CardView:
			(child as CardView).set_preview_scale(scale)


func _on_pile_view_resized() -> void:
	_layout_pile_cards()


## 单张牌的缩放系数：只由可用宽度决定，与牌数无关（否则每堆大小会变）。
func _pile_card_scale() -> float:
	var available := _pile_available_width()
	var gap := float(pile_grid.get_theme_constant(&"h_separation"))
	var card_width := (available - gap * float(PILE_MAX_COLUMNS - 1)) / float(PILE_MAX_COLUMNS)
	if card_width < 1.0:
		# 面板还没布局完成，先用原始大小，等布局回调再校准。
		return 1.0
	return floorf(card_width) / PILE_CARD_SIZE.x


## 一行五张可用的宽度：从面板宽度推 Content/滚动条/GridMargin 的占用，
## 不依赖 ScrollContainer 的布局结果，窗口缩放当帧就能算出新尺寸。
func _pile_available_width() -> float:
	var width := pile_view.size.x
	var content := pile_scroll.get_parent() as Control
	if content != null:
		width = width * (content.anchor_right - content.anchor_left) + content.offset_right - content.offset_left
	var bar := pile_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if bar <= 0.0:
		bar = 12.0
	var margin := pile_grid.get_parent() as MarginContainer
	var pad := 0.0
	if margin != null:
		pad = float(margin.get_theme_constant(&"margin_left") + margin.get_theme_constant(&"margin_right"))
	return maxf(1.0, width - bar - pad)


func bind_fight(fight) -> void:
	_fight = fight
	card_manager = fight.card_manager
	# 战斗里藏品栏照样给「使用」按钮，但只对 battle_usable 的藏品开放；
	# 卷轴/密钥/补给清单这些只作用于地图，详情里会说明原因。
	_collection_bar.bind(fight.collection_backpack, func() -> int: return int(fight.round_count),
			true, true)
	_collection_bar.use_requested.connect(_on_collectible_use)
	_collection_bar.set_round(int(fight.round_count))
	_max_hand_count = 0
	card_manager.sequence.changed.connect(_refresh_sequence)
	card_manager.hand_discarding.connect(_animate_discard)
	card_manager.hand_changed.connect(_on_hand_changed)
	update_hand(card_manager.hand)
	_refresh_sequence()
	_refresh_pile_counts()


## 由 BaseFight 在每次手牌变化时调用。保留已有卡面，只补新牌并动画到新位置。
func update_hand(instances: Array[CardInstance]) -> void:
	if not is_instance_valid(_hand_layer):
		return
	if instances.is_empty():
		_max_hand_count = 0
	else:
		_max_hand_count = maxi(_max_hand_count, instances.size())
	var alive := {}
	if _hovered_view != null and not is_instance_valid(_hovered_view):
		_hovered_view = null
	for instance in instances:
		if instance == null:
			continue
		alive[instance] = true
		var view := _hand_views.get(instance) as CardView
		if not is_instance_valid(view):
			view = _make_hand_view(instance)
			_hand_views[instance] = view
			view.position = _draw_spawn_position(view)
			view.rotation = 0.0
			view.scale = Vector2(0.82, 0.82)
		view.hand_card = instance
		view.show_card(instance.card)
	for instance in _hand_views.keys():
		if alive.has(instance):
			continue
		var old_view := _hand_views[instance] as CardView
		_hand_views.erase(instance)
		if old_view == _hovered_view:
			_hovered_view = null
		_kill_hand_tween(old_view)
		if is_instance_valid(old_view):
			old_view.queue_free()
	_animate_hand(instances)
	_refresh_pile_counts()


func _animate_discard(cards: Array[CardInstance]) -> void:
	var pile_center := _discard_button.get_global_transform_with_canvas() * (_discard_button.size * 0.5)
	var destination := _hand_layer.get_global_transform_with_canvas().affine_inverse() * pile_center
	for index in cards.size():
		var view := _hand_views.get(cards[index]) as CardView
		if not is_instance_valid(view):
			continue
		_hand_views.erase(cards[index])
		_kill_hand_tween(view)
		if view == _hovered_view:
			_hovered_view = null
		view.hand_card = null
		view.set_process(false)
		view.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		view.animation_player.pause()
		view.show()
		view.z_index = 110 + index
		var flight := view.create_tween()
		flight.tween_interval(minf(index * 0.035, 0.18))
		flight.tween_property(view, "position", destination - view.pivot_offset, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		flight.parallel().tween_property(view, "rotation", 0.0, 0.26)
		flight.parallel().tween_property(view, "scale", Vector2.ZERO, 0.26)
		flight.tween_callback(view.queue_free)


func _make_hand_view(instance: CardInstance) -> CardView:
	var view := CARD_VIEW.instantiate() as CardView
	view.show_card(instance.card)
	view.set_preview_scale(HAND_CARD_SCALE)
	view.hand_card = instance
	view.drag_started.connect(_on_card_drag_started)
	view.drag_ended.connect(_on_card_drag_ended)
	view.hover_changed.connect(_on_card_hover_changed.bind(view))
	_hand_layer.add_child(view)
	return view


func _animate_hand(instances: Array[CardInstance]) -> void:
	var count := instances.size()
	if count == 0:
		return
	var layer_size := _hand_layer.size
	if layer_size.x <= 1.0 or layer_size.y <= 1.0:
		layer_size = Vector2(1200.0, 240.0)

	var spread_width := minf(layer_size.x - CARD_WIDTH, MAX_FAN_WIDTH)
	# 手牌达到过的最大数量决定扇面开合：抽到更多牌时步长只会变小（内收），
	# 打出一张后高水位不降低，剩余牌会向中间合拢。
	var fan_count := maxi(_max_hand_count, count)
	var step := MAX_CARD_STEP - maxf(float(fan_count - 4), 0.0) * 3.0
	step = clampf(step, MIN_CARD_STEP, MAX_CARD_STEP)
	if count > 1:
		step = maxf(MIN_CARD_STEP, minf(step, spread_width / float(count - 1)))
	var angle_step := minf(5.0, 26.0 / maxf(count - 1, 1))
	var base_x := layer_size.x * 0.5 - CARD_WIDTH * 0.5
	var base_y := layer_size.y - CARD_HEIGHT - 4.0

	for index in count:
		var instance := instances[index]
		var view := _hand_views.get(instance) as CardView
		if not is_instance_valid(view):
			continue
		var offset := float(index) - float(count - 1) * 0.5
		var target_position := Vector2(base_x + offset * step, base_y + absf(offset) * 2.0)
		var target_rotation := deg_to_rad(offset * angle_step)
		view.pivot_offset = Vector2(CARD_WIDTH * 0.5, CARD_HEIGHT)
		view.set_meta("hand_index", index)
		view.z_index = 100 if view == _hovered_view else index
		_kill_hand_tween(view)
		var tween := create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(view, "position", target_position, HAND_TWEEN_TIME)
		tween.tween_property(view, "rotation", target_rotation, HAND_TWEEN_TIME)
		tween.tween_property(view, "scale", Vector2.ONE, HAND_TWEEN_TIME)
		_hand_tweens[view] = tween


func _kill_hand_tween(view: CardView) -> void:
	var tween := _hand_tweens.get(view) as Tween
	if tween != null:
		tween.kill()
	_hand_tweens.erase(view)


func _draw_spawn_position(view: CardView) -> Vector2:
	if not is_instance_valid(_draw_button) or not is_instance_valid(_hand_layer):
		return Vector2(0, _hand_layer.size.y - CARD_HEIGHT)
	var center := _draw_button.get_global_transform_with_canvas() * (_draw_button.size * 0.5)
	var local := _hand_layer.get_global_transform_with_canvas().affine_inverse() * center
	return local - Vector2(view.custom_minimum_size.x, view.custom_minimum_size.y) * 0.5


func _on_hand_layer_resized() -> void:
	if is_instance_valid(card_manager):
		_animate_hand(card_manager.hand)


func _on_card_hover_changed(hovered: bool, view: CardView) -> void:
	if hovered:
		_hovered_view = view
		view.z_index = 100
	elif _hovered_view == view:
		_hovered_view = null
		view.z_index = int(view.get_meta("hand_index", 0))


func _on_card_drag_started(card: CardInstance) -> void:
	_drag_origin = _play_zone.get_local_mouse_position()
	_dragging_card = card
	_status("")
	_drop_hint.show()
	_update_target_highlight()


func _on_card_drag_ended() -> void:
	if is_instance_valid(_dragging_card) and not get_viewport().gui_is_drag_successful():
		var card := _dragging_card
		var point := get_viewport().get_mouse_position()
		if not is_instance_valid(_fight) or _fight.cur_stage != BattlePhase.Stage.PLAYER:
			_status("现在不能出牌")
		elif is_instance_valid(_pending_card):
			_status("请先完成或取消序列选择")
		elif play_gate.is_valid() and not play_gate.call(card):
			_status("当前引导步骤不能打出这张牌")
		elif card.card.requires_target() and _enemy_at(point) == null:
			_status("请将这张牌拖到敌人身上")
		elif not _is_in_play_zone(point):
			_status("请将牌拖到出牌区")
		else:
			_status("无法打出这张牌")
	_end_drag_visual()


func _end_drag_visual() -> void:
	_dragging_card = null
	_drop_hint.hide()
	_clear_target_highlight()


func _drag_factor(local: Vector2) -> float:
	var axis := Vector2.AXIS_Y if _play_zone.size.x >= _play_zone.size.y else Vector2.AXIS_X
	var middle := _play_zone.size[axis] * 0.5
	var distance := _drag_origin[axis] - middle
	if absf(distance) < 1.0:
		return 0.5
	return lerpf(0.5, 1.0, clampf((local[axis] - middle) / distance, 0.0, 1.0))


func _process(_delta: float) -> void:
	var view := _hand_views.get(_dragging_card) as CardView
	if is_instance_valid(view) and is_instance_valid(view.drag_visual):
		view.drag_visual.scale = Vector2.ONE * _drag_factor(_play_zone.get_local_mouse_position())
	if is_instance_valid(_dragging_card) and _dragging_card.card != null and _dragging_card.card.requires_target():
		_update_target_highlight()
	else:
		_clear_target_highlight()


func _update_target_highlight() -> void:
	if not is_instance_valid(_dragging_card) or _dragging_card.card == null or not _dragging_card.card.requires_target():
		_clear_target_highlight()
		return
	var enemy := _enemy_at(get_viewport().get_mouse_position())
	if enemy == _highlighted_enemy:
		return
	_highlight_enemy(enemy)


func _highlight_enemy(enemy: Enemy) -> void:
	if enemy == _highlighted_enemy:
		return
	_clear_target_highlight()
	if not is_instance_valid(enemy) or enemy.health <= 0:
		return
	_highlighted_enemy = enemy
	# 目标是「点亮」：套上选中环；其余敌人压暗，对比之下就不会打错人。
	enemy.set_targeted(true)
	_dim_other_enemies(enemy)


## 拖牌指定目标时，把除目标外的存活敌人压暗。
func _dim_other_enemies(target: Enemy) -> void:
	if not is_instance_valid(_fight):
		return
	for enemy in _fight.enemies:
		if not is_instance_valid(enemy) or enemy == target or enemy.health <= 0:
			continue
		if not is_instance_valid(enemy.sprite):
			continue
		_dimmed_enemies[enemy] = enemy.sprite.material
		enemy.sprite.material = _desat_material


func _clear_target_highlight() -> void:
	for enemy in _dimmed_enemies:
		if is_instance_valid(enemy) and is_instance_valid(enemy.sprite):
			enemy.sprite.material = _dimmed_enemies[enemy]
	_dimmed_enemies.clear()
	if is_instance_valid(_highlighted_enemy):
		_highlighted_enemy.set_targeted(false)
	_highlighted_enemy = null


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is CardInstance or not is_instance_valid(_fight) or pile_view.visible:
		return false
	if _fight.cur_stage != BattlePhase.Stage.PLAYER or is_instance_valid(_pending_card):
		return false
	if not card_manager.hand.has(data):
		return false
	if play_gate.is_valid() and not play_gate.call(data):
		return false
	var viewport_position := get_global_transform_with_canvas() * at_position
	if data.card.requires_target():
		# 需要目标的牌必须落到敌人身上，不再允许先落到空白区再点目标。
		return _enemy_at(viewport_position) != null
	return _is_in_play_zone(viewport_position)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return
	var viewport_position := get_global_transform_with_canvas() * at_position
	var target := _enemy_at(viewport_position)
	if data.card.requires_target() and target == null:
		return
	_drop_center = at_position
	_drop_factor = _drag_factor(_play_zone.get_global_transform_with_canvas().affine_inverse() * viewport_position)
	_end_drag_visual()
	var starts := card_manager.get_play_positions(card_manager.hand.find(data))
	if starts.is_empty():
		_status("当前序列无法支付这张牌")
		return
	if data.card.requires_target():
		_pending_card = data
		_pending_target = target
		if data.card.sequence_cost.is_empty():
			cancel_play()
			_commit_play(data, target, 0)
		else:
			_cancel_button.show()
			_sequence_dim.show()
			_refresh_sequence()
		return
	if data.card.sequence_cost.is_empty():
		_commit_play(data, target, 0)
		return
	_pending_card = data
	_pending_target = null
	_cancel_button.show()
	_sequence_dim.show()
	_refresh_sequence()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_pending_card):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_play()
		return
func _is_in_play_zone(viewport_position: Vector2) -> bool:
	return Rect2(Vector2.ZERO, _play_zone.size).has_point(
		_play_zone.get_global_transform_with_canvas().affine_inverse() * viewport_position
	)


func _has_living_enemy() -> bool:
	if not is_instance_valid(_fight):
		return false
	for enemy in _fight.enemies:
		if is_instance_valid(enemy) and enemy.health > 0:
			return true
	return false


func _enemy_at(viewport_position: Vector2) -> Enemy:
	if not is_instance_valid(_fight):
		return null
	var picked: Enemy = null
	# 重叠时优先选绘制在更前面的敌人；同一 z 时倒序保持原有命中优先级。
	for index in range(_fight.enemies.size() - 1, -1, -1):
		var enemy: Enemy = _fight.enemies[index]
		if not is_instance_valid(enemy) or enemy.health <= 0:
			continue
		if not enemy.has_sprite_at(viewport_position):
			continue
		if picked == null or enemy.z_index > picked.z_index:
			picked = enemy
	return picked


func _select_sequence_position(index: int) -> void:
	if not is_instance_valid(_pending_card):
		return
	var starts := card_manager.get_play_positions(card_manager.hand.find(_pending_card))
	if _selected_start < 0:
		if index not in starts:
			return
		_selected_start = index
	elif index != _selected_start + _selected_count or _selected_start not in starts:
		return
	_selected_count += 1
	if _selected_count == _pending_card.card.sequence_cost.size():
		var card := _pending_card
		var target := _pending_target
		var start := _selected_start
		cancel_play()
		_commit_play(card, target, start)
	else:
		_refresh_sequence()


func _commit_play(card: CardInstance, target: Enemy, start: int) -> void:
	var face := card.card
	if _fight.play_card(card, target, start):
		_shatter(face)
		_status("")
		card_played.emit(card)
	else:
		_status("无法打出这张牌")


func cancel_play() -> void:
	_pending_card = null
	_pending_target = null
	_selected_start = -1
	_selected_count = 0
	_cancel_button.hide()
	_sequence_dim.hide()
	_status("")
	_refresh_sequence()


func _on_hand_changed() -> void:
	if is_instance_valid(_pending_card) and not card_manager.hand.has(_pending_card):
		cancel_play()


func _refresh_sequence() -> void:
	if not is_instance_valid(card_manager):
		return
	var starts: Array[int] = []
	var cost := 0
	if is_instance_valid(_pending_card):
		starts = card_manager.get_play_positions(card_manager.hand.find(_pending_card))
		if starts.is_empty() or (_selected_start >= 0 and _selected_start not in starts):
			cancel_play()
			return
		cost = _pending_card.card.sequence_cost.size()
		_status("%s · 选择序列 %d/%d" % [_pending_card.card.face_name(), _selected_count, cost])
	_sequence.display(card_manager.sequence.get_symbols(), starts, cost, _selected_start, _selected_count)


func _refresh_pile_counts() -> void:
	if not is_instance_valid(card_manager):
		return
	_draw_button.text = "抽牌堆\n%d" % card_manager.get_draw_pile().size()
	_discard_button.text = "弃牌区\n%d" % card_manager.get_discard_pile().size()
	_exhaust_button.text = "除外区\n%d" % card_manager.get_exhaust_pile().size()


## 战斗内使用藏品。目前没有 battle_usable 的藏品，正常走不到这里；
## 真走到时给出文案而不是静默吞掉点击。
func _on_collectible_use(item: Collectible) -> void:
	if item == null:
		return
	_status(GameText.shared().collectible_use_map_only)


func _status(text: String) -> void:
	_status_label.text = text


## 引导关用：暂时禁用「结束回合」。
func update_collection_round(round_number: int) -> void:
	if is_instance_valid(_collection_bar):
		_collection_bar.set_round(round_number)


func set_end_turn_enabled(enabled: bool) -> void:
	if not is_instance_valid(_end_turn_button):
		return
	# 引导导演每 0.12 秒问一次；值没变就别重写，否则玩家正按着按钮时会被打断。
	if _end_turn_button.disabled == not enabled:
		return
	_end_turn_button.disabled = not enabled


## 引导关高亮用：各区域在屏幕上的矩形，不可见时为空矩形。
## 引导关高亮用：序列里当前能点的符号矩形，没有待选中的牌时为空。
func get_sequence_candidate_rects() -> Array[Rect2]:
	if not is_instance_valid(_sequence):
		var none: Array[Rect2] = []
		return none
	return _sequence.get_candidate_rects()


func get_focus_rects() -> Dictionary:
	return {
		&"hand": _control_rect(_hand_layer),
		&"play_zone": _control_rect(_play_zone),
		&"sequence": _control_rect(_sequence),
		&"sequence_bar": _control_rect(_sequence.get_parent() as Control) if is_instance_valid(_sequence) else Rect2(),
		&"end_turn": _control_rect(_end_turn_button),
		&"piles": _control_rect(_draw_button),
		&"status": _control_rect(_status_label),
	}


func _control_rect(control: Control) -> Rect2:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		return Rect2()
	# 用 get_global_rect()：get_rect() 里的 position 已经是父节点坐标系里的值，
	# 再乘一次全局变换会把偏移算两遍，矩形跑到屏幕外面去。
	return control.get_global_rect()


func _shatter(face: CardData) -> void:
	var surface := SubViewport.new()
	surface.transparent_bg = true
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	var card := CARD_VIEW.instantiate() as CardView
	card.set_preview_scale(HAND_CARD_SCALE)
	card.show_card(face)
	surface.size = Vector2i(card.size)
	add_child(surface)
	surface.add_child(card)
	card.set_process(false)
	var burst := Node2D.new()
	add_child(burst)
	burst.position = _drop_center
	burst.scale = Vector2.ONE * _drop_factor
	burst.z_index = 200
	var motion := burst.create_tween().set_parallel(true)
	var cell := card.size / Vector2(4, 5)
	for row in 5:
		for column in 4:
			var shard := Sprite2D.new()
			shard.texture = surface.get_texture()
			shard.region_enabled = true
			var corner := (Vector2(column, row) * cell).round()
			var end := (Vector2(column + 1, row + 1) * cell).round()
			shard.region_rect = Rect2(corner, end - corner)
			shard.position = (corner + end - card.size) * 0.5
			burst.add_child(shard)
			var drift := shard.position.normalized() * randf_range(24, 54)
			motion.tween_property(shard, "position", shard.position + drift, 0.20)
			motion.tween_property(shard, "rotation", randf_range(-0.55, 0.55), 0.20)
			motion.tween_property(shard, "modulate:a", 0.0, 0.14).set_delay(0.06)
	motion.chain().tween_callback(burst.queue_free)
	motion.chain().tween_callback(surface.queue_free)
