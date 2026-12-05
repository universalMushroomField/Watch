## 引导关的聚光遮罩：压暗屏幕，只留出需要操作的区域。
##
## 高亮区域直接按屏幕矩形给出，遮罩本身不拦截输入（[code]mouse_filter[/code] 在
## 场景里设为 IGNORE），禁用的控件由引导导演自己关掉。
##
## 一个步骤常常要同时留亮两块离得很远的区域（手牌 + 敌人）。这里按「先把所有
## 高亮并成一块大窗户」是错的：那样框出来的框会盖住中间一大片空地，看着像高亮
## 错了位置。改为逐条计算补集，把屏幕切成若干块暗色矩形，扣掉每个高亮。
class_name TutorialSpotlight
extends Control

const DIM := Color("#121c289e")
const BORDER := Color("#d5a45d")
const BORDER_WIDTH := 2.0
## 只画框、不点亮：用来标「牌往这里拖」这类大面积目标，点亮整块屏幕中部反而看不出高亮。
const OUTLINE := Color("#a47745")
const OUTLINE_WIDTH := 2.0
## 高亮外扩的像素，让边框不贴死在控件边上。
const PADDING := 4.0
## 高亮区里铺一层极淡的金色。各区域的底色并不一样（手牌是青绿面板、序列条压在近黑
## 战场上），只压暗周边的话两块高亮看起来是两种颜色；铺同一层淡色，它们才像同一种标记。
const TINT := Color("#d5a45d1a")

var _holes: Array[Rect2] = []
var _outlines: Array[Rect2] = []


func _ready() -> void:
	resized.connect(queue_redraw)


## 设置高亮区域；传空数组表示压暗整屏。
func set_holes(rects: Array[Rect2]) -> void:
	# 导演每 0.12 秒轮询一次，内容没变就别重画。
	if rects == _holes:
		return
	_holes.assign(rects)
	queue_redraw()


## 设置只画框的目标（不点亮）。给「牌往这里拖」这种大块区域用。
func set_outlines(rects: Array[Rect2]) -> void:
	if rects == _outlines:
		return
	_outlines.assign(rects)
	queue_redraw()


## 当前留亮的区域（已外扩、已裁到屏幕内）。
func get_holes() -> Array[Rect2]:
	return _clipped_holes()


## 当前画框的目标（已裁到屏幕内）。
func get_outlines() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var screen := Rect2(Vector2.ZERO, size)
	for rect in _outlines:
		var clipped := Rect2(rect.position.floor(), rect.end.ceil() - rect.position.floor()).intersection(screen)
		if clipped.size.x > 1.0 and clipped.size.y > 1.0:
			result.append(clipped)
	return result


## 补集：屏幕上所有不该亮的矩形。高亮互相重叠时会自动合并。
##
## 只有画框、没有高亮时不压暗：这类步骤玩家要在整块战场上自由操作，
## 暗罩会挡住视线；框只是指个方向。
func get_dim_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var holes := _clipped_holes()
	var screen := Rect2(Vector2.ZERO, size)
	if holes.is_empty():
		if _outlines.is_empty():
			result.append(screen)
		return result
	var xs: Array[float] = [0.0, size.x]
	for hole in holes:
		xs.append(hole.position.x)
		xs.append(hole.end.x)
	xs.sort()
	for step in xs.size() - 1:
		var left := xs[step]
		var right := xs[step + 1]
		if right - left <= 0.5:
			continue
		var spans: Array[Vector2] = []
		for hole in holes:
			if hole.position.x <= left + 0.5 and hole.end.x >= right - 0.5:
				spans.append(Vector2(hole.position.y, hole.end.y))
		spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var cursor := 0.0
		for span in spans:
			if span.x > cursor + 0.5:
				result.append(Rect2(left, cursor, right - left, span.x - cursor))
			cursor = maxf(cursor, span.y)
		if size.y > cursor + 0.5:
			result.append(Rect2(left, cursor, right - left, size.y - cursor))
	return result


## 高亮区域外扩并裁到屏幕内。
func _clipped_holes() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var screen := Rect2(Vector2.ZERO, size)
	for rect in _holes:
		var grown := rect.grow(PADDING)
		var clipped := Rect2(grown.position.floor(), grown.end.ceil() - grown.position.floor()).intersection(screen)
		if clipped.size.x > 1.0 and clipped.size.y > 1.0:
			result.append(clipped)
	return result


func _draw() -> void:
	for rect in get_dim_rects():
		draw_rect(rect, DIM)
	for rect in _clipped_holes():
		draw_rect(rect, TINT)
		draw_rect(rect, BORDER, false, BORDER_WIDTH)
	for rect in get_outlines():
		draw_rect(rect, OUTLINE, false, OUTLINE_WIDTH)
