extends SceneTree

## 普通敌人精灵统一 2 倍，两个首领保留 3 倍。

const ENEMIES := {
	"mimic_insect": ["res://character/templates/mobs/mimic_insect.tscn", "Sprite", 2.0],
	"monster": ["res://character/templates/mobs/monster.tscn", "Sprite", 2.0],
	"slime_mold": ["res://character/templates/mobs/slime_mold.tscn", "Sprite", 2.0],
	"spearbody": ["res://character/templates/mobs/spearbody.tscn", "Sprite", 2.0],
	"spearfoot": ["res://character/templates/mobs/spearfoot.tscn", "Sprite", 2.0],
	"storager": ["res://character/templates/mobs/storager.tscn", "Sprite", 2.0],
	"storager_weak": ["res://character/templates/mobs/storager_weak.tscn", "Sprite", 2.0],
	"test_enemy": ["res://character/templates/test_enemy.tscn", "AnimatedSprite2D", 2.0],
	"executioner_guard": ["res://fight/encounters/executioner_guard.tscn", "AnimatedSprite2D", 2.0],
	"executioner": ["res://fight/encounters/executioner.tscn", "AnimatedSprite2D", 3.0],
	"mouthpiece": ["res://fight/encounters/mouthpiece.tscn", "AnimatedSprite2D", 3.0],
}

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for enemy_name in ENEMIES:
		var entry: Array = ENEMIES[enemy_name]
		var scene: Node = (load(entry[0]) as PackedScene).instantiate()
		var sprite := scene.get_node_or_null(entry[1]) as AnimatedSprite2D
		_check(sprite != null, "%s 找到精灵" % enemy_name)
		if sprite != null:
			var expected: float = entry[2]
			_check(is_equal_approx(absf(sprite.scale.x), expected)
				and is_equal_approx(absf(sprite.scale.y), expected),
				"%s 精灵缩放为 %.0f 倍（实际 %s）" % [enemy_name, expected, sprite.scale])
		scene.free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("ENEMY SCALE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
