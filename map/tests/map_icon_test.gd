extends SceneTree

## 地图类型图标与图集格子的对应关系。
##
## `map_icons_fix.png` 的实际格序是照着画面读出来的（战斗、枢纽、首领、休息、精英、
## 商店、事件、起点），与 UI kit README 里最早的意图不同，曾经整张表错位过，
## 所以这里锁死映射，换图集时先跑这个测试。

const LOCATION_SCENE := preload("res://map/templates/node/location.tscn")

## 类型 -> 图集格子。支援节点没有专属格子，借用枢纽的。
const EXPECTED := {
	MapNode.Type.BATTLE: 0,
	MapNode.Type.HUB: 1,
	MapNode.Type.BOSS: 2,
	MapNode.Type.REST: 3,
	MapNode.Type.ELITE: 4,
	MapNode.Type.SHOP: 5,
	MapNode.Type.EVENT: 6,
	MapNode.Type.START: 7,
	MapNode.Type.SUPPORT: 1,
}

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var location := LOCATION_SCENE.instantiate() as MapLocation
	root.add_child(location)
	for type in EXPECTED:
		var actual := location._icon_index(type)
		_check(actual == EXPECTED[type], "类型 %d 的图标格应为 %d，实为 %d" % [type, EXPECTED[type], actual])
	# 每种要在地图上出现的类型都必须落在图集范围内。
	for type in EXPECTED:
		var index := location._icon_index(type)
		_check(index >= 0 and index < 8, "类型 %d 的图标格 %d 越出八格图集" % [type, index])
	_check(location._icon_index(MapNode.Type.START) != location._icon_index(MapNode.Type.SUPPORT),
		"起点与支援节点应当用不同的图标")
	location.queue_free()
	print("MAP ICON TEST PASSED" if _failures == 0 else "MAP ICON TEST FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	print("  FAIL - " + message)
