extends Node

## 全局像素光标。cursors_fix.png 是横向两帧图集，按 16×16 切分；
## 这里固定使用第一帧，并放大到 32×32 显示。
const CURSOR_SHEET := preload("res://public/ui/kit/cursors_fix.png")
const FRAME_SIZE := 16
const CURSOR_SCALE := 2
const HOTSPOT := Vector2(6, 0)


func _ready() -> void:
	var texture := _make_cursor_texture()
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_DRAG]:
		Input.set_custom_mouse_cursor(texture, shape, HOTSPOT)


func _make_cursor_texture() -> Texture2D:
	var image := CURSOR_SHEET.get_image()
	image = image.get_region(Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE))
	image.resize(FRAME_SIZE * CURSOR_SCALE, FRAME_SIZE * CURSOR_SCALE, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)
