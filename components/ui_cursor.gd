extends Node

## 全局像素光标。cursors_fix.png 是横向两帧图集，按 16×16 切分。
const CURSOR_SHEET := preload("res://public/ui/kit/cursors_fix.png")
const FRAME_SIZE := 16
const FRAME_TIME := 0.32

var _frames: Array[AtlasTexture] = []
var _frame := 0
var _elapsed := 0.0


func _ready() -> void:
	for index in 2:
		var atlas := AtlasTexture.new()
		atlas.atlas = CURSOR_SHEET
		atlas.region = Rect2(index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		_frames.append(atlas)
	_apply_cursor()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < FRAME_TIME:
		return
	_elapsed = 0.0
	_frame = 1 - _frame
	_apply_cursor()


func _apply_cursor() -> void:
	var texture := _frames[_frame]
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_DRAG]:
		Input.set_custom_mouse_cursor(texture, shape, Vector2(3, 0))
