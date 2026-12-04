class_name Collectible
extends Resource

## 卡面场景的根节点应继承 CollectibleCard。
@export var card_scene: PackedScene
@export var sprite_scene: PackedScene
@export var icon: Texture2D
@export_multiline var lore: String
@export var display_name: String
@export_multiline var description: String
@export_range(1, 10, 1, "or_greater") var level: int = 1
## 只在指定地图出现；-1 表示不限。使用 RunState.MapType 的整数值。
@export var required_map: int = -1
## 一次性藏品：获得后由地图层处理 use_action，并在使用后标记为已使用。
@export var one_shot: bool = false
## 一次性藏品的处理方式：random_battle / supply_list。
@export var use_action: StringName = &""
@export var bonuses: Array[CollectionBonus] = []
@export var effects: Array[CollectionTrigger] = []
