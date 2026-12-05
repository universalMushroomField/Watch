extends SceneTree

## 战斗手牌扇形布局冒烟测试：不启动完整战斗，只验证手牌层、动画与拖拽提示。

const GUI := preload("res://ui/gui/fighting_gui.tscn")
const DECK := preload("res://cards/templates/character_a/deck.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gui := GUI.instantiate() as FightingGui
	root.add_child(gui)
	await process_frame
	await process_frame

	var hand: Array[CardInstance] = []
	var all_instances: Array[CardInstance] = []
	for index in 5:
		var instance := CardInstance.new()
		instance.card = DECK.cards[index]
		hand.append(instance)
		all_instances.append(instance)
	gui.update_hand(hand)
	await create_timer(0.35).timeout

	var layer: Control = gui.get_node("%HandLayer")
	_check(layer.clip_contents == false, "手牌层不裁剪卡牌")
	_check(layer.get_child_count() == 5, "五张手牌生成五个卡面")
	var views: Array[CardView] = []
	for child in layer.get_children():
		if child is CardView:
			views.append(child)
	_check(views.size() == 5, "手牌子节点均为 CardView")
	if views.size() == 5:
		_check(views[0].custom_minimum_size == Vector2(256, 384), "手牌放大到原先两倍")
		_check(views[0].position.x < views[4].position.x, "手牌从左到右展开")
		_check(absf(views[0].rotation) > 0.01, "外侧手牌有扇形旋转")
		_check(views[2].z_index < 100, "普通手牌 z_index 正常")

	var end_turn := gui.get_node_or_null("OverRoundButton") as Button
	_check(end_turn != null and end_turn.theme != null and end_turn.theme.resource_path.ends_with("button_endturn_theme.tres"), "结束回合重载专用主题")
	if end_turn != null:
		var normal := end_turn.get_theme_stylebox("normal") as StyleBoxTexture
		var hover := end_turn.get_theme_stylebox("hover") as StyleBoxTexture
		_check(normal != null and normal.texture != null and normal.texture.resource_path.ends_with("btn_endturn_fix.png"), "结束回合 normal 使用结束回合图集")
		_check(normal != null and normal.region_rect == Rect2(0, 0, 32, 16), "结束回合 normal 取第一格")
		_check(hover != null and hover.region_rect == Rect2(32, 0, 32, 16), "结束回合 hover 取第二格")
		if normal != null:
			_check(normal.texture_margin_left == 0.0 and normal.texture_margin_top == 0.0 and normal.texture_margin_right == 0.0 and normal.texture_margin_bottom == 0.0, "结束回合四边不裁切")

	# 牌堆浏览：每行最多五张、五张正好铺满、不横向滚动、单张大小固定。
	var pile_cards: Array[CardInstance] = []
	for index in 7:
		var pile_instance := CardInstance.new()
		pile_instance.card = DECK.cards[index % DECK.cards.size()]
		pile_cards.append(pile_instance)
	gui._show_pile("测试牌堆", pile_cards)
	# 面板一打开就按最终尺寸排牌，不能先按原始尺寸排一遍再跳大。
	var immediate_size := (gui.pile_grid.get_child(0) as CardView).custom_minimum_size
	_check(immediate_size.x > 128.0, "打开牌堆当帧就按放大尺寸排牌")
	await process_frame
	await process_frame
	var pile_grid := gui.pile_grid as GridContainer
	var pile_scroll := gui.pile_scroll as ScrollContainer
	var pile_first := pile_grid.get_child(0) as CardView
	_check(pile_grid.columns == 5 and pile_grid.get_child_count() == 7, "抽牌堆每行最多五张")
	_check(pile_first != null and pile_first.custom_minimum_size.x > 128.0, "抽牌堆卡牌按窗口宽度放大")
	var single_size := Vector2.ZERO
	if pile_first != null:
		single_size = pile_first.custom_minimum_size
		_check(single_size == immediate_size, "牌堆打开后单张尺寸不跳动")
		var gap := float(pile_grid.get_theme_constant(&"h_separation"))
		var bar := pile_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		var margin := pile_grid.get_parent() as MarginContainer
		var pad := float(margin.get_theme_constant(&"margin_left") + margin.get_theme_constant(&"margin_right")) if margin != null else 32.0
		var usable := pile_scroll.size.x - bar - pad
		var row_width := 5.0 * single_size.x + 4.0 * gap
		_check(row_width <= usable + 0.5, "五张牌不超出牌堆区（%.1f > %.1f）" % [row_width, usable])
		_check(row_width >= usable - 16.0, "五张牌正好铺满一行（%.1f / %.1f）" % [row_width, usable])
	_check(pile_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "牌堆禁止横向滚动")
	_check(not pile_scroll.get_h_scroll_bar().visible, "牌堆不显示横向拉条")
	var grid_rect: Rect2 = pile_grid.get_global_rect()
	var view_rect: Rect2 = gui.pile_view.get_global_rect()
	_check(grid_rect.position.x >= view_rect.position.x - 0.5 and grid_rect.end.x <= view_rect.end.x + 0.5, "牌堆网格不超出面板")

	# 张数变化不改变单张大小：三张的牌堆与七张的卡面一样大。
	var three_cards: Array[CardInstance] = []
	for index in 3:
		var three_instance := CardInstance.new()
		three_instance.card = DECK.cards[index % DECK.cards.size()]
		three_cards.append(three_instance)
	gui._show_pile("测试牌堆·三张", three_cards)
	await process_frame
	await process_frame
	var three_first := pile_grid.get_child(0) as CardView
	_check(three_first != null and three_first.custom_minimum_size == single_size, "牌堆单张大小不随张数变化")
	_check(pile_grid.get_child_count() == 3 and pile_grid.columns == 3, "不足五张时按实际张数排一行")
	gui.pile_view.hide()

	# 窗口缩放后在打开的牌堆上重新排版，仍不超过面板。
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var resized_gui := GUI.instantiate() as FightingGui
	viewport.add_child(resized_gui)
	await process_frame
	await process_frame
	resized_gui._show_pile("测试牌堆", pile_cards)
	await process_frame
	await process_frame
	var resized_grid := resized_gui.pile_grid
	var narrow_size := (resized_grid.get_child(0) as CardView).custom_minimum_size
	_check(narrow_size.x < single_size.x, "窗口变窄后牌堆卡牌同步缩小")
	viewport.size = Vector2i(2560, 1440)
	await process_frame
	await process_frame
	var wide_size := (resized_grid.get_child(0) as CardView).custom_minimum_size
	_check(wide_size.x > narrow_size.x, "窗口变宽后牌堆卡牌同步放大")
	_check(wide_size.x > single_size.x, "宽窗口下牌堆卡牌比默认窗口更大")
	var resized_rect: Rect2 = resized_grid.get_global_rect()
	var resized_panel: Rect2 = resized_gui.pile_view.get_global_rect()
	_check(resized_rect.position.x >= resized_panel.position.x - 0.5 and resized_rect.end.x <= resized_panel.end.x + 0.5, "缩放后牌堆网格不超出面板")
	resized_gui.queue_free()
	viewport.queue_free()
	await process_frame

	var hint: ColorRect = gui.get_node("%DropHint")
	_check(not hint.visible, "拖牌提示默认隐藏")
	views[0].drag_started.emit(hand[0])
	_check(hint.visible, "拖牌时显示降饱和提示")
	views[0].drag_ended.emit()
	_check(not hint.visible, "拖牌结束后隐藏提示")

	hand.remove_at(0)
	gui.update_hand(hand)
	await create_timer(0.35).timeout
	_check(layer.get_child_count() == 4, "手牌减少后移除对应卡面")

	# 序列条：新符号在最左端冒出来，左端有「新增」提示。
	var selector := SequenceSelector.new()
	root.add_child(selector)
	await process_frame
	selector.display([], [], 0, -1, 0)
	_check(selector.get_child_count() == 1, "序列为空时只显示一条提示")
	selector.display([CardSequence.Symbol.RED], [0], 0, -1, 0)
	var grow_hint: Label = selector.get_node_or_null("GrowHint")
	_check(grow_hint != null and grow_hint.get_index() == 0, "「新增」提示在序列最左端")
	var first: Button = selector.get_child(grow_hint.get_index() + 1) if grow_hint != null else null
	_check(first != null, "序列里出现符号按钮")
	if first != null:
		_check(first.scale != Vector2.ONE, "新符号有冒出动画")
	selector.display([CardSequence.Symbol.BLUE, CardSequence.Symbol.RED], [0], 0, -1, 0)
	var top: Button = selector.get_child(grow_hint.get_index() + 1) if grow_hint != null else null
	_check(top != null and top != first, "新符号插在序列顶（紧挨「新增」提示）")
	var button_count := 0
	for child in selector.get_children():
		if child is Button:
			button_count += 1
	_check(button_count == 2, "两个符号两个按钮（实际 %d）" % button_count)
	selector.queue_free()
	await process_frame

	# 各区域矩形必须落在画布内，否则高亮会圈到屏幕外。
	var rects: Dictionary = gui.get_focus_rects()
	for key in rects:
		var rect: Rect2 = rects[key]
		if rect.size.x <= 1.0 and rect.size.y <= 1.0:
			continue
		_check(rect.position.x >= -0.5 and rect.position.y >= -0.5, "%s 的矩形没跑到屏幕外（%s）" % [key, rect])

	gui.queue_free()
	await process_frame
	for instance in all_instances:
		if is_instance_valid(instance):
			instance.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("FIGHTING GUI TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
