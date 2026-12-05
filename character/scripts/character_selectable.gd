extends Character

class_name CharacterSelectable

## 玩家的卡组，回合抽牌数与序列上限等数值随卡组资源一起配置。
@export var deck:CardDeck

## 开局持有的活性晶珀。
@export_range(0, 99999, 1, "or_greater") var starting_amber := 50

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	if is_instance_valid(sprite):
		sprite.animation_finished.connect(_on_action_finished)
		_play_idle()


## 有伤害效果的牌使用开火动作，其余牌使用技能动作。
func play_card_animation(card: CardData) -> void:
	if card == null or health <= 0:
		return
	var animation := &"skill"
	for effect in card.effects_at():
		if effect is DamageEffect:
			animation = &"attack"
			break
	_play_action(animation)


func apply_resolved_damage(amount: int) -> int:
	var lost := super.apply_resolved_damage(amount)
	if lost > 0 and health > 0:
		_play_action(&"hurt")
	return lost

func _show_head()->void:
	if not is_instance_valid(sprite) or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation("head"):
		return
	# 同一动作连续触发时从头播放，避免短间隔出牌或受击丢失反馈。
	sprite.stop()
	sprite.play("head")
func _play_action(animation: StringName) -> void:
	if not is_instance_valid(sprite) or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(animation):
		return
	# 同一动作连续触发时从头播放，避免短间隔出牌或受击丢失反馈。
	sprite.stop()
	sprite.play(animation)


func _on_action_finished() -> void:
	if health > 0:
		_play_idle()


func _play_idle() -> void:
	if is_instance_valid(sprite) and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")
