## 地图蜂巢顶点上的一个地点。
class_name MapNode
extends RefCounted

var support_available := false
## 支援节点/首个枢纽可用的支援选择次数与已用次数。
var support_choices := 1
var support_choices_used := 0
var shop_state := {}
var enemy_group: EnemyGroup

## 地点类型。
enum Type {
	START,
	BATTLE,
	ELITE,
	EVENT,
	SHOP = 5,
	REST,
	BOSS,
	HUB,
	EXPLORED,
	SUPPORT,
}

const TYPE_LABELS := {
	Type.START: "起点",
	Type.SUPPORT: "支援",
	Type.BATTLE: "战斗",
	Type.ELITE: "精英战斗",
	Type.EVENT: "未知事件",
	Type.SHOP: "商店",
	Type.REST: "休息点",
	Type.BOSS: "本幕 Boss",
	Type.HUB: "枢纽",
	Type.EXPLORED: "已探索",
}

const TYPE_SHORT_LABELS := {
	Type.START: "起",
	Type.SUPPORT: "援",
	Type.BATTLE: "战",
	Type.ELITE: "精",
	Type.EVENT: "事",
	Type.SHOP: "商",
	Type.REST: "息",
	Type.BOSS: "Boss",
	Type.HUB: "枢",
	Type.EXPLORED: "",
}

## 节点编号，在一张图内唯一。
var id: int
## 地点类型。
var type: Type
## 蜂巢顶点的横向整数坐标。
var column: int
## 蜂巢顶点的纵向整数坐标。
var row: int
## 蜂巢顶点的整数坐标。
var vertex: Vector2i
## 相邻地点的编号。
var neighbor_ids: Array[int] = []
## 是否已经被玩家访问过。
var visited: bool = false
## 「无用密钥」标记：进入该节点时获得两件随机收藏品。
var special_marker := false


func _init(
		node_id: int = -1,
		node_type: Type = Type.BATTLE,
		node_column: int = 0,
		node_row: int = 0,
) -> void:
	id = node_id
	type = node_type
	column = node_column
	row = node_row


func has_repeatable_content() -> bool:
	return type in [Type.SHOP, Type.HUB]


func finish_exploration() -> void:
	if visited and type != Type.START and not support_available and not has_repeatable_content():
		type = Type.EXPLORED
		enemy_group = null


## 类型的中文名称。
func get_type_label() -> String:
	return TYPE_LABELS.get(type, "未知")


## 绘制在六边形上的短标签。
func get_short_label() -> String:
	return TYPE_SHORT_LABELS.get(type, "?")


## 该地点是否会进入战斗。
func is_combat() -> bool:
	return type == Type.BATTLE or type == Type.ELITE or type == Type.BOSS


## 序列化为存档字典。敌群在运行时从池里 duplicate 出来，没有资源路径，
## 因此按字段保存，读档时重建一份等价的 [EnemyGroup]。
func to_dict() -> Dictionary:
	return {
		"id": id,
		"type": int(type),
		"column": column,
		"row": row,
		"vertex": [vertex.x, vertex.y],
		"neighbor_ids": neighbor_ids.duplicate(),
		"visited": visited,
		"special_marker": special_marker,
		"support_available": support_available,
		"support_choices": support_choices,
		"support_choices_used": support_choices_used,
		"shop_state": shop_state.duplicate(true),
		"enemy_group": _enemy_group_to_dict(),
	}


static func from_dict(data: Dictionary) -> MapNode:
	var node := MapNode.new()
	node.id = int(data.get("id", -1))
	node.type = int(data.get("type", Type.BATTLE))
	node.column = int(data.get("column", 0))
	node.row = int(data.get("row", 0))
	var vertex_data = data.get("vertex", [])
	if vertex_data is Array and vertex_data.size() >= 2:
		node.vertex = Vector2i(int(vertex_data[0]), int(vertex_data[1]))
	node.support_available = bool(data.get("support_available", false))
	node.support_choices = maxi(int(data.get("support_choices", 1)), 1)
	node.support_choices_used = maxi(int(data.get("support_choices_used", 0)), 0)
	node.shop_state = data.get("shop_state", {}).duplicate(true)
	node.visited = bool(data.get("visited", false))
	node.special_marker = bool(data.get("special_marker", false))
	node.neighbor_ids.clear()
	for neighbor_id in data.get("neighbor_ids", []):
		node.neighbor_ids.append(int(neighbor_id))
	node.enemy_group = _enemy_group_from_dict(data.get("enemy_group", {}))
	return node


func _enemy_group_to_dict() -> Dictionary:
	if enemy_group == null:
		return {}
	var paths: Array[String] = []
	for scene in enemy_group.enemies:
		paths.append(scene.resource_path if scene != null else "")
	return {
		"difficulty": enemy_group.difficulty,
		"attack_budget": enemy_group.attack_budget,
		"armor_budget": enemy_group.armor_budget,
		"enemies": paths,
	}


static func _enemy_group_from_dict(data: Dictionary) -> EnemyGroup:
	if data.is_empty():
		return null
	var group := EnemyGroup.new()
	group.difficulty = int(data.get("difficulty", 0))
	group.attack_budget = int(data.get("attack_budget", 0))
	group.armor_budget = int(data.get("armor_budget", 0))
	for path in data.get("enemies", []):
		var scene := load(String(path)) as PackedScene
		if scene != null:
			group.enemies.append(scene)
		else:
			push_warning("读档时找不到敌人场景：%s" % path)
	return group
