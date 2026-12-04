## 战斗/地图共用的已获得藏品栏：横向排列藏品 sprite，悬停发光上移，点击查看详情。
class_name CollectionBar
extends HBoxContainer

const PRODUCT_BUTTON := preload("res://shop/scripts/product_button.gd")
const ACQUISITION_DETAIL := preload("res://ui/rewards/acquisition_detail.gd")

var _backpack: RunBackpack


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_PASS


## 绑定本局背包；重复绑定同一背包不会重复连接信号。
func bind(backpack: RunBackpack) -> void:
	if _backpack == backpack:
		_refresh()
		return
	if _backpack != null and _backpack.acquired.is_connected(_on_acquired):
		_backpack.acquired.disconnect(_on_acquired)
	_backpack = backpack
	if _backpack != null:
		_backpack.acquired.connect(_on_acquired)
	_refresh()


func _on_acquired(_item: Collectible) -> void:
	_refresh()


func _refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _backpack == null or _backpack.items.is_empty():
		visible = false
		return
	visible = true
	for item in _backpack.items:
		if item == null:
			continue
		var holder := _make_holder(item)
		if holder == null:
			continue
		var button := PRODUCT_BUTTON.new()
		button.setup(holder, 1.0, item.display_name)
		button.pressed.connect(_open_detail.bind(item))
		add_child(button)


func _make_holder(item: Collectible) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(64, 64)
	holder.size = Vector2(64, 64)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item.sprite_scene != null:
		var sprite := item.sprite_scene.instantiate()
		if sprite is Sprite2D:
			var sprite_2d := sprite as Sprite2D
			var extent := 512.0
			if sprite_2d.texture != null:
				extent = maxf(sprite_2d.texture.get_size().x, sprite_2d.texture.get_size().y)
			sprite_2d.scale = Vector2.ONE * (56.0 / maxf(extent, 1.0))
			sprite_2d.position = Vector2(32, 32)
			holder.add_child(sprite_2d)
			return holder
		sprite.queue_free()
	if item.icon != null:
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(56, 56)
		icon.position = Vector2(4, 4)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(icon)
		return holder
	return null


func _open_detail(item: Collectible) -> void:
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else self
	ACQUISITION_DETAIL.present(host, item, func() -> void: pass, -1, "关闭")
