class_name Collectible
extends Resource

## 卡面场景的根节点应继承 CollectibleCard。
@export var card_scene: PackedScene
@export var sprite_scene: PackedScene
@export var icon: Texture2D
@export_multiline var lore: String
@export var display_name: String
@export_multiline var description: String
## 藏品档位，同时决定它在候选里出现的权重（1/2/3 级 = 55/35/10）。
@export_range(1, 3, 1) var level: int = 1
## 只在指定地图出现；-1 表示不限。使用 RunState.MapType 的整数值。
@export var required_map: int = -1
## 一次性藏品：拿到后先留在背包里，由玩家在地图上点图标使用，用完标记为已使用。
@export var one_shot: bool = false
## 一次性藏品的处理方式：random_battle / supply_list / useless_key。
@export var use_action: StringName = &""
## 这件藏品能否在战斗中使用。现有一次性藏品的动作都作用于地图节点
## （传送进战斗、清剿节点、抽卡），战斗中点了没有意义，所以默认关闭：
## 战斗界面照样显示「使用」按钮，但按不动，详情里写明只能在探索地图上使用。
@export var battle_usable: bool = false
## 使用档位上限（1 = 不分档）。大于 1 的一次性藏品会在拾取时掷出实例档位，
## 档位决定使用强度（例如染血卷轴 2 级起可以自选落点）。
@export_range(1, 3, 1) var use_levels: int = 1
## 各档位的说明，索引 0 对应 1 级；留空或空串的档位沿用 [member description]。
@export var level_notes: Array[String] = []
@export var bonuses: Array[CollectionBonus] = []
@export var effects: Array[CollectionTrigger] = []


## 界面上显示的名称，2 级以上带等级后缀。
func face_name() -> String:
	return display_name + CardText.level_suffix(level)


## 悬停提示：名称 + 完整说明。
func tooltip() -> String:
	return face_name() + "\n" + description


## 指定档位下的说明：优先用 [member level_notes]，否则退回 [member description]。
func description_at(level: int) -> String:
	var index := level - 1
	if index >= 0 and index < level_notes.size() and not level_notes[index].is_empty():
		return level_notes[index]
	return description
