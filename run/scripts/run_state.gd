## 单局管理器类，持有种子、地图、玩家等等。
##
## 这个节点是一局游戏的根：它从 [SeedGenerator] 取本局种子，创建 [MapRun] 和
## [RunPlayerState]，地图视图只负责显示它。后续接入战斗时，在这里切换
## [member fight_system] 与地图视图的可见性即可。
##
## 随机数约定：所有子系统的种子都从 [member run_seed] 派生，不要直接使用时间或
## 自建随机源；这样同一个种子 + 同一串操作可以复现整局。
class_name RunState
extends Node2D

signal act_started(act_index: int, graph: MapGraph)
signal act_completed(act_index: int, decay_ratio: float)

enum MapType { 百人斩, 喉舌 }
const REGION_BACKDROPS := {
	MapType.百人斩: preload("res://public/art/watch/blade-yard.png"),
	MapType.喉舌: preload("res://public/art/watch/echo-marsh.png"),
}
const BATTLE_BACKDROPS := {
	"百人斩_normal_early": preload("res://public/art/backgrounds/bg_village_burn.png"),
	"百人斩_normal_late": preload("res://public/art/backgrounds/bg_collapsed_street.png"),
	"百人斩_elite": preload("res://public/art/backgrounds/bg_snow_tower.png"),
	"百人斩_boss": preload("res://public/art/backgrounds/bg_ward.png"),
	"喉舌_normal_early": preload("res://public/art/backgrounds/bg_nest_gate.png"),
	"喉舌_normal_late": preload("res://public/art/backgrounds/bg_nest_core.png"),
	"喉舌_elite": preload("res://public/art/backgrounds/bg_nest_core.png"),
	"喉舌_boss": preload("res://public/art/backgrounds/bg_nest_core.png"),
}
const POOLS := [preload("res://fight/encounters/executioner.tres"), preload("res://fight/encounters/mouthpiece.tres")]
var region_order := MapType.values()
var map_type: MapType
var battle_pending := false
## 燃烧支援：下一场战斗开始时敌方失去一半生命。
var fire_support_pending := false
var completed := false
var act_index := 0

## 存档结构版本，读档时用来做兼容迁移。
const SAVE_VERSION := 1
## 进入下一幕后极端度不归零，而是减去这么多步（最低 0）。
const ACT_EXTREME_DROP := 2.0

## 本局种子。为 0 时在初始化阶段从 SeedGenerator 取当前单局种子。
@export var run_seed: int = 0
## 为真时这一局是引导关：首幕使用手写教学地图，全程不写档、不计统计。
@export var tutorial := false
## 地图生成参数，留空时使用默认配置。
@export var map_config: MapConfig = preload("res://map/res/data/map_config.tres")
const DEFAULT_CHARACTER := preload("res://character/templates/character_a.tscn")
### 战斗场景，根据实际战斗节点提供
var fight_system: BaseFight
### 玩家角色，存在时优先使用它自己的卡组，由单局开始后角色选择后提供
var player_character: CharacterSelectable
## 没有实例化角色时记录默认角色路径，保证存档仍能恢复角色。
var character_scene_path := ""
## 只有从主菜单开始或读档恢复的单局才允许自动保存；直接 F6 调试场景不写档。
var allow_autosave := false

## 当前这一局的地图进度。
var map: MapRun
## 当前玩家的局内状态（生命、活性晶珀、卡组）。
var backpack: RunBackpack
var bonus_applier: CollectionBonusApplier
var effect_relay: CollectionEffectRelay
var collection_pool: CollectionPool
var player: RunPlayerState


func _ready() -> void:
	prepare()
	if tutorial:
		# 地图由子节点 MapView 在自己的 ready 里创建，等整棵树就绪后再挂引导。
		_start_tutorial.call_deferred()


## 挂上引导关的步骤驱动。
func _start_tutorial() -> void:
	var director := TutorialDirector.new()
	director.name = "TutorialDirector"
	director.run_state = self
	add_child(director)


## 子视图先于单局根节点 ready；两种入口均可安全初始化。
func prepare() -> void:
	_ensure_seed()
	if map_config == null:
		map_config = MapConfig.new()


## 初始化单局：用本局种子和给定棋盘布局创建地图。
## [param layout] 由地图视图根据地形和相机可视范围拟合。
func create_map(layout: HexLayout) -> MapRun:
	if layout == null:
		push_error("创建地图前必须提供拟合后的棋盘布局。")
		return null
	prepare()
	if player == null:
		var character := player_character
		if character == null:
			character_scene_path = DEFAULT_CHARACTER.resource_path
			character = DEFAULT_CHARACTER.instantiate() as CharacterSelectable
		player = RunPlayerState.new(character.health, character.starting_amber, character.deck)
		if player_character == null:
			character.free()
		_install_services(true)
	if map == null:
		var rng := _create_rng(&"region_order")
		for i in range(region_order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var previous: int = region_order[i]
			region_order[i] = region_order[j]
			region_order[j] = previous
		map = MapRun.new(map_config, layout)
		_generate_act()
	return map


func advance_act() -> void:
	if map == null or completed:
		return
	act_completed.emit(act_index, map.get_decay_ratio())
	if act_index == region_order.size() - 1:
		completed = true
		return
	var carried_steps := maxf(map.extreme_steps - ACT_EXTREME_DROP, 0.0)
	act_index += 1
	_generate_act(carried_steps)


func _region_seed() -> int:
	return run_seed + act_index * 7919


func encounter_seed() -> int:
	return _region_seed() + map.current_id


## 在战斗节点入树前绑定本次遭遇及单局玩家状态。
## 按区域、节点类型与极端度阶段选择战斗背景。
func battle_backdrop_for(node: MapNode) -> Texture2D:
	var is_boss := node != null and node.type == MapNode.Type.BOSS
	var is_elite := node != null and node.type == MapNode.Type.ELITE
	var stage := map.get_extreme_stage() if map != null else 0
	if map_type == MapType.百人斩:
		if is_boss:
			return BATTLE_BACKDROPS["百人斩_boss"]
		if is_elite:
			return BATTLE_BACKDROPS["百人斩_elite"]
		return BATTLE_BACKDROPS["百人斩_normal_early" if stage <= 1 else "百人斩_normal_late"]
	if is_boss or is_elite:
		return BATTLE_BACKDROPS["喉舌_boss" if is_boss else "喉舌_elite"]
	return BATTLE_BACKDROPS["喉舌_normal_early" if stage <= 2 else "喉舌_normal_late"]


func prepare_battle(battle: BaseFight) -> void:
	battle.collection_backpack = backpack
	battle.set_backdrop(battle_backdrop_for(map.get_current_node()))
	battle.set_ground_region(map_type == MapType.喉舌)
	battle.load_group(map.get_current_node().enemy_group)
	battle.fire_support_pending = fire_support_pending
	fire_support_pending = false
	effect_relay.attach(backpack, battle)
	battle.player_character.health = player.health
	battle.player_character.deck = player.deck
	# 把收藏品的永久数值与「钙化菌体」的下一战加成复制到战斗角色。
	battle.player_character.damage_bonus = player.battle_power + player.next_battle_damage_bonus
	battle.player_character.armor_bonus = player.logistics_power
	battle.player_character.armored_damage_bonus = player.armored_damage_bonus
	battle.player_character.intent_damage_delta = player.intent_damage_delta
	battle.player_character.intent_armor_delta = player.intent_armor_delta
	player.next_battle_damage_bonus = 0
	fight_system = battle


func finish_battle(battle: BaseFight) -> void:
	var victory := battle.player_character.health > 0
	player.health = maxi(0, battle.player_character.health)
	if victory:
		player.record_battle_won()
		player.heal(player.post_battle_heal)
	fight_system = null


func _generate_act(carried_extreme: float = 0.0) -> void:
	map_type = region_order[act_index]
	map.enemy_pool = POOLS[map_type]
	if collection_pool != null:
		collection_pool.current_map_type = int(map_type)
	if tutorial and act_index == 0:
		map.load_graph(TutorialMap.build(map.layout), get_act_seed())
	else:
		map.generate(get_act_seed())
	# load_graph() 会清零极端度；换幕时把上一幕扣掉 2 步后的值接回来。
	map.extreme_steps = carried_extreme
	map.decay_changed.emit(map.get_decay_ratio())
	act_started.emit(act_index, map.graph)


## 第 [param for_act] 幕的地图种子；传 -1 表示当前幕。
func get_act_seed(for_act: int = -1) -> int:
	var index := act_index if for_act < 0 else for_act
	return _derive_indexed(&"act", index)


## 当前幕某个节点的奖励种子。节点编号每幕都会重复，所以把幕序号也混进去。
func get_reward_seed(node_id: int) -> int:
	var generator := _seed_generator()
	if generator != null:
		return int(generator.derive_seed(run_seed, StringName("reward/%d/%d" % [act_index, node_id])))
	var value := absi(hash("%d|reward/%d/%d" % [run_seed, act_index, node_id]))
	return value if value != 0 else 1


## 从存档读取单局。支持完整的 SaveManager 文件，也支持只有 run 段的字典文件。
func load_run(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return false
	return from_dict(extract_run_data(parsed))


static func extract_run_data(data: Dictionary) -> Dictionary:
	var entry: Variant = data
	if data.has("slots"):
		var slots: Variant = data["slots"]
		if not slots is Dictionary:
			return {}
		entry = slots.get("auto", {})
	if not entry is Dictionary:
		return {}
	var snapshot: Variant = entry.get("run", entry)
	return snapshot if snapshot is Dictionary and snapshot.has("map") else {}


## 序列化单局。收集品以资源路径保存，读档后恢复持有与已使用状态；永久加成随玩家状态保存。
func to_dict() -> Dictionary:
	var character_path := character_scene_path
	if player_character != null and not player_character.scene_file_path.is_empty():
		character_path = player_character.scene_file_path
	var order: Array[int] = []
	for value in region_order:
		order.append(int(value))
	return {
		"version": SAVE_VERSION,
		"run_seed": run_seed,
		"act_index": act_index,
		"completed": completed,
		"battle_pending": battle_pending,
		"fire_support_pending": fire_support_pending,
		"map_type": int(map_type),
		"region_order": order,
		"character_scene": character_path,
		"player": player.to_dict() if player != null else {},
		"map": map.to_dict() if map != null else {},
		"collectibles": _collectible_paths(backpack.items if backpack != null else []),
		"used_collectibles": _collectible_paths(backpack.used.keys() if backpack != null else []),
		"collectible_levels": backpack.level_entries() if backpack != null else [],
	}


## 从 [method to_dict] 的结果恢复单局。返回是否恢复出了可玩的地图。
func from_dict(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	run_seed = maxi(int(data.get("run_seed", run_seed)), 1)
	act_index = clampi(int(data.get("act_index", 0)), 0, MapType.values().size() - 1)
	battle_pending = bool(data.get("battle_pending", false))
	fire_support_pending = bool(data.get("fire_support_pending", false))
	completed = bool(data.get("completed", false))
	map_type = int(data.get("map_type", 0))
	region_order.clear()
	for value in data.get("region_order", MapType.values()):
		if int(value) in MapType.values() and not region_order.has(int(value)):
			region_order.append(int(value))
	if region_order.size() != 2:
		region_order = MapType.values()
	if region_order.has(map_type):
		act_index = region_order.find(map_type)
	else:
		map_type = region_order[act_index]
	_restore_character(String(data.get("character_scene", "")))
	player = RunPlayerState.from_dict(data.get("player", {}))
	_install_services(false)
	_restore_collectibles(data)
	if collection_pool != null:
		collection_pool.current_map_type = int(map_type)
	var map_data: Dictionary = data.get("map", {})
	if map_data.is_empty():
		map = null
		return false
	map = MapRun.from_dict(map_data)
	if map == null or map.graph == null:
		map = null
		return false
	map.enemy_pool = POOLS[map_type]
	if map.config != null:
		map_config = map.config
	# 旧版本在 Boss 结算后、推进下一幕前写过档。读到这种死档时补推进一幕。
	if map.current_id == map.graph.boss_id and not battle_pending and not completed:
		if act_index < region_order.size() - 1:
			advance_act()
	return true


func _collectible_paths(items: Array) -> Array[String]:
	var paths: Array[String] = []
	for item in items:
		if item != null and not item.resource_path.is_empty() and not paths.has(item.resource_path):
			paths.append(item.resource_path)
	return paths


## 读档后恢复背包中的藏品。直接写入 items/used，不重新触发 acquired，
## 避免把已经写入玩家属性的收藏品加成再叠加一次。
func _restore_collectibles(data: Dictionary) -> void:
	if backpack == null:
		return
	backpack.items.clear()
	backpack.used.clear()
	backpack.levels.clear()
	for path in data.get("collectibles", []):
		var item := load(String(path)) as Collectible
		if item != null and not backpack.items.has(item):
			backpack.items.append(item)
	for path in data.get("used_collectibles", []):
		var item := load(String(path)) as Collectible
		if item != null:
			backpack.used[item] = true
	backpack.restore_levels(data.get("collectible_levels", []))


## 确保本局种子已经确定：优先用场景里指定的值，否则取全局种子生成器。
func _ensure_seed() -> void:
	if run_seed != 0:
		return
	var generator := _seed_generator()
	if generator != null:
		run_seed = int(generator.get("run_seed"))
	if run_seed == 0:
		run_seed = int(Time.get_unix_time_from_system())


func _derive_indexed(domain: StringName, index: int) -> int:
	var generator := _seed_generator()
	if generator != null:
		return int(generator.derive_indexed_seed(run_seed, domain, index))
	var value := absi(hash("%d|%s/%d" % [run_seed, domain, index]))
	return value if value != 0 else 1


func _create_rng(domain: StringName) -> RandomNumberGenerator:
	var generator := _seed_generator()
	if generator != null:
		return generator.create_derived_rng(run_seed, domain)
	var rng := RandomNumberGenerator.new()
	rng.seed = _derive_indexed(domain, 0)
	return rng


## 取 SeedGenerator。单局节点在测试或读档时可能还没进入场景树，此时从主循环的
## 根节点取，避免绝对路径 get_node 报错。
func _seed_generator() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/SeedGenerator")
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("SeedGenerator")
	return null


func _exit_tree() -> void:
	if CardText.bonus_provider.get_object() == self:
		CardText.bonus_provider = Callable()


## 卡面说明要算进去的加成：战斗中读当前角色（含藏品给的临时加成），
## 地图上读玩家身上的永久数值，与 [method prepare_battle] 复制的那套保持一致。
func card_bonus_context() -> Dictionary:
	var character = fight_system.player_character if fight_system != null else null
	if is_instance_valid(character):
		return {
			&"damage_bonus": character.damage_bonus,
			&"armor_bonus": character.armor_bonus,
			&"armored_damage_bonus": character.armored_damage_bonus,
		}
	if player == null:
		return {}
	return {
		&"damage_bonus": player.battle_power + player.next_battle_damage_bonus,
		&"armor_bonus": player.logistics_power,
		&"armored_damage_bonus": player.armored_damage_bonus,
	}


## 创建背包、收集品服务和加成应用器。读档时立即挂载；地图视图初始化时延迟挂载，
## 避免在父节点还在设置子节点时 add_child。
func _install_services(defer: bool) -> void:
	if backpack == null:
		backpack = RunBackpack.new()
	if collection_pool == null:
		collection_pool = CollectionPool.new()
		if tutorial:
			collection_pool.catalog.clear()
	if effect_relay == null:
		effect_relay = CollectionEffectRelay.new()
	if bonus_applier == null:
		bonus_applier = CollectionBonusApplier.new()
	backpack.gold = player.gold if player != null else 0
	if player != null:
		player.backpack = backpack
		CardText.bonus_provider = card_bonus_context
	collection_pool.backpack = backpack
	if player != null:
		bonus_applier.bind(backpack, player)
	for service in [backpack, bonus_applier, effect_relay, collection_pool]:
		if service.get_parent() != null:
			continue
		if defer:
			add_child.call_deferred(service, true)
		else:
			add_child(service)


func _restore_character(path: String) -> void:
	character_scene_path = path
	if player_character != null or path.is_empty():
		return
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("读档时找不到角色场景：%s" % path)
		return
	player_character = scene.instantiate() as CharacterSelectable
	if player_character == null:
		return
	if player_character.sprite != null:
		player_character.sprite.hide()
	add_child(player_character)
