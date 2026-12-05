## 最基本的角色类

extends Node
class_name Character
@export var character_id:String;
@export var character_name:String;
@export var health: int = 10:
	set(value):
		health = value
		_refresh_health_bar()
@export var sprite:AnimatedSprite2D
signal died(character: Character)

const HEALTH_BAR := preload("res://ui/character/health_bar.tscn")
## 点选/拖放的富裕判定（屏幕像素）。敌人立绘小、又有空隙，只按精灵矩形判定
## 时往身上拖很容易「差一像素就脱手」，所以四周多给一圈。
const HIT_MARGIN := 18.0
const HIT_TINT := Color(1.0, 0.28, 0.28, 1.0)
const HIT_TINT_DURATION := 0.24

var _health_bar: ProgressBar
var _initial_health: int
var _hit_tween: Tween
var _hit_original_tint := Color.WHITE
var armor: int = 0:
	set(value):
		armor = value
		_refresh_health_bar()
var persistent_armor := 0:
	set(value):
		persistent_armor = value
		_refresh_health_bar()
var _blocked_sources: Array[Character] = []

## 「拟生锯盘」的耦合层数：下一张造成伤害的牌结算后，按最终伤害获得护甲。
var coupling_pending := 0

## 由收藏品在战斗开始时写入的临时战斗数值。
var damage_bonus := 0
var armor_bonus := 0
var armored_damage_bonus := 0
var intent_damage_delta := 0
var intent_armor_delta := 0

## 被拖着牌指定为目标时套上的选中环，惰性创建。
var _target_ring: TargetRing
## 是否正被当作「就是打这个」的目标：玩家拖着需要目标的牌指到它身上时置真。
## 选中提示由角色自己画（环按精灵尺寸定位），界面层只管开关，不用记录原材质。
var _targeted := false


func _ready() -> void:
	_initial_health = maxi(1, health)
	if sprite == null:
		return
	_hit_original_tint = sprite.self_modulate
	_health_bar = HEALTH_BAR.instantiate() as ProgressBar
	if self is Enemy:
		sprite.get_parent().add_child(_health_bar)
	else:
		sprite.add_child(_health_bar)
	_health_bar.share(_health_bar.get_node("Gauge") as Range)
	sprite.frame_changed.connect(_refresh_health_bar)
	_refresh_health_bar()


## 提高生命上限；「援助」等局内效果会同时补上等量当前生命。
func gain_max_health(amount: int) -> void:
	if amount <= 0:
		return
	if _initial_health <= 0:
		_initial_health = maxi(health, 1)
	_initial_health += amount
	health += amount
	_refresh_health_bar()


func _refresh_health_bar() -> void:
	if _health_bar == null:
		return
	var capacity := maxi(_initial_health, health)
	_health_bar.max_value = capacity
	_health_bar.value = health
	var text := _health_bar.get_node("HealthText") as Label
	text.text = "%d / %d" % [maxi(0, health), capacity]
	var armor_text := _health_bar.get_node("ArmorText") as Label
	armor_text.visible = armor > 0 or persistent_armor > 0
	armor_text.text = "甲 %d" % armor
	if persistent_armor > 0:
		armor_text.text += " · 持续甲 %d" % persistent_armor
	var bounds := _sprite_bounds()
	if self is Enemy:
		bounds = sprite.transform * bounds
		_health_bar.position = Vector2(bounds.get_center().x - _health_bar.size.x * 0.5, bounds.end.y + 8.0)
		return
	_health_bar.scale = Vector2.ONE / sprite.scale
	_health_bar.position = Vector2(bounds.get_center().x - _health_bar.size.x * _health_bar.scale.x * 0.5, bounds.end.y + 8.0 / sprite.scale.y)


## 只在战场使用整数倍缩放，标签保持原字号。
func fit_battle_sprite(target_size: float) -> void:
	var bounds := _sprite_bounds()
	var extent := maxf(bounds.size.x, bounds.size.y)
	if extent <= 0:
		return
	sprite.scale = Vector2.ONE * maxi(1, floori(target_size / extent))
	_refresh_health_bar()


func has_sprite_at(viewport_position: Vector2) -> bool:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree():
		return false
	# 取屏幕矩形而不是把点反变换到精灵本地：只有这样才能按屏幕像素外擦，
	# 不随整数信缩放变化。角色立绘不旋转，所以 AABB 足够。
	var screen_rect := sprite.get_global_transform_with_canvas() * _sprite_bounds()
	return screen_rect.grow(HIT_MARGIN).has_point(viewport_position)


## 精灵在屏幕上占的矩形，引导关高亮「拖到敌人身上」的目标时用。
func get_sprite_rect() -> Rect2:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree():
		return Rect2()
	return sprite.get_global_transform_with_canvas() * _sprite_bounds()


## 开/关「这是当前目标」的选中环。
func set_targeted(value: bool) -> void:
	if _targeted == value:
		return
	_targeted = value
	_apply_targeted()


## 是否正被当作目标（界面和测试用它判断选中环状态）。
func is_targeted() -> bool:
	return _targeted


## 把选中环套到精灵外接圆外侧。子节点跟精灵同一层，所以画出来不会被精灵盖住。
func _apply_targeted() -> void:
	if not is_instance_valid(sprite) or sprite.get_parent() == null:
		return
	if not _targeted:
		if _target_ring != null:
			_target_ring.set_active(false)
		return
	if _target_ring == null:
		_target_ring = TargetRing.new()
		sprite.get_parent().add_child(_target_ring)
	var bounds: Rect2 = sprite.transform * _sprite_bounds()
	_target_ring.position = bounds.get_center()
	_target_ring.radius = maxf(bounds.size.x, bounds.size.y) * 0.5 + 6.0
	_target_ring.set_active(true)


func _sprite_bounds() -> Rect2:
	var bounds := Rect2(sprite.offset, Vector2.ZERO)
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation):
		var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		if texture != null:
			bounds.size = texture.get_size()
	if sprite.centered:
		bounds.position -= bounds.size * 0.5
	return bounds


## 承受来自指定单位的伤害，返回实际损失的生命值。
func take_damage(amount: int, source: Character = null) -> int:
	return apply_resolved_damage(prepare_damage(amount, source))


## 提交伤害时消耗护甲或一次抵消，锁定待结算的伤害。
func prepare_damage(amount: int, source: Character = null) -> int:
	if amount <= 0 or health <= 0:
		return 0
	var blocked := _blocked_sources.find(source)
	if blocked >= 0:
		_blocked_sources.remove_at(blocked)
		return 0
	var absorbed := mini(armor, amount)
	armor -= absorbed
	var remaining := amount - absorbed
	var persistent_absorbed := mini(persistent_armor, remaining)
	persistent_armor -= persistent_absorbed
	return remaining - persistent_absorbed


func apply_resolved_damage(amount: int) -> int:
	if amount <= 0 or health <= 0:
		return 0
	var lost := mini(health, amount)
	_flash_hit()
	health -= lost
	if health == 0:
		_on_death()
	return lost


func _flash_hit() -> void:
	if not is_instance_valid(sprite) or not is_inside_tree():
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	sprite.self_modulate = _hit_original_tint * HIT_TINT
	_hit_tween = create_tween()
	_hit_tween.tween_property(sprite, "self_modulate", _hit_original_tint, HIT_TINT_DURATION)


## 令指定敌人的下一次伤害无效。
func block_next_damage_from(source: Character) -> void:
	_blocked_sources.append(source)


## 清除上一回合剩余的伤害无效次数。
func clear_damage_blocks() -> void:
	_blocked_sources.clear()


func _on_death() -> void:
	died.emit(self)
