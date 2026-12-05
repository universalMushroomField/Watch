class_name CollectibleCard
extends Control

@export var item: Collectible:
	set(value):
		item = value
		if is_node_ready():
			_refresh()

var picture: Sprite2D

func _ready() -> void:
	resized.connect(_fit)
	_refresh()

func _refresh() -> void:
	if picture != null:
		picture.free()
		picture = null
	if item == null:
		return
	if item.sprite_scene:
		picture = item.sprite_scene.instantiate() as Sprite2D
	else:
		picture = Sprite2D.new()
		picture.texture = item.icon
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(picture)
	tooltip_text = item.display_name
	_fit()

func _fit() -> void:
	if picture == null or picture.texture == null:
		return
	var extent := picture.texture.get_size()
	picture.scale = Vector2.ONE * minf(size.x / extent.x, size.y / extent.y)
	picture.position = (size * 0.5).round()
