## 藏品控件：一个缩放到控件内的藏品 sprite，右下角显示周期计数。
class_name CollectibleWidget
extends Button

const DETAIL := preload("res://ui/rewards/acquisition_detail.gd")
const HOVER_OUTLINE := preload("res://public/ui/shop/hover_outline.tres")
const SIZE := 54.0
const SPRITE_SIZE := 54.0

var item: Collectible
var backpack: RunBackpack
var _counter_text := ""
var _hover_tween: Tween
var _use_requested: Callable = Callable()
var _in_battle := false

@onready var _face: Control = $Face
@onready var _sprite: Sprite2D = $Face/Sprite
@onready var _counter: Label = $Face/Counter
@onready var _glow: Panel = $Face/Glow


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


## 绑定本局背包：用它取本局档位（一次性藏品拾取时掷出的档位），
## 以及「点图标→详情面板→使用」的回调（只有在能用的时候才给）。
## [param in_battle] 为真时，只对 [member Collectible.battle_usable] 的藏品开放使用。
func bind_backpack(entry: RunBackpack, use_requested: Callable = Callable(),
		in_battle := false) -> void:
	backpack = entry
	_use_requested = use_requested
	_in_battle = in_battle
	if is_node_ready():
		_apply_item()


func _apply_item() -> void:
	if item == null:
		_sprite.hide()
		return
	custom_minimum_size = Vector2(SIZE, SIZE)
	_face.size = Vector2(SIZE, SIZE)
	_load_sprite()
	_counter.text = _counter_text
	_counter.visible = not _counter_text.is_empty()
	tooltip_text = backpack.tooltip_of(item) if backpack != null else item.tooltip()
	if backpack != null and item.one_shot and backpack.is_used(item):
		# 已经用过的一次性藏品：压暗表示不可再触发，但仍可点开看说明。
		tooltip_text += "\n" + backpack.status_of(item)
		modulate = Color(1, 1, 1, 0.55)
	else:
		modulate = Color.WHITE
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
	var level := backpack.level_of(item) if backpack != null else -1
	var texts := GameText.shared()
	var ready_to_use := backpack != null and backpack.can_use(item) and _use_requested.is_valid()
	if ready_to_use and _blocked_in_battle():
		DETAIL.present(host, item, func() -> void: pass, -1, "使用", level,
			backpack.status_of(item), DETAIL.Mode.VIEW, texts.collectible_use_map_only)
		return
	if ready_to_use:
		DETAIL.present(host, item, _on_use_pressed, -1, "使用", level,
			texts.collectible_use_prompt_format % backpack.label_of(item),
			DETAIL.Mode.VIEW)
		return
	# 被动藏品、已用过的一次性藏品：只看，不问「是否领取」。
	var status := backpack.status_of(item) if backpack != null else ""
	DETAIL.present(host, item, func() -> void: pass, -1, "", level, status, DETAIL.Mode.VIEW)


## 战斗里可用的藏品只有 [member Collectible.battle_usable] 为真的那些；
## 现有一次性藏品（卷轴/密钥/补给清单）的动作都作用于地图，全部按不可用处理。
func _blocked_in_battle() -> bool:
	return _in_battle and item != null and not item.battle_usable


func _on_use_pressed() -> void:
	if item != null and _use_requested.is_valid():
		_use_requested.call(item)
