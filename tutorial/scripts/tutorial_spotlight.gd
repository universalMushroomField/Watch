## 引导关的聚光遮罩：压暗屏幕，只留出需要操作的区域。
##
## 高亮区域直接按屏幕矩形给出，遮罩本身不拦截输入（[code]mouse_filter[/code] 在
## 场景里设为 IGNORE），禁用的控件由引导导演自己关掉。
class_name TutorialSpotlight
extends Control

const DIM := Color(0.02, 0.03, 0.05, 0.62)
const BORDER := Color(1.0, 0.84, 0.35, 0.95)
const BORDER_WIDTH := 3.0
## 高亮外扩的像素，让边框不贴死在控件边上。
const PADDING := 4.0

var _holes: Array[Rect2] = []


func _ready() -> void:
	resized.connect(queue_redraw)


## 设置高亮区域；传空数组表示压暗整屏。
func set_holes(rects: Array[Rect2]) -> void:
	_holes.clear()
	for rect in rects:
		if rect.size.x > 1.0 and rect.size.y > 1.0:
			_holes.append(rect)
	queue_redraw()


func _draw() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	if _holes.is_empty():
		draw_rect(screen, DIM)
		return
	var window := _holes[0]
	for rect in _holes:
		window = window.merge(rect)
	window = window.grow(PADDING + BORDER_WIDTH)
	# 四条边各画一块暗色，中间留空，高亮里的控件仍然可以点击。
	draw_rect(Rect2(screen.position, Vector2(screen.size.x, maxf(window.position.y, 0.0))), DIM)
	draw_rect(Rect2(0.0, window.end.y, screen.size.x, maxf(screen.size.y - window.end.y, 0.0)), DIM)
	draw_rect(Rect2(0.0, window.position.y, maxf(window.position.x, 0.0), window.size.y), DIM)
	draw_rect(Rect2(window.end.x, window.position.y,
		maxf(screen.size.x - window.end.x, 0.0), window.size.y), DIM)
	for rect in _holes:
		draw_rect(rect.grow(PADDING), BORDER, false, BORDER_WIDTH)
