@tool
## 可在编辑器中配置的卡牌定义，同一份资源可在卡组中重复使用。
class_name CardData
extends Resource

## 卡牌类型，决定打出时是否向序列顶加入红或蓝符号。
## 枚举顺序与 `.tres` 里存的 `kind = 0/1/2` 绑定，不要调换。
enum Kind { RED, BLUE, SPECIAL }

## 卡牌标识。
@export var id: StringName
## 卡牌等级；「补给清单」等收藏品只从 2 级卡池抽取。
@export_range(1, 3, 1) var level: int = 1
## 界面上显示的卡牌名称。
@export var display_name: String:
	set(value):
		display_name = value
		emit_changed()
## 界面上显示的卡牌说明。
@export_multiline var description: String:
	set(value):
		description = value
		emit_changed()
## 卡面中间区域的插画；留空时卡面显示类型占位符号。
@export var art: Texture2D:
	set(value):
		art = value
		emit_changed()
## 这张牌所属的类型。
@export var kind: Kind = Kind.SPECIAL
## 出牌时消耗的连续子序列，按从序列顶到序列尾的方向填写。
@export var sequence_cost: Array[CardSequence.Symbol] = []
## 启用后费用只能从序列顶消耗。
@export var cost_at_top: bool = false
## 消耗后在原位置插入的符号。
@export var sequence_replacement: Array[CardSequence.Symbol] = []
## 结算时额外抽取的牌数。
@export var extra_draw: int = 0
## 启用后，卡牌打出并结算完效果后进入除外堆。
@export var exhaust_on_play: bool = false
## 打出时按数组顺序执行的卡牌效果。
@export var effects: Array[Effect] = []

func requires_target() -> bool:
	for effect in effects:
		if effect != null and effect.requires_target():
			return true
	return false
