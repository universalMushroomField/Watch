## 卡牌与收藏品共用的文案工具：中文数字、等级标签。
class_name CardText
extends RefCounted

const NUMERALS := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]

## 当前对局给卡牌数值的加成，由 [RunState] 在开局时挂上；不在对局里时无效，
## 卡面就只写卡牌自己的数值。
static var bonus_provider := Callable()


## 取当前加成：damage_bonus / armor_bonus / armored_damage_bonus。
static func bonus() -> Dictionary:
	if not bonus_provider.is_valid():
		return {}
	var context: Variant = bonus_provider.call()
	return context if context is Dictionary else {}


## 带单位的数值写法：有加成时写成「7点伤害（5 + 2）」，先写本体再加外来的部分，
## 不解释加成从哪来（同一个数字可能来自藏品、事件或支援）。
static func with_bonus(base: int, addition: int, unit: String) -> String:
	if addition <= 0:
		return "%d%s" % [maxi(base, 0), unit]
	return "%d%s（%d + %d）" % [maxi(base + addition, 0), unit, base, addition]


## 把 0-10 转成中文数字，超出范围直接返回阿拉伯数字。
static func numeral(value: int) -> String:
	if value >= 0 and value < NUMERALS.size():
		return NUMERALS[value]
	return str(value)


## 等级标签，用于卡名后与角标。1 级也显示，玩家始终看得到档位。
static func level_suffix(level: int) -> String:
	return " Lv%d" % maxi(level, 1)


## 角标文字。
static func level_badge(level: int) -> String:
	return "Lv%d" % maxi(level, 1)
