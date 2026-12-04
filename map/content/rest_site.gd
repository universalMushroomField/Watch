## 休息点：进入时按 [MapContentPool] 的 `rest_heal_ratio` 回复生命。
##
## 回血在 [method present] 里立刻结算，和未知事件一样只结算一次；面板只负责把结果说清楚。
extends VBoxContainer

signal closed

const POOL := preload("res://map/res/data/map_content_pool.tres")

var player: RunPlayerState
var resolved := false


## 结算回血并展示结果，返回面板标题。
func present(state: RunPlayerState) -> String:
	player = state
	var amount := POOL.rest_heal_amount(player.max_health)
	var healed := player.heal(amount)
	_line("篝火还亮着，你们坐下喘口气。")
	if healed > 0:
		_line("恢复 %d 生命（生命上限的 %d%%）。" % [healed, roundi(POOL.rest_heal_ratio * 100.0)])
	elif amount <= 0:
		_line("这里没有可以恢复的东西。")
	else:
		_line("生命已满，没有需要处理的伤口。")
	_action("继续前进", _finish)
	return "休息点"


func _finish() -> void:
	resolved = true
	closed.emit()


func _line(message: String) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = message
	add_child(label)


func _action(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(func():
		if not resolved:
			callback.call())
	add_child(button)
	return button
