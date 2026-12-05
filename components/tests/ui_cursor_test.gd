extends SceneTree

## 全局光标固定使用图集第一帧，并放大到 32×32。

var _failures: Array[String] = []


func _initialize() -> void:
	var cursor = load("res://components/ui_cursor.gd").new()
	var texture: Texture2D = cursor._make_cursor_texture()
	_check(texture != null, "生成光标纹理")
	if texture != null:
		_check(texture.get_width() == 32 and texture.get_height() == 32,
			"光标为 32×32（实际 %d×%d）" % [texture.get_width(), texture.get_height()])
	_check(cursor.HOTSPOT == Vector2(6, 0), "热点同步放大到 2 倍")
	cursor.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("UI CURSOR TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
