extends Enemy

enum Style { MOLD, MIMIC, SPEAR, STORAGE }
@export var style: Style
@export var base_attack := 5
@export var base_guard := 4

func _init() -> void:
	use_encounter_budget = true

func _ready() -> void:
	if action_states.is_empty():
		configure_patrol(base_attack, base_guard, 0)
	super._ready()

func configure_patrol(attack: int, guard: int, opening_state: int) -> void:
	action_states.clear()
	match style:
		Style.MOLD:
			var shell := ceili(guard * 0.5)
			_add_action("凝胶", 0, shell, 1)
			_add_action("黏附", maxi(1, attack - 1), guard - shell + 1, 0)
		Style.MIMIC:
			_add_action("拟击", attack, 0, 1)
			_add_action("抱臂", 0, guard, 0)
		Style.SPEAR:
			_add_action("收足", 0, maxi(0, guard - 2), 1)
			_add_action("突刺", attack + mini(guard, 2), 0, 0)
		Style.STORAGE:
			_add_action("储护", 0, guard, 1)
			_add_action("攻击", attack, 0, 0)
	initial_state = opening_state

func _add_action(title: String, damage: int, armor_amount: int, successor: int) -> void:
	var action := EnemyActionState.new()
	action.intent_text = title
	if damage > 0:
		var strike := DamageEffect.new()
		strike.amount = damage
		action.effects.append(strike)
		action.intent_text += " · 伤 %d" % damage
	if armor_amount > 0:
		var shell := ArmorEffect.new()
		shell.amount = armor_amount
		action.effects.append(shell)
		action.intent_text += " · 甲 %d" % armor_amount
	action.next_state = successor
	action_states.append(action)

func _refresh_intent() -> void:
	super._refresh_intent()
	if sprite != null and current_state >= 0 and current_state < action_states.size():
		var next_animation := &"guard"
		for effect in action_states[current_state].effects:
			if effect is DamageEffect:
				next_animation = &"attack"
		sprite.play(next_animation)
