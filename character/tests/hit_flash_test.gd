extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in ["res://character/templates/character_a.tscn", "res://character/templates/mobs/spearfoot.tscn", "res://fight/encounters/executioner.tscn", "res://fight/encounters/mouthpiece.tscn"]:
		var character := (load(path) as PackedScene).instantiate() as Character
		root.add_child(character)
		await process_frame
		var original := character.sprite.self_modulate
		character.apply_resolved_damage(1)
		_check(character.sprite.self_modulate.g < original.g, path + " 受击泛红")
		await create_timer(0.12).timeout
		character.apply_resolved_damage(1)
		_check(character.sprite.self_modulate.g < original.g, path + " 连续受击重新泛红")
		await create_timer(0.35).timeout
		_check(character.sprite.self_modulate.is_equal_approx(original), path + " 颜色恢复")
		character.free()
	print("HIT FLASH TEST ", "PASSED" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
