extends SceneTree

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	for path in ["res://fight/encounters/executioner.tres", "res://fight/encounters/mouthpiece.tres"]:
		var pool := load(path) as EnemyPool
		for stage in range(6):
			# 把所有候选模板都抽到，再连续抽首领和普通、精英遭遇。
			for seed_value in range(50):
				rng.seed = seed_value
				var boss_group := pool.choose(stage, MapNode.Type.BOSS, rng)
				assert(boss_group.enemies[0] == pool.boss, "Boss 节点必须包含对应首领")
				for kind in [MapNode.Type.BATTLE, MapNode.Type.ELITE]:
					var group := pool.choose(stage, kind, rng)
					assert(not group.enemies.has(pool.boss), "普通或精英遭遇不能包含首领")
				for template in pool.groups:
					assert(not template.enemies.has(pool.boss), "首领战不能修改遭遇模板")
	print("Encounter pool isolation passed")
	quit()
