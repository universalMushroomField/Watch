## 卡牌与收藏品共用的文案工具：中文数字、等级标签。
class_name CardText
extends RefCounted

const NUMERALS := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]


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
