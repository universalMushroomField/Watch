## 战斗/地图共用的已获得藏品栏：单行动态宽度，不强制换行。
class_name CollectionBar
extends HBoxContainer

## 玩家在藏品详情面板里点了「使用」；地图层接住它去执行一次性藏品的 use_action。
signal use_requested(item: Collectible)

const WIDGET := preload("res://ui/gui/collectible_widget.tscn")

var _backpack: RunBackpack
var _round_provider: Callable = Callable()
var _round := -1
var _widgets: Array = []
var _enable_use := false
var _in_battle := false

@onready var _grid: HBoxContainer = $Grid


func _ready() -> void:
	# 只占藏品实际需要的宽度，并从父容器的左边缘开始排。
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override(&"separation", 0)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_grid.alignment = BoxContainer.ALIGNMENT_BEGIN
	_grid.add_theme_constant_override(&"separation", 2)
	mouse_filter = Control.MOUSE_FILTER_PASS


## 绑定本局背包；[param round_provider] 可选，战斗界面用它提供当前回合数。
## [param enable_use] 为真时，可用的一次性藏品在详情面板里多一个「使用」按钮。
## [param in_battle] 战斗界面传 true：按钮照样出现，但 [member Collectible.battle_usable]
## 为假的藏品按不动，避免在战斗里触发只作用于地图的动作。
func bind(backpack: RunBackpack, round_provider: Callable = Callable(),
		enable_use := false, in_battle := false) -> void:
	_ensure_grid()
	var same := _backpack == backpack and _round_provider == round_provider \
			and _enable_use == enable_use and _in_battle == in_battle
	if same:
		_refresh()
		return
	if _backpack != null and _backpack.acquired.is_connected(_on_acquired):
		_backpack.acquired.disconnect(_on_acquired)
	_backpack = backpack
	_round_provider = round_provider
	_enable_use = enable_use
	_in_battle = in_battle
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
		var use_callable := Callable(self, "_request_use") if _enable_use else Callable()
		widget.bind_backpack(_backpack, use_callable, _in_battle)
		_widgets.append(widget)


func _request_use(item: Collectible) -> void:
	if item != null:
		use_requested.emit(item)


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
