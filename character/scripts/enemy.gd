class_name Enemy
extends Character

@export var action_states: Array[EnemyActionState] = []
@export var initial_state: int = 0

@export var use_encounter_budget := false
## 首领固定站在敌人队列最右侧。
@export var is_boss := false

## 双状态巡逻兵使用每个实例独立的行动和效果，避免覆盖其他战斗。
func configure_patrol(attack: int, guard: int, opening_state: int) -> void:
	action_states = action_states.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	var strike := action_states[0].effects[0] as DamageEffect
	var block := action_states[1].effects[0] as ArmorEffect
	strike.amount = attack
	block.amount = guard
	action_states[0].intent_text = "攻击 · %d 点伤害" % attack
	action_states[1].intent_text = "防御 · %d 点护甲" % guard
	initial_state = opening_state
	health += attack + guard

const INTENT_VIEW := preload("res://ui/character/enemy_intent.tscn")

var _intent_view: Label
## 「混乱」：下一次行动的攻击效果改为双倍打向自己，防御效果改给玩家。
var confused := false:
	set(value):
		confused = value
		_refresh_intent()
var current_state: int = 0:
	set(value):
		current_state = value
		_refresh_intent()


func _ready() -> void:
	super._ready()
	if sprite != null:
		_intent_view = INTENT_VIEW.instantiate() as Label
		sprite.get_parent().add_child(_intent_view)
		sprite.frame_changed.connect(_refresh_intent)
		died.connect(_hide_intent)
		died.connect(_disappear)
	reset_action_state()


func reset_action_state() -> void:
	confused = false
	current_state = initial_state


## 当前意图的理论伤害，用于「无知之眼」选择目标。
func get_intent_damage() -> int:
	if current_state < 0 or current_state >= action_states.size():
		return 0
	var action := action_states[current_state]
	if action == null:
		return 0
	var total := 0
	for effect in action.effects:
		if effect is DamageEffect:
			total += (effect as DamageEffect).amount
	return total


func get_intent_armor() -> int:
	if current_state < 0 or current_state >= action_states.size():
		return 0
	var action := action_states[current_state]
	if action == null:
		return 0
	var total := 0
	for effect in action.effects:
		if effect is ArmorEffect:
			total += (effect as ArmorEffect).amount
	return total


func _refresh_intent() -> void:
	if _intent_view == null:
		return
	var text := ""
	if health > 0 and current_state >= 0 and current_state < action_states.size():
		var action := action_states[current_state]
		if action != null:
			text = action.intent_text
	if confused and not text.is_empty():
		text = "混乱 · " + text
	_intent_view.text = text
	_intent_view.visible = not text.is_empty()
	_intent_view.reset_size()
	var bounds := sprite.transform * _sprite_bounds()
	_intent_view.position = Vector2(
		bounds.get_center().x - _intent_view.size.x * 0.5,
		bounds.position.y - _intent_view.size.y - 8.0
	)


func _hide_intent(_character: Character) -> void:
	_intent_view.hide()


## 死亡后从战场上消失：立绘、血条、意图一起隐藏，避免留下一具还挡在视线里的尸体。
func _disappear(_character: Character) -> void:
	if sprite != null:
		sprite.visible = false
	if _health_bar != null:
		_health_bar.visible = false
	if _intent_view != null:
		_intent_view.visible = false
	# 选中的敌人可能在拖牌时就死了，选中环不能留在原地。
	set_targeted(false)


## 意图标签在屏幕上的矩形，引导关高亮用；没有意图时为空矩形。
func get_intent_rect() -> Rect2:
	if _intent_view == null or not _intent_view.is_visible_in_tree():
		return Rect2()
	# 用 get_global_rect()：get_rect() 里的 position 已是父节点坐标，再乘全局变换会算两遍。
	return _intent_view.get_global_rect()


## 每个敌方回合只结算一次行动，成功后切换到后继状态。
func take_turn(target: Character, sequence: CardSequence, processor: EffectProcessor = null) -> bool:
	if health <= 0 or not is_instance_valid(target) or target.health <= 0:
		return false
	if current_state < 0 or current_state >= action_states.size():
		return false
	var action := action_states[current_state]
	if action == null or action.next_state < 0 or action.next_state >= action_states.size():
		return false
	if processor == null:
		processor = EffectProcessor.new()

	# 「图解」类收藏品在结算时修正敌方意图，不改写场景里的原始意图文字。
	var effects: Array[Effect] = []
	for effect in action.effects:
		if effect is DamageEffect:
			var strike := effect.duplicate() as DamageEffect
			strike.amount = maxi(0, strike.amount + target.intent_damage_delta)
			effects.append(strike)
		elif effect is ArmorEffect:
			var guard := effect.duplicate() as ArmorEffect
			guard.amount = maxi(0, guard.amount + target.intent_armor_delta)
			effects.append(guard)
		else:
			effects.append(effect)

	if confused:
		confused = false
		for effect in effects:
			if effect is DamageEffect:
				var strike := effect.duplicate() as DamageEffect
				strike.amount *= 2
				strike.all_enemies = false
				processor.process_effects([strike], sequence, {
					&"player": self, &"target": self, &"enemies": [self]})
			elif effect is ArmorEffect:
				var guard := effect.duplicate() as ArmorEffect
				processor.process_effects([guard], sequence, {
					&"player": target, &"target": target, &"enemies": [target]})
		current_state = action.next_state
		return true

	if not processor.process_effects(effects, sequence,
			{&"player": self, &"target": target, &"enemies": [target]}):
		return false
	current_state = action.next_state
	return true
