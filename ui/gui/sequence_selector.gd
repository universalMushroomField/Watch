class_name SequenceSelector
extends HBoxContainer

## 玩家点了序列里的某个符号。
signal position_selected(index: int)

const SEQ_SYMBOLS := preload("res://public/ui/kit/seq_symbols_fix.png")
const SYMBOL_CELL := Vector2(16, 16)
const SEQ_BASE := preload("res://public/ui/kit/seq_bar_fix_3_frame.png")
const BASE_CELL := Vector2(40, 40)
## 序列底图/容器/符号统一放大到 2 倍显示。
const DISPLAY_SCALE := 2.0
const SEQ_CONTAINER := preload("res://public/ui/kit/single_seq_container_fix.png")
## 描边层不改按钮主题：按钮的 fix 四态贴图需要保留。
const SELECTED_OUTLINE := preload("res://public/ui/shop/hover_outline.tres")
const CANDIDATE_OUTLINE := preload("res://public/ui/gui/sequence_candidate_outline.tres")
const BUTTON_SIZE := 40.0 * DISPLAY_SCALE
## 新符号冒出来的时间：短到不打断操作，又足够让人看见「这里多了一个」。
const POP_TIME := 0.18
const POP_COLOR := Color("#f6d997")
## 符号被消耗时整个序列闪一下，提示「这里少了东西」。
const BURST_COLOR := Color("#f3a68a")
const BURST_TIME := 0.28
const HINT_ALPHA := 0.42
## 能点的符号一直呼吸，玩家才看得见「这里可以点」。
const PULSE_TIME := 0.55
const PULSE_ALPHA := 0.35

## 上一次显示的符号，用来和这次的对比，找出新增/被消耗的符号。
var _shown: Array[CardSequence.Symbol] = []
var _buttons: Array[Button] = []
var _bases: Array[TextureRect] = []
var _symbols: Array[TextureRect] = []
var _outlines: Array[Panel] = []
var _empty_label: Label
var _grow_hint: Label
## 重建按钮后强制刷新一次样式。
var _dirty := true
## 上一次的选中状态，避免每个悬停都重做一遍样式。
var _state: Array = []
## 第一次显示不做动画：一进战斗就一堆符号乱跳很吵。
var _primed := false

var _hint_tween: Tween
var _burst_tween: Tween
var _pulse_tween: Tween
## 正在呼吸的描边层（=当前能点的符号）。
var _pulsing: Array[Panel] = []


func _ready() -> void:
	# 每个 40×40 的序列底图直接相邻，左/中/右三帧拼成一条无接缝的底条。
	add_theme_constant_override(&"separation", 0)


func display(symbols: Array[CardSequence.Symbol], starts: Array[int], cost: int, start: int, selected: int) -> void:
	var added: Array[int] = _added_indices(_shown, symbols) if _primed else ([] as Array[int])
	var consumed := _primed and symbols.size() < _shown.size()
	_primed = true
	if symbols != _shown:
		_shown = symbols.duplicate()
		_dirty = true
		_rebuild(added)
		_refresh_hint()
	if symbols.is_empty():
		_shown.clear()
		_ensure_empty_label()
		_refresh_hint()
		return
	var state: Array = [starts, cost, start, selected]
	if _dirty or state != _state:
		_apply_states(starts, start, selected)
		_state = state
		_dirty = false
	if consumed:
		_burst()


## 手指点在这个符号上。
func _on_button_pressed(index: int) -> void:
	position_selected.emit(index)


## 重建按钮列表；[param added] 里的下标是这次新加的，会播一段冒出动画。
func _rebuild(added: Array[int]) -> void:
	# 描边层跟着按钮一起销毁：先停掉呼吸，别对着已释放的面板补间。
	_stop_pulse()
	for button in _buttons:
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	_bases.clear()
	_symbols.clear()
	_outlines.clear()
	if _shown.is_empty():
		_ensure_empty_label()
		return
	_remove_empty_label()
	for index in _shown.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(BUTTON_SIZE, BUTTON_SIZE)
		button.pivot_offset = Vector2(BUTTON_SIZE, BUTTON_SIZE) * 0.5
		button.flat = true
		button.text = ""
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.pressed.connect(_on_button_pressed.bind(index))
		add_child(button)
		_buttons.append(button)
		var base := TextureRect.new()
		base.z_index = 1
		base.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		base.mouse_filter = Control.MOUSE_FILTER_IGNORE
		base.position = Vector2.ZERO
		base.size = BASE_CELL * DISPLAY_SCALE
		base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		base.stretch_mode = TextureRect.STRETCH_SCALE
		button.add_child(base)
		_bases.append(base)
		var frame := TextureRect.new()
		frame.texture = SEQ_CONTAINER
		frame.z_index = 1
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.position = Vector2(4, 4) * DISPLAY_SCALE
		frame.size = Vector2(32, 32) * DISPLAY_SCALE
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		button.add_child(frame)
		var symbol := TextureRect.new()
		symbol.z_index = 1
		symbol.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		symbol.position = Vector2(4, 4) * DISPLAY_SCALE
		symbol.size = Vector2(32, 32) * DISPLAY_SCALE
		symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		button.add_child(symbol)
		_symbols.append(symbol)
		_outlines.append(_make_outline(button))
		if index in added:
			_pop_in(button)
	if _grow_hint != null:
		move_child(_grow_hint, 0)


## 新符号在序列顶（最左边）冒出来：放大 + 淡入，方向感靠「从左边长出来」传达。
##
## 动画都绑在按钮自己身上：下一次重建把这个按钮 queue_free 掉时，动画会跟着消失，
## 不会对着已经释放的对象继续补间。
func _pop_in(button: Button) -> void:
	button.scale = Vector2(0.4, 0.4)
	button.modulate = Color(POP_COLOR.r, POP_COLOR.g, POP_COLOR.b, 0.0)
	var tween := button.create_tween().set_parallel()
	tween.tween_property(button, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "modulate", Color.WHITE, POP_TIME + 0.12)
	if _grow_hint == null:
		return
	_grow_hint.modulate = POP_COLOR
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	# 透明度只由 font_color 的 alpha 决定：这里收回到白，否则两层 alpha 相乘会暗到看不见。
	_hint_tween = _grow_hint.create_tween()
	_hint_tween.tween_property(_grow_hint, "modulate", Color.WHITE, POP_TIME + 0.4)


## 符号被吃掉时闪一下，让「花掉序列」这个动作有反馈。
func _burst() -> void:
	modulate = BURST_COLOR
	if _burst_tween != null and _burst_tween.is_valid():
		_burst_tween.kill()
	_burst_tween = create_tween()
	_burst_tween.tween_property(self, "modulate", Color.WHITE, BURST_TIME)


## 只给真正能点的位置描边。
##
## 把整个消耗窗口都点亮是错的：两符号的费用里只有窗口起点能点，玩家会去点中间
## 那个看着亮、实际按不动的符号，然后以为「这里点不了」。
func _apply_states(starts: Array[int], start: int, selected: int) -> void:
	var pulsing: Array[Panel] = []
	for index in _buttons.size():
		var button := _buttons[index]
		button.tooltip_text = GameText.shared().symbol_name(_shown[index])
		button.accessibility_name = button.tooltip_text
		if index < _bases.size():
			var frame := 1
			if _shown.size() > 1:
				frame = 0 if index == 0 else (2 if index == _shown.size() - 1 else 1)
			_bases[index].texture = _base_icon(frame)
		if index < _symbols.size():
			_symbols[index].texture = _symbol_icon(_shown[index])
		var startable := index in starts if start < 0 else index == start + selected
		button.disabled = not startable
		var chosen := start >= 0 and index >= start and index < start + selected
		var outline := _outlines[index]
		outline.visible = chosen or startable
		if chosen:
			outline.add_theme_stylebox_override("panel", SELECTED_OUTLINE)
		elif startable:
			outline.add_theme_stylebox_override("panel", CANDIDATE_OUTLINE)
			pulsing.append(outline)
	_refresh_pulse(pulsing)


## 当前能点的符号在屏幕上的矩形。引导关拿它精确圈出「点这里」。
func get_candidate_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for index in _buttons.size():
		var button := _buttons[index]
		if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
			continue
		result.append(button.get_global_rect())
	return result


## 换成这批能点的符号：先停旧呼吸，再按新的一批重新开始。
func _refresh_pulse(panels: Array[Panel]) -> void:
	if panels == _pulsing:
		return
	_stop_pulse()
	_pulsing.assign(panels)
	if _pulsing.is_empty():
		return
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_method(_set_pulse, 1.0, PULSE_ALPHA, PULSE_TIME)
	_pulse_tween.tween_method(_set_pulse, PULSE_ALPHA, 1.0, PULSE_TIME)


func _stop_pulse() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = null
	for panel in _pulsing:
		if is_instance_valid(panel):
			panel.modulate = Color.WHITE
	_pulsing.clear()


func _set_pulse(alpha: float) -> void:
	for panel in _pulsing:
		if is_instance_valid(panel):
			panel.modulate = Color(1, 1, 1, alpha)


func _symbol_icon(symbol: CardSequence.Symbol) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = SEQ_SYMBOLS
	atlas.region = Rect2(int(symbol) * SYMBOL_CELL.x, 0, SYMBOL_CELL.x, SYMBOL_CELL.y)
	return atlas


func _base_icon(frame: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = SEQ_BASE
	atlas.region = Rect2(frame * BASE_CELL.x, 0, BASE_CELL.x, BASE_CELL.y)
	return atlas


## 描边层比按钮大 2px，正好压在按钮边缘外侧；不挡鼠标，点击仍然落到按钮上。
func _make_outline(button: Button) -> Panel:
	var outline := Panel.new()
	outline.name = "Outline"
	outline.z_index = 2
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outline.visible = false
	outline.set_anchors_preset(Control.PRESET_FULL_RECT)
	outline.offset_left = -2.0 * DISPLAY_SCALE
	outline.offset_top = -2.0 * DISPLAY_SCALE
	outline.offset_right = 2.0 * DISPLAY_SCALE
	outline.offset_bottom = 2.0 * DISPLAY_SCALE
	button.add_child(outline)
	return outline


## 「序列为空」的提示不留在树里：留在树里会占掉按钮的位置。
func _ensure_empty_label() -> void:
	if _empty_label == null:
		_empty_label = Label.new()
		_empty_label.text = GameText.shared().sequence_empty_text
		_empty_label.add_theme_font_size_override("font_size", int(16 * DISPLAY_SCALE))
	if not _empty_label.is_inside_tree():
		add_child(_empty_label)


func _remove_empty_label() -> void:
	if _empty_label != null and _empty_label.is_inside_tree():
		remove_child(_empty_label)


## 序列左端就是新增的一端：这里放一个小标签，让玩家不用猜符号从哪边长出来。
func _refresh_hint() -> void:
	if _shown.is_empty():
		if _grow_hint != null:
			_grow_hint.hide()
		return
	if _grow_hint == null:
		_grow_hint = Label.new()
		_grow_hint.name = "GrowHint"
		_grow_hint.text = GameText.shared().sequence_grow_hint
		_grow_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_grow_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grow_hint.add_theme_font_size_override("font_size", int(12 * DISPLAY_SCALE))
		_grow_hint.add_theme_color_override("font_color", Color(1, 1, 1, HINT_ALPHA))
		add_child(_grow_hint)
	move_child(_grow_hint, 0)
	_grow_hint.show()


## 和上一次的符号对比，返回这次新加进来的下标。序列很短，直接做最长公共子序列。
func _added_indices(old: Array[CardSequence.Symbol], now: Array[CardSequence.Symbol]) -> Array[int]:
	var added: Array[int] = []
	if now.size() <= old.size():
		return added
	var lengths: Array = []
	for i in old.size() + 1:
		var row: Array[int] = []
		row.resize(now.size() + 1)
		row.fill(0)
		lengths.append(row)
	for i in range(1, old.size() + 1):
		for j in range(1, now.size() + 1):
			if old[i - 1] == now[j - 1]:
				lengths[i][j] = lengths[i - 1][j - 1] + 1
			else:
				lengths[i][j] = maxi(lengths[i - 1][j], lengths[i][j - 1])
	var matched := {}
	var i := old.size()
	var j := now.size()
	while i > 0 and j > 0:
		if old[i - 1] == now[j - 1]:
			matched[j - 1] = true
			i -= 1
			j -= 1
		elif lengths[i - 1][j] >= lengths[i][j - 1]:
			i -= 1
		else:
			j -= 1
	for index in now.size():
		if not matched.has(index):
			added.append(index)
	return added
