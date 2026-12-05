extends SceneTree
## 地图界面冒烟测试：实例化地图场景，沿路径走到 Boss，再进入下一幕。

var _failures := 0
## Boss 的结算界面：留在最后再点「离开」，用来验证进入下一幕。
var _boss_leave: Button


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://ui/gui_map/map_view.tscn")
	_check(scene != null, "地图场景可以加载")
	if scene == null:
		_finish()
		return

	var view = scene.instantiate()
	# 固定种子：地图、遭遇、奖励、藏品全部可复现，否则同一条断言会被随机内容打破。
	var state := RunState.new()
	state.name = "RunState"
	state.run_seed = 4242
	view.run_state = state
	view.add_child(state)
	root.add_child(view)
	await process_frame
	await process_frame
	_check(view._hex_layer.entrance_active, "进入地图时播放入场动画")
	_check(view._hex_layer._entrance_path_progress < 1.0, "入场初期路径尚未完全展开")
	var entrance_material := view._hex_layer.terrain.material_override as ShaderMaterial
	_check(float(entrance_material.get_shader_parameter("entrance_breakup")) > 0.5, "入场初期地形处于碎片化状态")
	await create_timer(2.2).timeout
	_check(not view._hex_layer.entrance_active, "3 倍速入场在 2.2 秒内结束")
	_check(is_equal_approx(view._hex_layer._entrance_path_progress, 1.0), "入场后路径完整展开")
	_check(is_zero_approx(float(entrance_material.get_shader_parameter("entrance_breakup"))), "入场后恢复默认碎片化效果")
	_check(is_equal_approx(float(entrance_material.get_shader_parameter("breakup_width")), 0.02), "保留现有碎片化宽度")

	_check(view.run != null, "地图进度已创建")
	if view.run == null:
		_finish()
		return
	_check(view.run.get_visited_count() == 1, "开局只访问了起点")
	_check(not view._guide_markers.is_empty(), "可前往节点显示引导角框")
	if not view._guide_markers.is_empty():
		var guide: TextureRect = view._guide_markers.values()[0]
		_check(guide.texture is AtlasTexture, "引导角框从图集取帧")
	for id in view._guide_markers:
		var guided: MapNode = view.run.graph.get_node_by_id(id)
		_check(guided != null and not guided.visited, "引导角框只标记未探索节点")
	_check(is_zero_approx(view.run.get_decay_ratio()), "开局崩解度为 0")
	_check(view.run_state != null, "单局状态已接入")
	var copy := GameText.shared()
	_check(copy.currency_name != "" and copy.currency_icon != null, "文案资源配了货币名与图标")
	_check(view._gold_label.text == copy.currency_amount_format % [copy.currency_name, view.run_state.player.gold],
		"顶栏货币按文案资源显示名称与数量")
	_check(copy.currency_name == "活性晶珀", "货币名为活性晶珀")
	var amber := view.get_node("%CurrencyIcon/LivingAmber") as Sprite2D
	_check(amber != null and amber.texture is ViewportTexture and amber.is_visible_in_tree(), "地图顶栏显示活性晶珀场景")
	_check(view.run.layout != null, "地图使用六边形布局")
	_check(view._hex_layer != null, "六边形层已创建")
	var board: HexLayout = view.run.layout
	var board_rect: Rect2 = view._hex_layer._board_rect(view.run_state.map_config)
	print("  实机布局 %d×%d R=%.3f span=%.3f×%.3f nodes=%d 棋盘矩形=%.3f×%.3f" % [
		board.columns, board.rows, board.hex_radius, board.get_world_width(), board.get_world_depth(),
		view.run.graph.get_node_count(), board_rect.size.x, board_rect.size.y])
	_check(board.get_world_width() <= board_rect.size.x + 0.001 and board.get_world_depth() <= board_rect.size.y + 0.001,
		"棋盘完整落在棋盘矩形内")
	# 布局只看配置，不看视口：换窗口尺寸不该改变列数/行数/半径，更不该换一张图。
	var resized: Vector2i = view.get_viewport().size
	view.get_viewport().size = Vector2i(640, 1440)
	var narrow: HexLayout = view._hex_layer.make_layout(view.run_state.map_config)
	view.get_viewport().size = Vector2i(2560, 1080)
	var wide: HexLayout = view._hex_layer.make_layout(view.run_state.map_config)
	view.get_viewport().size = resized
	_check(narrow.columns == wide.columns and narrow.rows == wide.rows
		and is_equal_approx(narrow.hex_radius, wide.hex_radius),
		"换窗口尺寸不改变棋盘布局（竖屏 %d×%d / 宽屏 %d×%d）" % [narrow.columns, narrow.rows, wide.columns, wide.rows])
	_check(board.columns <= view.run_state.map_config.max_columns and board.rows <= view.run_state.map_config.max_rows,
		"棋盘不超过配置的列/行上限")
	_check(view._hex_layer.get_tile_count() == view.run.graph.get_node_count(), "每个节点都生成了六边形")
	var layer: MapHexLayer = view._hex_layer
	var boss_icon := layer.get_location(view.run.graph.boss_id).get_node_or_null("InteractionPoint/TypeIcon") as Sprite3D
	_check(boss_icon != null and is_equal_approx(boss_icon.scale.x, MapLocation.BOSS_ICON_SCALE),
		"Boss 图标按 BOSS_ICON_SCALE 放大")
	var normal_icon: Sprite3D
	for node in view.run.graph.nodes:
		if node.type != MapNode.Type.BOSS and node.id != view.run.current_id:
			normal_icon = layer.get_location(node.id).get_node_or_null("InteractionPoint/TypeIcon") as Sprite3D
			break
	_check(normal_icon != null and boss_icon != null and boss_icon.scale.x > normal_icon.scale.x,
		"Boss 图标比普通地点大")
	var model := layer.terrain as MapTerrainModel
	_check(model != null and model.source_mesh != null and model.mesh != null
		and (model.mesh != model.source_mesh) == model.voxelize_terrain,
		"地图网格与体素生成开关一致")
	var terrain_material := model.material_override as ShaderMaterial
	_check(terrain_material != null and terrain_material.next_pass != null,
		"地形保留像素化后处理")
	_check(model.is_visible_in_tree() and (model.layers & layer.camera.cull_mask) != 0,
		"地图相机能绘制白模")
	var locations_valid := true
	for node in view.run.graph.nodes:
		var location := layer.get_location(node.id)
		locations_valid = locations_valid and location != null and location.scene_file_path == layer.LOCATION_SCENE.resource_path and location.palette_index == layer.get_location(view.run.graph.start_id).palette_index and (view.content_scenes.has(node.type)
				or node.type in [MapNode.Type.SUPPORT, MapNode.Type.HUB])
	_check(locations_valid, "所有地点共用模板并统一基础色并按类型加载内容")
	var attached := true
	var planar := true
	var edges := 0
	for node in view.run.graph.nodes:
		var attachment: Node3D = layer.get_location(node.id).attachment
		var holder: Node3D = layer.get_location(node.id).interaction
		var point := attachment.global_position
		var xz := Vector2(point.x, point.z)
		attached = attached and is_equal_approx(point.y, layer._surface.height_at(xz))
		planar = planar and is_equal_approx(holder.global_position.y, layer._interaction_plane)
		edges += node.neighbor_ids.size()
	_check(attached, "附着点位于真实地表")
	_check(planar, "交互点初始共面")
	_check(layer._paths.size() * 2 == edges and layer._attachment_paths.mesh != null and layer._interaction_paths.mesh != null, "两组路径覆盖图的每条边")
	var reachable_ids := {}
	for node in view.run.get_reachable_nodes():
		reachable_ids[node.id] = true
	var colors_match := true
	var marks_match := true
	for node in view.run.graph.nodes:
		var location := layer.get_location(node.id)
		colors_match = colors_match and location.label.modulate.is_equal_approx(location.get_label_color(location.state))
		if node.id == view.run.current_id:
			marks_match = marks_match and not location.highlight.visible and location._arrow.visible
			_check(location._arrow != null and location._arrow.texture != null, "当前节点使用 guide_arrow_fix")
		elif node.visited and reachable_ids.has(node.id):
			marks_match = marks_match and location.highlight.visible and location.highlight.kind == MapHighlight.Kind.REACHABLE
		elif node.visited:
			marks_match = marks_match and not location.highlight.visible
		elif reachable_ids.has(node.id):
			marks_match = marks_match and location.highlight.visible and location.highlight.kind == MapHighlight.Kind.REACHABLE
		else:
			marks_match = marks_match and not location.highlight.visible
	_check(colors_match, "球体和标签用同一个状态色（玩家所在节点的标签是压在红底上的近白色）")
	_check(marks_match, "只有玩家所在节点和可前往节点带标记环")
	var start_node: MapNode = view.run.graph.get_node_by_id(view.run.graph.start_id)
	var pick_target: MapNode = view.run.graph.get_node_by_id(start_node.neighbor_ids[0])
	var pick_holder: Node3D = layer.get_location(pick_target.id).interaction
	var pick_top := pick_holder.global_position
	var pick_screen: Vector2 = view._hex_layer.camera.unproject_position(pick_top)
	_check((view.get_node("Margin") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD 不吞地图鼠标事件")
	_check((view.get_node("Margin/VBox") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD 布局容器不吞地图鼠标事件")
	var icon_screen: Vector2 = view._hex_layer.camera.unproject_position(layer.get_location(pick_target.id).label.global_position)
	var icon_rect := layer.get_location(pick_target.id).get_icon_screen_rect(view._hex_layer.camera)
	_check(icon_rect.has_area(), "节点图标有屏幕矩形")
	_check(view._hex_layer.node_at_screen(icon_screen) == pick_target, "屏幕拾取命中节点图标")
	_check(view._hex_layer.node_at_screen(icon_rect.get_center()) == pick_target, "图标中心可点击")
	_check(view._hex_layer.node_at_screen(icon_rect.position + Vector2(2, 2)) == pick_target, "图标边角也可点击")
	_check(view._board_input._node_at(pick_screen - view._board_input.get_global_rect().position) == pick_target, "覆盖层坐标换算正确")
	layer.set_hover_id(pick_target.id)
	_check(not layer._hover_paths.is_empty() and layer._hover_plane_path.mesh != null,
		"悬停可前往节点时亮出从玩家位置走的路径")
	_check(layer.get_location(pick_target.id).highlight.kind == MapHighlight.Kind.HOVER,
		"悬停的可前往节点换成悬停环")
	layer.set_hover_id(-1)
	_check(layer._hover_paths.is_empty(), "鼠标移开后收起悬停路径")

	var camera := view._hex_layer.camera as MapCamera
	var original_position := pick_holder.global_position
	var original_marker_scale := pick_holder.scale
	var path_vertices: PackedVector3Array = layer._interaction_paths.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var original_path_width := path_vertices[0].distance_to(path_vertices[1])
	camera.orbit_drag(-20.0)
	var zoom_point := camera.unproject_position(original_position)
	camera.zoom_at(zoom_point)
	view._hex_layer._process(1.0)
	var zoomed := pick_holder.global_position
	path_vertices = layer._interaction_paths.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(pick_holder.scale.length() > original_marker_scale.length(), "放大时地点标记变大")
	_check(path_vertices[0].distance_to(path_vertices[1]) > original_path_width, "放大时连线变宽")
	_check(Vector2(zoomed.x, zoomed.z).is_equal_approx(Vector2(original_position.x, original_position.z)), "旋转和缩放后节点的世界 XZ 不变")
	var attachment: Node3D = layer.get_location(pick_target.id).attachment
	var ground := attachment.global_position.y
	_check(absf(zoomed.y - ground) < absf(original_position.y - ground), "放大时节点高度向地表过渡")
	_check(view._hex_layer.node_at_screen(camera.unproject_position(zoomed)) == pick_target, "高度变化后拾取仍对齐节点")
	var zoom_rect := layer.get_location(pick_target.id).get_icon_screen_rect(camera)
	_check(zoom_rect.size.y > icon_rect.size.y, "放大后图标屏幕矩形同步变大")
	_check(view._hex_layer.node_at_screen(zoom_rect.position + Vector2(3, 3)) == pick_target, "放大后图标边角仍可点击")
	var orbit_basis := camera.global_basis
	camera.reset_zoom(layer.get_map_center())
	_check(camera.unproject_position(layer.get_map_center()).distance_to(camera.get_viewport().get_visible_rect().get_center()) < 0.01, "缩放复位时底图中心回到屏幕中心")
	_check(camera.global_basis.is_equal_approx(orbit_basis), "缩放复位保留旋转角度")
	view._hex_layer._process(1.0)
	_check(pick_holder.global_position.is_equal_approx(original_position), "缩放复位后恢复节点高度")
	# 走向 Boss。每一步都可能撞上极端度提示、地点面板或战斗，一次性藏品还可能
	# 直接把玩家丢进另一场战斗；所以循环「解决当前地点 → 再走一步」，而不是照着
	# 一条固定路线点按钮。
	var boss_id: int = view.run.graph.boss_id
	var initial_gold: int = view.run_state.player.gold
	var steps := 0
	while _boss_leave == null and steps < 60:
		steps += 1
		await _settle_location(view)
		if _boss_leave != null:
			break
		if view.run.current_id == boss_id:
			continue
		_check(view.visible and view._battle_layer == null and not view._panel_open, "决定下一步时地图空闲")
		var path := _find_path(view.run, view.run.current_id, boss_id)
		if path.size() < 2:
			break
		view._on_node_pressed(view.run.graph.get_node_by_id(path[1]))
		await process_frame

	_check(view.run.graph.get_node_by_id(boss_id).visited, "可以走到 Boss")
	_check(view.run_state.player.gold >= initial_gold, "结算奖励保留")
	_check(view.run.is_act_cleared(), "Boss 节点标记本幕完成")
	_check(view.run.get_decay_ratio() > 0.0, "探索后崩解度上升")
	var back: Array[int] = view.run.find_path_to(view.run.graph.start_id)
	_check(back.size() > 1 and back[0] == view.run.current_id and back[back.size() - 1] == view.run.graph.start_id,
		"已探索节点之间能算出走过的路径")
	layer.set_hover_id(view.run.graph.start_id)
	_check(not layer._hover_paths.is_empty(), "悬停已访问节点时标出走过的路径")
	layer.set_hover_id(-1)
	_check(view.run.find_path_to(view.run.current_id) == [view.run.current_id], "悬停自己时不画路径")

	var first_act: int = view.run_state.act_index
	var carried_steps := maxf(view.run.extreme_steps - RunState.ACT_EXTREME_DROP, 0.0)
	_check(_boss_leave != null, "Boss 胜利后可以离开奖励结算")
	if _boss_leave != null:
		_boss_leave.pressed.emit()
	await _wait_transition(view)
	await process_frame
	_check(view.run_state.act_index == first_act + 1, "进入下一幕")
	_check(view.run.current_id == view.run.graph.start_id, "新一幕从起点开始")
	_check(view.run.get_visited_count() == 1, "新一幕只访问了起点")
	# 换幕不再归零：极端度保留并 -2 步；但离场后紧跟的一次性藏品可能立刻把人
	# 送进下一场战斗（+1 步）或原地重访（+0.25 步），所以用区间断言。
	var carried_ok: bool = (
		view.run.extreme_steps >= carried_steps - 0.01
		and view.run.extreme_steps <= carried_steps + 1.01
	)
	_check(carried_ok, "新一幕极端度应约为 %s 步，实为 %s 步" % [carried_steps, view.run.extreme_steps])

	view.queue_free()
	await process_frame
	_finish()


## 把当前地点处理到「回到地图且没面板」为止：打完战斗、离开结算、关掉地点面板。
func _wait_transition(view) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while view._battle_transitioning and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not view._battle_transitioning, "场景转场完成")


func _settle_location(view) -> void:
	var guard := 0
	while guard < 20:
		guard += 1
		await _wait_transition(view)
		if view._battle_layer != null:
			if _boss_leave != null:
				return
			await _resolve_battle(view)
			continue
		if view._panel_open:
			await _leave_panel(view)
			continue
		return


## 打赢当前战斗、领完奖励、离开结算。Boss 的结算界面留着最后再点离开。
func _resolve_battle(view) -> void:
	var copy := GameText.shared()
	var battle: BaseFight = view.run_state.fight_system
	_check(battle != null and not view.visible, "战斗直接进入模板")
	if battle == null:
		return
	# 收藏品奖励固定成指定的那个：一次性藏品里有的会直接把玩家传送到另一场
	# 战斗，那会让「结算之后还在地图上」这类断言随机失败。
	battle.collection_reward.mode = CollectionRewardConfig.Mode.SPECIFIED
	battle.collection_reward.specified = preload("res://collections/data/shrapnel_shell.tres")
	var node_id: int = view.run.current_id
	var is_boss: bool = view.run.graph.get_node_by_id(node_id).type == MapNode.Type.BOSS
	for enemy in battle.enemies:
		if is_instance_valid(enemy):
			enemy.health = 0
	battle._finish_if_decided()
	await process_frame  # finished is connected with CONNECT_DEFERRED.
	await _wait_transition(view)
	await process_frame
	var settlement = view._battle_layer.get_node_or_null("Settlement")
	_check(settlement != null, "胜利后进入奖励结算")
	if settlement == null:
		return
	var rewards = settlement.get_node("%Rewards")
	var gold_button := _find_reward(rewards, "物资")
	_check(gold_button != null, "结算里有物资奖励")
	if gold_button != null:
		var before: int = view.run_state.player.gold
		gold_button.pressed.emit()
		var after: int = view.run_state.player.gold
		gold_button.pressed.emit()
		_check(after > before and view.run_state.player.gold == after, "奖励只结算一次")
	var deck_size: int = view.run_state.player.get_deck_size()
	var card_button := _find_reward(rewards, "战术卡牌")
	if card_button != null:
		card_button.pressed.emit()
		await process_frame
		var card_popup = get_first_node_in_group("card_choice_popups")
		_check(card_popup != null, "胜利后打开卡牌三选一弹窗")
		if card_popup != null:
			var choices = card_popup.get_node("%Cards").get_children()
			_check(choices.size() == 3, "三选一弹窗展示三张牌")
			if not choices.is_empty():
				choices[0].pressed.emit()
				await process_frame
				await _confirm_acquisition()
				_check(view.run_state.player.get_deck_size() == deck_size + 1, "三选一奖励卡加入本局卡组")
				_check(not is_instance_valid(card_popup), "选牌后卡牌弹窗关闭")
	var item_button := _find_reward(rewards, "收藏品")
	if item_button != null:
		var previous_count: int = view.run_state.player.collectibles.size()
		item_button.pressed.emit()
		await process_frame
		await _confirm_acquisition()
		_check(view.run_state.player.collectibles.size() == previous_count + 1, "手记加入本局收藏")
	if is_boss:
		_boss_leave = settlement.get_node("%Leave")
		return
	settlement.get_node("%Leave").pressed.emit()
	await _wait_transition(view)
	await process_frame
	_check(not is_instance_valid(settlement), "离开结算后结算界面关闭")


## 藏品与卡牌都先弹「获取详情」，点了里面的「确认」才算真拿到。
func _confirm_acquisition() -> void:
	var details := get_first_node_in_group("acquisition_details")
	if details == null:
		return
	var confirm := details.find_child("Confirm", true, false) as Button
	if confirm != null:
		confirm.pressed.emit()
	await process_frame


## 结算界面里按栏目找奖励按钮（物资 / 战术卡牌 / 收藏品）。
func _find_reward(rewards: Node, category: String) -> Button:
	for child in rewards.get_children():
		if child is Button and child.has_node("Category") and (child.get_node("Category") as Label).text == category:
			return child
	return null


## 关掉当前地点面板：极端度提示和支援节点按最后一个按钮，内容面板直接关闭。
func _leave_panel(view) -> void:
	var node: MapNode = view.run.get_current_node()
	if node.enemy_group == null:
		var content: PackedScene = view.content_scenes.get(node.type)
		# 崩解度提示会先盖在内容前面（标题是阶段名），此时列表里还没有内容面板。
		var content_title := node.get_type_label()
		if content != null and view._panel_title.text == content_title:
			_check(_has_mounted_scene(view._choices, content.resource_path),
				"进入地点挂载已配置的内容场景（类型 %d）" % node.type)
		elif node.type == MapNode.Type.SUPPORT:
			_check(view._choices.get_child_count() > 0, "支援节点在面板里直接给卡")
	var last: Node = null
	if view._choices.get_child_count() > 0:
		last = view._choices.get_child(view._choices.get_child_count() - 1)
	if last is BaseButton:
		(last as BaseButton).pressed.emit()
	else:
		view._close_panel()
		if view.run.location_pending:
			view._finish_location()
	await process_frame



## 面板列表里是否挂了指定场景（内容面板可能被包在容器里）。
func _has_mounted_scene(root: Node, path: String) -> bool:
	for child in root.get_children():
		if child.scene_file_path == path:
			return true
		if _has_mounted_scene(child, path):
			return true
	return false


func _find_path(run: MapRun, from_id: int, to_id: int) -> Array[int]:
	var previous := {from_id: -1}
	var queue: Array[int] = [from_id]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		if current == to_id:
			break
		for neighbor_id in run.graph.get_node_by_id(current).neighbor_ids:
			if previous.has(neighbor_id):
				continue
			previous[neighbor_id] = current
			queue.append(neighbor_id)
	if not previous.has(to_id):
		return []
	var path: Array[int] = []
	var cursor := to_id
	while cursor != -1:
		path.push_front(cursor)
		cursor = previous[cursor]
	return path


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok - ", message)
	else:
		_failures += 1
		printerr("  FAIL - ", message)


func _finish() -> void:
	if _failures == 0:
		print("MAP VIEW SMOKE TEST PASSED")
		quit(0)
	else:
		printerr("MAP VIEW SMOKE TEST FAILED (%d)" % _failures)
		quit(1)
