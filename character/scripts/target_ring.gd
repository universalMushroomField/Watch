## 指定目标时套在敌人脚下的选中环。
##
## 敌人精灵是逐帧图集，做描边 shader 会串到相邻帧，所以选中提示走「另画一个环」：
## 不自带贴图，只用 [method CanvasItem.draw_arc] 画一圈双色环，外圈随呼吸轻微变粗，
## 让玩家一眼看出「松手就是打这个」。
class_name TargetRing
extends Node2D

## 环的主色（金），与界面里的强调色一致。
const RING_COLOR := Color(1.0, 0.82, 0.35)
## 内圈用略透明的同色，叠出「选中」的厚度感。
const INNER_ALPHA := 0.45
const LINE_WIDTH := 3.0
const INNER_WIDTH := 1.5
## 呼吸周期（秒）与粗细变化范围。
const PULSE_PERIOD := 1.1
const PULSE_AMOUNT := 1.6

## 环半径，由 [method Character.set_targeted] 按精灵尺寸写入。
var radius := 40.0
var _elapsed := 0.0


func _ready() -> void:
	z_index = 1
	set_process(false)


## 显示/隐藏选中环，重新显示时呼吸从头开始。
func set_active(active: bool) -> void:
	visible = active
	set_process(active)
	_elapsed = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, PULSE_PERIOD)
	queue_redraw()


func _draw() -> void:
	var pulse := sin(_elapsed / PULSE_PERIOD * TAU) * 0.5 + 0.5
	var width := LINE_WIDTH + pulse * PULSE_AMOUNT
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, RING_COLOR, width, true)
	var inner := Color(RING_COLOR.r, RING_COLOR.g, RING_COLOR.b, INNER_ALPHA)
	draw_arc(Vector2.ZERO, radius - width, 0.0, TAU, 48, inner, INNER_WIDTH, true)
