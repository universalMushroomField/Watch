extends SceneTree

## 地图入场曲线：先快后慢的 cubic ease-out。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(is_zero_approx(MapHexLayer.ease_out(0.0)), "起点为 0")
	_check(is_equal_approx(MapHexLayer.ease_out(1.0), 1.0), "终点为 1")
	_check(MapHexLayer.ease_out(0.25) > 0.5, "前 1/4 时间已推进过半")
	_check(MapHexLayer.ease_out(0.5) > 0.8, "中点已完成大部分")
	_check(MapHexLayer.ease_out(0.75) > MapHexLayer.ease_out(0.5), "曲线单调递增")
	var early := MapHexLayer.ease_out(0.2) - MapHexLayer.ease_out(0.1)
	var late := MapHexLayer.ease_out(1.0) - MapHexLayer.ease_out(0.9)
	_check(early > late, "开头推进快于收尾")
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("MAP ENTRANCE CURVE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
