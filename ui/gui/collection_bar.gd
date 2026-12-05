## 战斗/地图共用的已获得藏品栏：单行动态宽度，不强制换行。
class_name CollectionBar
extends HBoxContainer

const WIDGET := preload("res://ui/gui/collectible_widget.tscn")

@onready var _grid: HBoxContainer = $Grid

var _backpack: RunBackpack
var _round_provider: Callable = Callable()
var _round := -1
var _widgets: Array = []


func _ready() -> void:
	# 只占藏品实际需要的宽度，并从父容器的左边缘开始排。
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_theme_constant_override(&"separation", 0)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_grid.alignment = BoxContainer.ALIGNMENT_BEGIN
	_grid.add_theme_constant_override(&"separation", 4)
	mouse_filter = Control.MOUSE_FILTER_PASS


## 绑定本局背包；[param round_provider] 可选，战斗界面用它提供当前回合数。
func bind(backpack: RunBackpack, round_provider: Callable = Callable()) -> void:
	_ensure_grid()
	if _backpack == backpack and _round_provider == round_provider:
		_refresh()
		return
	if _backpack != null and _backpack.acquired.is_connected(_on_acquired):
		_backpack.acquired.disconnect(_on_acquired)
	_backpack = backpack
	_round_provider = round_provider
	_round = int(_round_provider.call()) if _round_provider.is_valid() else -1
	if _backpack != null:
		_backpack.acquired.connect(_on_acquired)
	_refresh()


func set_round(round_number: int) -> void:
	_round = round_number
	for widget in _widgets:
		if is_instance_valid(widget):
			widget.set_counter(_counter_for(widget.item))


func _on_acquired(_item: Collectible) -> void:
	_refresh()


func _refresh() -> void:
	_ensure_grid()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_widgets.clear()
	if _backpack == null or _backpack.items.is_empty():
		visible = false
		return
	visible = true
	for item in _backpack.items:
		if item == null:
			continue
		var widget := WIDGET.instantiate()
		_grid.add_child(widget)
		widget.setup(item, _counter_for(item))
		_widgets.append(widget)


func _ensure_grid() -> void:
	if _grid == null:
		_grid = get_node_or_null("Grid") as HBoxContainer


func _counter_for(item: Collectible) -> String:
	if item == null:
		return ""
	if item.one_shot:
		return "已用" if _backpack != null and _backpack.is_used(item) else "×1"
	if _round < 0:
		return ""
	for trigger in item.effects:
		if trigger != null and trigger.repeat_every_rounds > 0:
			var interval := trigger.repeat_every_rounds
			return "%d/%d" % [_round % interval, interval]
	return ""
