extends SceneTree

var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var run := RunState.new()
	run.map = MapRun.new(preload("res://map/res/data/map_config.tres"), HexLayout.new())
	run.map_type = RunState.MapType.百人斩
	run.map.extreme_steps = 0.0
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.BATTLE)).resource_path == "res://public/art/backgrounds/bg_village_burn.png", "百人斩前期普通战使用焚毁村庄")
	run.map.extreme_steps = 24.0
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.BATTLE)).resource_path == "res://public/art/backgrounds/bg_collapsed_street.png", "百人斩后期普通战使用塌陷街区")
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.ELITE)).resource_path == "res://public/art/backgrounds/bg_snow_tower.png", "百人斩精英战使用雪原哨塔")
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.BOSS)).resource_path == "res://public/art/backgrounds/bg_ward.png", "百人斩 Boss 战使用检疫所病房")
	run.map_type = RunState.MapType.喉舌
	run.map.extreme_steps = 0.0
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.BATTLE)).resource_path == "res://public/art/backgrounds/bg_nest_gate.png", "喉舌前期普通战使用巢心入口")
	run.map.extreme_steps = 24.0
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.BATTLE)).resource_path == "res://public/art/backgrounds/bg_nest_core.png", "喉舌后期普通战使用菌核腔体")
	_check(run.battle_backdrop_for(MapNode.new(0, MapNode.Type.BOSS)).resource_path == "res://public/art/backgrounds/bg_nest_core.png", "喉舌 Boss 战使用菌核腔体")
	if _failures == 0:
		print("BACKDROP MAPPING TEST PASSED")
		quit(0)
	else:
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
