class_name Collectible
extends Resource

## 卡面场景的根节点应继承 CollectibleCard。
@export var card_scene: PackedScene
@export var display_name: String
@export_multiline var description: String
@export_range(1, 10, 1, "or_greater") var level: int = 1
@export var bonuses: Array[CollectionBonus] = []
@export var effects: Array[CollectionTrigger] = []
