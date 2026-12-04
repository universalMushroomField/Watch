## 地图生成参数。
##
## 棋盘是六边形蜂巢：中间是 [member max_columns] × [member max_rows] 的完整
## 矩形，起点和 Boss 各占最左/最右一列。这两个值只是**上限**，不是目标值：
## 实际列数和行数由 [method HexLayout.fit] 按 [member board_size] 缩小，见
## [MapHexLayer.make_layout]。
##
## [member board_size] 是棋盘的世界尺寸，**不跟窗口大小走**：同一 seed 在任何
## 屏幕上都是同一张图。屏幕只影响相机怎么取景，不影响生成。
class_name MapConfig
extends Resource

const DEFAULT_COLUMNS := 4
const DEFAULT_ROWS := 4
const DEFAULT_HEX_RADIUS := 4.2

@export_group("Hex Board")
## 棋盘可以占用的世界尺寸（XZ）。布局只按它拟合，和窗口大小无关；
## 非正数时退回用地形网格的外框。默认值就是 16:9 窗口下原来拟合出来的那块
## （3×3 / R=4.2），固定下来以后窄屏也不会变成小一号的图。
@export var board_size: Vector2 = Vector2(64.0, 50.0)
## 地点总数，包含起点和 Boss。0 使用完整棋盘；正数最少生成两个地点。
@export_range(0, 256) var node_count: int = 0
## 中间区域的最大列数，由 [method HexLayout.fit] 按 [member board_size] 向下缩，不是目标值。
@export_range(2, 24) var max_columns: int = DEFAULT_COLUMNS
## 中间区域的最大行数，由 [method HexLayout.fit] 按 [member board_size] 向下缩，不是目标值。
@export_range(2, 12) var max_rows: int = DEFAULT_ROWS
## 六边形外接圆半径的目标值，单位与世界坐标一致。
@export var hex_radius: float = DEFAULT_HEX_RADIUS
## 六边形在平滑地表高度之上额外抬升的距离。
@export var hex_lift: float = 0.25
## 棋盘与地形边缘保留的空白，单位与世界坐标一致。
@export var board_margin: float = 0.5

@export_group("Node Types")
## 枢纽占位数量。
@export var hub_count: int = 2
@export var support_count: int = 1
## 精英战数量。
@export var elite_count: int = 2
## 商店数量。
@export var shop_count: int = 1
## 休息点数量。
@export var rest_count: int = 1
## 普通战斗被替换成未知事件的概率。
@export_range(0.0, 1.0) var event_ratio: float = 0.5
