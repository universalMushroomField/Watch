extends SceneTree
## 一次性藏品的「拿着、点图标才用、2 级自选落点」流程。
##
## 覆盖：拾取不自动触发、档位在拾取时掷出并按 55/35/10 分布、详情面板的说明分档、
## 背包存档往返、地图上 1 级随机落点 / 2 级在地图上点节点选落点（含悬停提示与取消）。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_pool_claim()
	_test_level_roll()
	_test_description_tiers()
	_test_backpack_round_trip()
	await _test_map_use()
	_finish()


## 拾取之后藏品还在背包里、没被标记已用（旧行为是拿到就立刻触发）。
func _test_pool_claim() -> void:
	var pool := CollectionPool.new()
	var backpack := RunBackpack.new()
	pool.backpack = backpack
	var scroll: Collectible = pool.catalog.filter(
			func(item: Collectible) -> bool: return item.use_action == &"random_battle")[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_check(pool.claim(scroll, rng), "染血卷轴可以领取")
	_check(backpack.items.has(scroll), "染血卷轴留在背包里")
	_check(not backpack.is_used(scroll), "领取时没有被标记为已用")
	_check(backpack.can_use(scroll), "拿到后可以在地图上使用")
	_check(backpack.held_one_shots().has(scroll), "出现在可用的藏品列表里")
	_check(not pool.available().has(scroll), "已经持有的藏品不再进候选")
	pool.free()
	backpack.free()


## 上限 2 级时按 55/35 归一，所以 1 级约 61%、2 级约 39%（3 级的 10% 不计入分母）。
func _test_level_roll() -> void:
	var pool := CollectionPool.new()
	var scroll: Collectible = pool.catalog.filter(
			func(item: Collectible) -> bool: return item.use_action == &"random_battle")[0]
	_check(scroll.use_levels == 2, "染血卷轴最多 2 级")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var counts := {1: 0, 2: 0}
	for i in 6000:
		counts[pool.roll_use_level(scroll, rng)] += 1
	var share1 := float(counts[1]) / 6000.0
	_check(share1 > 0.58 and share1 < 0.64, "1 级约占 61%%（实测 %.3f）" % share1)
	_check(counts[2] > 0, "2 级可以掷到")
	pool.free()


## 说明文案分档：1 级随机、2 级自选。
func _test_description_tiers() -> void:
	var pool := CollectionPool.new()
	var scroll: Collectible = pool.catalog.filter(
			func(item: Collectible) -> bool: return item.use_action == &"random_battle")[0]
	_check(scroll.description_at(1).contains("随机"), "1 级说明写随机落点")
	_check(scroll.description_at(2).contains("自己挑"), "2 级说明写自选落点")
	var backpack := RunBackpack.new()
	backpack.assign_level(scroll, 2)
	_check(backpack.label_of(scroll).ends_with("Lv2"), "背包里的名称带本局档位（%s）" % backpack.label_of(scroll))
	_check(backpack.tooltip_of(scroll).contains("自己挑"), "悬停提示用本局档位的说明")
	pool.free()
	backpack.free()


## 掷出的档位要跟着存档走。
func _test_backpack_round_trip() -> void:
	var pool := CollectionPool.new()
	var backpack := RunBackpack.new()
	pool.backpack = backpack
	var scroll: Collectible = pool.catalog.filter(
			func(item: Collectible) -> bool: return item.use_action == &"random_battle")[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	pool.claim(scroll, rng, 2)
	var entries := backpack.level_entries()
	_check(entries.size() == 1, "只记录掷过档位的藏品")
	var restored := RunBackpack.new()
	restored.restore_levels(entries)
	var restored_scroll := load(String(entries[0].get("path", ""))) as Collectible
	_check(restored.level_of(restored_scroll) == 2, "读档后档位还是 2 级")
	pool.free()
	backpack.free()
	restored.free()


## 地图上的两条路径：1 级直接随机走，2 级进地图选点模式。
## 两条路径都会把人送进战斗，所以各用一个干净的地图视图。
func _test_map_use() -> void:
	await _test_chosen_destination()
	await _test_cancel_destination_pick()
	await _test_random_destination()


func _test_random_destination() -> void:
	var view = await _new_view()
	if view == null:
		return
	var pool: CollectionPool = view.run_state.collection_pool
	var backpack: RunBackpack = view.run_state.backpack
	var scroll: Collectible = _scroll(pool)
	pool.claim(scroll, view.run.encounter_rng, 1)
	_check(backpack.level_of(scroll) == 1, "1 级卷轴")
	_check(backpack.can_use(scroll), "1 级卷轴可以使用")
	var bar_widget = view._collection_bar._widgets[0]
	_check(bar_widget._use_requested.is_valid(), "藏品栏把这个控件接上了使用回调")
	_check(bar_widget.tooltip_text.contains("Lv1"), "控件提示带档位（%s）" % bar_widget.tooltip_text)
	var before_id: int = view.run.current_id
	view._collection_bar.use_requested.emit(scroll)
	await process_frame
	_check(backpack.is_used(scroll), "用过之后标记为已用")
	_check(view.run.current_id != before_id, "1 级卷轴把玩家送到了别的节点")
	_check(view.run.get_current_node().type in [MapNode.Type.BATTLE, MapNode.Type.ELITE],
		"落点是战斗或精英")
	_check(not view._panel_open, "1 级卷轴不开选择面板")
	await _dispose(view)


## 2 级卷轴不再弹按钮列表：候选节点直接在地图上点亮，点哪个就去哪个。
func _test_chosen_destination() -> void:
	var view = await _new_view()
	if view == null:
		return
	var pool: CollectionPool = view.run_state.collection_pool
	var backpack: RunBackpack = view.run_state.backpack
	var scroll: Collectible = _scroll(pool)
	pool.claim(scroll, view.run.encounter_rng, 2)
	_check(backpack.level_of(scroll) == 2, "2 级卷轴")
	var start_id: int = view.run.current_id
	view._collection_bar.use_requested.emit(scroll)
	await process_frame
	_check(not view._panel_open, "2 级卷轴不再弹按钮面板")
	_check(view._board_input.is_picking() and view._board_input.pick_item == scroll, "地图进入选点模式")
	var candidates: Array[MapNode] = view._battle_destinations()
	_check(candidates.size() >= 2, "候选里至少有两个战斗节点（%d 个）" % candidates.size())
	_check(view._hex_layer.get_pick_ids().size() == candidates.size(), "地图把所有候选都点亮了")
	_check(not backpack.is_used(scroll), "只是进入选点，还没消耗卷轴")
	if candidates.is_empty():
		await _dispose(view)
		return
	var target: MapNode = candidates[0]
	var location: MapLocation = view._hex_layer.get_location(target.id)
	_check(location.highlight.visible and location.highlight.kind == MapHighlight.Kind.REACHABLE,
		"候选节点带一圈『可以选』的环")
	_check(location.label.modulate.is_equal_approx(ArtPalette.color(ArtPalette.NODE_REACHABLE)),
		"候选节点的标签用可前往色")
	var icon_rect := location.get_icon_screen_rect(view._hex_layer.camera)
	_check(view._hex_layer.node_at_screen(icon_rect.get_center()) == target,
		"选点模式下远处未探索的节点也能被点到（普通模式只认相邻节点）")
	view._hex_layer.set_hover_id(target.id)
	_check(location.highlight.kind == MapHighlight.Kind.HOVER, "鼠标指向候选项时换成更亮的悬停环")
	_check(location.label.modulate.is_equal_approx(ArtPalette.color(ArtPalette.NODE_HOVER)),
		"悬停时标签换成悬停色")
	view._hex_layer.set_hover_id(-1)
	var current: MapNode = view.run.get_current_node()
	view._on_node_pressed(current)
	await process_frame
	_check(view._board_input.is_picking(), "点到不能去的地方不会退出选点")
	_check(not backpack.is_used(scroll), "无效点击不消耗卷轴")
	_check(view.run.current_id == start_id, "无效点击不会把玩家移走")
	view._on_node_pressed(target)
	await process_frame
	_check(backpack.is_used(scroll), "点中候选后卷轴被消耗")
	_check(view.run.current_id == target.id, "玩家被送到点中的节点")
	_check(not view._board_input.is_picking(), "选完退出选点模式")
	_check(view._hex_layer.get_pick_ids().is_empty(), "选完候选不再点亮")
	await _dispose(view)


## 取消选点：Esc 退回普通地图交互，卷轴不消耗。
func _test_cancel_destination_pick() -> void:
	var view = await _new_view()
	if view == null:
		return
	var pool: CollectionPool = view.run_state.collection_pool
	var backpack: RunBackpack = view.run_state.backpack
	var scroll: Collectible = _scroll(pool)
	pool.claim(scroll, view.run.encounter_rng, 2)
	var start_id: int = view.run.current_id
	view._collection_bar.use_requested.emit(scroll)
	await process_frame
	_check(view._board_input.is_picking(), "先进入选点模式")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	view._input(cancel)
	await process_frame
	_check(not view._board_input.is_picking(), "Esc 退出选点模式")
	_check(view._hex_layer.get_pick_ids().is_empty(), "Esc 之后不再点亮任何节点")
	_check(not backpack.is_used(scroll), "取消不消耗卷轴")
	_check(view.run.current_id == start_id, "取消不会把玩家移走")
	await _dispose(view)


func _new_view():
	var scene: PackedScene = load("res://ui/gui_map/map_view.tscn")
	_check(scene != null, "地图场景可以加载")
	if scene == null:
		return null
	var view = scene.instantiate()
	var state := RunState.new()
	state.name = "RunState"
	state.run_seed = 4242
	view.run_state = state
	view.add_child(state)
	root.add_child(view)
	await process_frame
	await process_frame
	return view


func _dispose(view) -> void:
	view.queue_free()
	await process_frame


func _scroll(pool: CollectionPool) -> Collectible:
	return pool.catalog.filter(
		func(item: Collectible) -> bool: return item.use_action == &"random_battle")[0]


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("COLLECTIBLE USE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
