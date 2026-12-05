class_name MapRun
extends RefCounted

## 第一次进入某个节点。
signal node_entered(node: MapNode)
## 目标地点不可达、位于当前位置或本幕已经结束。
signal node_travel_rejected(node_id: int)
## 崩解度变化。
signal decay_changed(ratio: float)
signal first_hub_activated(node: MapNode)

## 崩解度共六档。门槛每幕现算：走满「起点→Boss 最短步数的 2 倍」时刚好进最后一档，
## 中间的档在 0 到这一跨度之间均分。
const STAGE_COUNT := 6
const LAST_STAGE_MULTIPLIER := 2.0
const STAGE_NAMES := ["生境扩张", "菌核耐火化", "假性隐生化", "根系耗地化", "侵略性拟态", "自毁性利己"]

## 地图生成参数。
var config: MapConfig
## 当前幕的地图。
var graph: MapGraph
## 当前幕使用的六边形布局。
var layout: HexLayout
## 玩家当前所在节点编号。
var current_id: int = -1
var enemy_pool: EnemyPool
var encounter_rng := RandomNumberGenerator.new()
var debug_free_move := false
var extreme_steps := 0.0
var stage_changed := false
var location_pending := false
var _hub_support_used := false
var _visited_ids := {}
## 本幕各档崩解度的门槛步数，见 [method _build_stage_steps]。
var stage_steps: Array[int] = []


func _init(map_config: MapConfig, hex_layout: HexLayout) -> void:
	config = map_config
	layout = hex_layout


## 根据本幕种子重新生成地图，清空幕内探索记录。
func generate(act_seed: int) -> void:
	assert(layout != null, "创建地图前必须提供拟合后的棋盘布局。")
	load_graph(MapGenerator.new(config, layout).generate(act_seed), act_seed)


## 载入一张现成的地图（引导关的手写地图），清空幕内探索记录。
##
## 与 [method generate] 的区别只有地图来源：生成器的布局取决于视口宽高比，
## 同一个种子在不同窗口尺寸下会得到不同的图，因此需要教学固定内容时走这里。
func load_graph(prebuilt: MapGraph, act_seed: int) -> void:
	assert(prebuilt != null, "载入地图前必须提供地图图结构。")
	encounter_rng.seed = act_seed
	graph = prebuilt
	if layout != null:
		graph.layout = layout
	stage_steps = _build_stage_steps()
	_visited_ids.clear()
	extreme_steps = 0.0
	stage_changed = false
	location_pending = false
	_hub_support_used = false
	current_id = graph.start_id
	_mark_visited(current_id)
	get_current_node().finish_exploration()
	decay_changed.emit(get_decay_ratio())


## 当前所在节点。
func get_current_node() -> MapNode:
	return graph.get_node_by_id(current_id)


## 当前可以前往的节点：所有已探索节点的邻居（当前位置除外）。本幕结束后返回空数组。
func get_reachable_nodes() -> Array[MapNode]:
	var result: Array[MapNode] = []
	if graph == null or is_act_cleared():
		return result
	var seen := {}
	for visited_id in _visited_ids:
		var visited_node := graph.get_node_by_id(visited_id)
		if visited_node == null:
			continue
		for neighbor_id in visited_node.neighbor_ids:
			if seen.has(neighbor_id):
				continue
			var neighbor := graph.get_node_by_id(neighbor_id)
			if neighbor == null or neighbor.id == current_id:
				continue
			seen[neighbor_id] = true
			result.append(neighbor)
	return result


## 目标节点是否可以从某个已探索节点前往。允许重访其他已探索节点。
func can_travel_to(node_id: int) -> bool:
	if graph == null or is_act_cleared():
		return false
	var node := graph.get_node_by_id(node_id)
	if debug_free_move:
		return node != null and node.id != current_id
	if node == null or node.id == current_id:
		return false
	for visited_id in _visited_ids:
		var visited_node := graph.get_node_by_id(visited_id)
		if visited_node != null and visited_node.neighbor_ids.has(node_id):
			return true
	return false


## 从当前节点走到目标节点的最短路径（节点编号序列），找不到时返回空数组。
## 中间步骤只经过已探索节点；目标本身还没探索时，最后一步是从最近的已探索邻居跨过去。
func find_path_to(node_id: int) -> Array[int]:
	var result: Array[int] = []
	if graph == null or graph.get_node_by_id(current_id) == null or graph.get_node_by_id(node_id) == null:
		return result
	if node_id == current_id:
		result.append(current_id)
		return result

	var previous := {}
	var depth := {current_id: 0}
	var queue: Array[int] = [current_id]
	var head := 0
	while head < queue.size():
		var from_id := queue[head]
		head += 1
		var from := graph.get_node_by_id(from_id)
		if from == null:
			continue
		for neighbor_id in from.neighbor_ids:
			if depth.has(neighbor_id):
				continue
			var neighbor := graph.get_node_by_id(neighbor_id)
			if neighbor == null:
				continue
			if neighbor_id != node_id and not neighbor.visited:
				continue
			previous[neighbor_id] = from_id
			depth[neighbor_id] = depth[from_id] + 1
			if neighbor_id == node_id:
				head = queue.size()
				break
			queue.append(neighbor_id)

	if not depth.has(node_id):
		return result
	var step := node_id
	while true:
		result.push_front(step)
		if step == current_id:
			break
		step = previous[step]
	return result


## 移动到某个已探索节点的相邻节点。新节点会触发 node_entered 并提高崩解度。
func travel_to(node_id: int) -> bool:
	if not can_travel_to(node_id):
		node_travel_rejected.emit(node_id)
		return false
	var origin := get_current_node()
	var previous_stage := get_extreme_stage()
	current_id = node_id
	var node := graph.get_node_by_id(node_id)
	if node.type == MapNode.Type.SHOP:
		node.shop_state.erase("visit")
	location_pending = node.type in [MapNode.Type.SHOP, MapNode.Type.HUB, MapNode.Type.SUPPORT]
	if node.visited:
		if origin.type != MapNode.Type.HUB or node.type != MapNode.Type.HUB:
			extreme_steps += 0.25
		stage_changed = previous_stage != get_extreme_stage()
		decay_changed.emit(get_decay_ratio())
		return true
	_mark_visited(node_id)
	extreme_steps += 1
	stage_changed = previous_stage != get_extreme_stage()
	# 已经有敌群的节点（引导关手写地图、读档恢复）不再从池子里重新抽。
	if enemy_pool and node.enemy_group == null and node.type in [MapNode.Type.BATTLE, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		node.enemy_group = enemy_pool.choose(get_extreme_stage(), node.type, encounter_rng)
	node.support_available = node.type == MapNode.Type.SUPPORT
	if node.type == MapNode.Type.HUB and not _hub_support_used:
		node.support_available = true
		_hub_support_used = true
		first_hub_activated.emit(node)
	decay_changed.emit(get_decay_ratio())
	node_entered.emit(node)
	return true


## 支援的燃烧弹扫荡：不进入战斗，直接把一个未访问的非 Boss 战斗节点清剿为已探索。
func clear_battle_node(node_id: int) -> bool:
	if graph == null:
		return false
	var node := graph.get_node_by_id(node_id)
	if node == null or node.visited or node.type not in [MapNode.Type.BATTLE, MapNode.Type.ELITE]:
		return false
	_mark_visited(node_id)
	node.enemy_group = null
	node.special_marker = false
	node.finish_exploration()
	return true


## Boss 是否已经被访问，本幕是否已经结束。
func is_act_cleared() -> bool:
	var boss := graph.get_node_by_id(graph.boss_id) if graph != null else null
	return boss != null and boss.visited


## 已访问的节点数量。
func get_visited_count() -> int:
	return _visited_ids.size()


## 地图节点总数。
func get_total_node_count() -> int:
	return graph.get_node_count() if graph != null else 0


## 参与崩解度计算的已访问节点数，起点不计入。
func get_decay_visited_count() -> int:
	var count := get_visited_count()
	if graph != null and _visited_ids.has(graph.start_id):
		count -= 1
	return maxi(count, 0)


## 参与崩解度计算的节点总数，起点不计入。
func get_decay_total_count() -> int:
	return maxi(get_total_node_count() - 1, 0)


func get_extreme_stage() -> int:
	if stage_steps.is_empty():
		return 0
	return stage_steps.bsearch(extreme_steps, false) - 1


## 第 [param index] 档的门槛步数；超出范围时夹到两端。
func get_stage_step(index: int) -> int:
	if stage_steps.is_empty():
		return 0
	return stage_steps[clampi(index, 0, stage_steps.size() - 1)]


## 最后一档的门槛步数，也是进度条满格对应的步数。
func get_stage_span() -> float:
	if stage_steps.is_empty():
		return 1.0
	return maxf(float(stage_steps.back()), 1.0)


func get_decay_ratio() -> float:
	return minf(float(extreme_steps) / get_stage_span(), 1.0)


## 六档均分「起点→Boss 最短步数 × 2」：最短 5 步 → [0,2,4,6,8,10]，
## 最短 7 步 → [0,3,6,8,11,14]。这样绕到两倍路程时才满档，直冲 Boss 停在第 2~3 档。
func _build_stage_steps() -> Array[int]:
	var shortest := 1
	if graph != null:
		shortest = maxi(graph.shortest_hops(graph.start_id, graph.boss_id), 1)
	var span := float(shortest) * LAST_STAGE_MULTIPLIER
	var steps: Array[int] = []
	for index in STAGE_COUNT:
		steps.append(roundi(span * float(index) / float(STAGE_COUNT - 1)))
	steps[0] = 0
	return steps


func _mark_visited(node_id: int) -> void:
	if node_id < 0:
		return
	_visited_ids[node_id] = true
	var node := graph.get_node_by_id(node_id)
	if node != null:
		node.visited = true


## 序列化为存档字典。敌群池按资源路径保存；遭遇 RNG 同时保存 seed 与 state，
## 读档后继续抽敌群不会跳回序列开头。
func to_dict() -> Dictionary:
	return {
		"config": config.resource_path if config != null else "",
		"current_id": current_id,
		"extreme_steps": extreme_steps,
		"location_pending": location_pending,
		"hub_support_used": _hub_support_used,
		"visited_ids": _visited_ids.keys(),
		"enemy_pool": enemy_pool.resource_path if enemy_pool != null else "",
		"rng_seed": str(encounter_rng.seed),
		"rng_state": str(encounter_rng.state),
		"graph": graph.to_dict() if graph != null else {},
	}


static func from_dict(data: Dictionary) -> MapRun:
	var graph_data: Dictionary = data.get("graph", {})
	var graph := MapGraph.from_dict(graph_data)
	if graph.nodes.is_empty():
		return null
	var config_path := String(data.get("config", ""))
	var config: MapConfig = null
	if not config_path.is_empty():
		config = load(config_path) as MapConfig
	if config == null:
		config = MapConfig.new()
	var run := MapRun.new(config, graph.layout)
	run.graph = graph
	run.current_id = int(data.get("current_id", -1))
	if graph.get_node_by_id(run.current_id) == null:
		return null
	var start := graph.get_node_by_id(graph.start_id)
	if start != null:
		start.type = MapNode.Type.START
	run.location_pending = data.get("location_pending", run.get_current_node().type in [MapNode.Type.SHOP, MapNode.Type.HUB, MapNode.Type.SUPPORT])
	run.extreme_steps = maxf(float(data.get("extreme_steps", 0)), 0.0)
	run._hub_support_used = bool(data.get("hub_support_used", false))
	run._visited_ids.clear()
	for node_id in data.get("visited_ids", []):
		var visited_id := int(node_id)
		run._visited_ids[visited_id] = true
		var visited_node := graph.get_node_by_id(visited_id)
		if visited_node != null:
			visited_node.visited = true
	if not data.has("location_pending") and run._hub_support_used:
		for id in run._visited_ids:
			var old_node := graph.get_node_by_id(id)
			if old_node != null and old_node.type == MapNode.Type.HUB:
				old_node.support_available = true
				break
	var pool_path := String(data.get("enemy_pool", ""))
	if not pool_path.is_empty():
		run.enemy_pool = load(pool_path) as EnemyPool
	run.encounter_rng.seed = int(data.get("rng_seed", 0))
	run.encounter_rng.state = int(data.get("rng_state", 0))
	return run
