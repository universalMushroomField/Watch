## 单局管理器类，持有种子、地图、玩家等等。
##
## 这个节点是一局游戏的根：它从 [SeedGenerator] 取本局种子，创建 [MapRun] 和
## [RunPlayerState]，地图视图只负责显示它。后续接入战斗时，在这里切换
## [member fight_system] 与地图视图的可见性即可。
class_name RunState
extends Node2D

signal act_started(act_index: int, graph: MapGraph)
signal act_completed(act_index: int, decay_ratio: float)

enum MapType { 百人斩, 喉舌, 防疫官 }
const POOLS := [preload("res://fight/encounters/executioner.tres"), preload("res://fight/encounters/mouthpiece.tres"), preload("res://fight/encounters/officer.tres")]
var region_order := MapType.values()
var map_type: MapType
var completed := false
var act_index := 0

## 本局种子。为 0 时在初始化阶段从 SeedGenerator 取当前单局种子。
@export var run_seed: int = 0
## 地图生成参数，留空时使用默认配置。
@export var map_config: MapConfig = preload("res://map/res/data/map_config.tres")
const DEFAULT_CHARACTER := preload("res://character/templates/character_a.tscn")
### 战斗场景，根据实际战斗节点提供
var fight_system: BaseFight
### 玩家角色，存在时优先使用它自己的卡组，由单局开始后角色选择后提供
var player_character: CharacterSelectable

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
			character = DEFAULT_CHARACTER.instantiate() as CharacterSelectable
		player = RunPlayerState.new(character.health, character.starting_amber, character.deck)
		if player_character == null:
			character.free()
		backpack = RunBackpack.new()
		collection_pool = CollectionPool.new()
		effect_relay = CollectionEffectRelay.new()
		bonus_applier = CollectionBonusApplier.new()
		backpack.gold = player.gold
		player.backpack = backpack
		# create_map() 会在子视图的 _ready() 里被调用，此时本节点还在初始化子节点，
		# 不能同步 add_child()，否则会报 "Parent node is busy setting up children"。
		for service in [backpack, bonus_applier, effect_relay, collection_pool]:
			add_child.call_deferred(service, true)
		collection_pool.backpack = backpack
		bonus_applier.bind(backpack, player)
	if map == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = run_seed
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
	act_index += 1
	_generate_act()


func _generate_act() -> void:
	map_type = region_order[act_index]
	map.enemy_pool = POOLS[map_type]
	map.generate(run_seed + act_index * 7919)
	act_started.emit(act_index, map.graph)


## 从存档读取单局。存档格式未定，先保留入口。
func load_run(_path: String) -> bool:
	return false


## 确保本局种子已经确定：优先用场景里指定的值，否则取全局种子生成器。
func _ensure_seed() -> void:
	if run_seed != 0:
		return
	var generator := get_node_or_null("/root/SeedGenerator")
	if generator != null:
		run_seed = int(generator.get("run_seed"))
	if run_seed == 0:
		run_seed = int(Time.get_unix_time_from_system())
