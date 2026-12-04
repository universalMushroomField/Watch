## 引导关使用的手写地图。
##
## 不走 [MapGenerator]：生成器的布局由视口宽高比拟合，同一个种子在不同窗口尺寸
## 下会得到不同的图，没法保证引导关里一定是「一场单敌、一场双敌」。这里直接给出
## 三节点直线，敌群也预先挂在节点上，[method MapRun.travel_to] 不会覆盖它们。
class_name TutorialMap
extends RefCounted

## 第 1 场：单个「储藏体（弱化）」6 血。只用来看敌人意图、出牌和结束回合。
const FIRST_GROUP := preload("res://tutorial/encounters/first_battle.tres")
## 第 2 场：两个敌人（尖足体 + 拟态虫）。用来教目标选择和护甲。
const SECOND_GROUP := preload("res://tutorial/encounters/second_battle.tres")

## 相邻两个地点的顶点横向间距。顶点坐标每 2 个单位对应一个六边形半径。
## 一个单位约 193 像素宽，取 2 时三个地点分别落在屏幕横向 1/4、1/2、3/4 附近，
## 全都在 1920 的视野里；取 4 会把第三个地点推到屏幕外（实测 x≈2033）。
const VERTEX_STEP := 2


## 生成引导关地图：起点 → 第一战 → 第二战。
static func build(layout: HexLayout) -> MapGraph:
	var graph := MapGraph.new()
	graph.layout = layout
	var start := _add(graph, MapNode.Type.START, 0, 1)
	var first := _add(graph, MapNode.Type.BATTLE, 1, 1 + VERTEX_STEP)
	var second := _add(graph, MapNode.Type.BATTLE, 2, 1 + VERTEX_STEP * 2)
	first.enemy_group = FIRST_GROUP.duplicate()
	second.enemy_group = SECOND_GROUP.duplicate()
	graph.link(start.id, first.id)
	graph.link(first.id, second.id)
	return graph


static func _add(graph: MapGraph, node_type: MapNode.Type, column: int, vertex_x: int) -> MapNode:
	var node := graph.add_node(node_type, column, vertex_x)
	node.vertex = Vector2i(vertex_x, 1)
	return node
