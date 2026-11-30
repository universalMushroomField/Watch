class_name CollectibleCard
extends PanelContainer

@export var item: Collectible:
	set(value):
		item = value
		if is_node_ready():
			_refresh()

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	if item != null:
		$Text.text = "等级 %d\n%s\n\n%s" % [item.level, item.display_name, item.description]
