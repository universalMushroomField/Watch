## 藏品控件：一个缩放到控件内的藏品 sprite，右下角显示周期计数。
class_name CollectibleWidget
extends Button

const DETAIL := preload("res://ui/rewards/acquisition_detail.gd")
const HOVER_OUTLINE := preload("res://public/ui/shop/hover_outline.tres")
const SIZE := 60.0
const SPRITE_SIZE := 54.0

@onready var _face: Control = $Face
@onready var _sprite: Sprite2D = $Face/Sprite
@onready var _counter: Label = $Face/Counter
@onready var _glow: Panel = $Face/Glow

var item: Collectible
var _counter_text := ""
var _hover_tween: Tween


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	_glow.add_theme_stylebox_override(&"panel", HOVER_OUTLINE)
	_glow.modulate.a = 0.0
	pressed.connect(_open_detail)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	focus_entered.connect(_set_hover.bind(true))
	focus_exited.connect(_set_hover.bind(false))
	_apply_item()


## 由藏品栏在加入场景树后调用；也支持先 setup 再入树。
func setup(entry: Collectible, counter_text: String = "") -> void:
	item = entry
	_counter_text = counter_text
	if is_node_ready():
		_apply_item()


func set_counter(counter_text: String) -> void:
	_counter_text = counter_text
	if is_node_ready():
		_counter.text = counter_text
		_counter.visible = not counter_text.is_empty()


func _apply_item() -> void:
	if item == null:
		_sprite.hide()
		return
	custom_minimum_size = Vector2(SIZE, SIZE)
	_face.size = Vector2(SIZE, SIZE)
	_load_sprite()
	_counter.text = _counter_text
	_counter.visible = not _counter_text.is_empty()
	tooltip_text = item.display_name
	accessibility_name = tooltip_text


func _load_sprite() -> void:
	if item.sprite_scene != null:
		var visual := item.sprite_scene.instantiate()
		if visual is Sprite2D:
			var sprite := visual as Sprite2D
			# 藏品 sprite 都是 512 的 SubViewport 贴图；ViewportTexture 在控件
			# setup 时可能还没完成首帧，不能依赖 texture.get_size()。
			sprite.scale = Vector2.ONE * (SPRITE_SIZE / 512.0)
			sprite.position = Vector2(SIZE, SIZE) * 0.5
			_sprite.hide()
			_face.add_child(sprite)
			_face.move_child(sprite, 1)
			return
		visual.queue_free()
	_sprite.texture = item.icon
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.position = Vector2(SIZE, SIZE) * 0.5
	_sprite.scale = Vector2.ONE * (SPRITE_SIZE / 64.0)
	_sprite.show()


func _set_hover(active: bool) -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel()
	_hover_tween.tween_property(_face, "position:y", -3.0 if active else 0.0, 0.12)
	_hover_tween.tween_property(_glow, "modulate:a", 1.0 if active else 0.0, 0.12)


func _open_detail() -> void:
	if item == null:
		return
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else self
	DETAIL.present(host, item, func() -> void: pass, -1, "关闭")
