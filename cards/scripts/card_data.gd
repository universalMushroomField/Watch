@tool
## 可在编辑器中配置的卡牌定义，同一份资源可在卡组中重复使用。
##
## 一张牌有 1-3 级：1 级用 [member effects]，2/3 级用 [member tiers] 里的
## [CardTier] 整套替换效果（不叠加）。卡组里每一格是一份独立副本，
## 等级与「攻标记」「援助」写在副本的 metadata 上，不会污染奖励池里的原始资源。
class_name CardData
extends Resource

## 卡牌类型，决定打出时是否向序列顶加入红或蓝符号。
## 枚举顺序与 `.tres` 里存的 `kind = 0/1/2` 绑定，不要调换。
enum Kind { RED, BLUE, SPECIAL }

## 等级上限；与 [member tiers] 的长度无关，档位缺失时按最高档处理。
const MAX_LEVEL := 3

## 卡组副本上记录当前等级的 metadata 键。
const META_LEVEL := &"card_level"
## 卡组副本上记录原始 `.tres` 路径的 metadata 键，存档靠它还原资源。
const META_ORIGIN := &"origin_path"
## 攻标记：打出后向序列加入 1 个攻。
const META_ATTACK_MARK := &"attack_mark"
## 援助标记：每场战斗第一次打出时生命上限 +1。
const META_ASSIST := &"assist"

## 卡牌标识。
@export var id: StringName
## 界面上显示的卡牌名称，不含等级；等级由 [method face_name] 拼接。
@export var display_name: String:
	set(value):
		display_name = value
		emit_changed()
## 仅用于没有效果的占位卡（例如奖励界面的「三选一」入口）的附注文字。
@export_multiline var display_note: String = ""
## 卡面中间区域的插画；留空时卡面显示类型占位符号。
@export var art: Texture2D:
	set(value):
		art = value
		emit_changed()
## 这张牌所属的类型。
@export var kind: Kind = Kind.SPECIAL
## 出牌时消耗的连续子序列，按从序列顶到序列尾的方向填写。
@export var sequence_cost: Array[CardSequence.Symbol] = []
## 启用后费用只能从序列顶消耗。
@export var cost_at_top: bool = false
## 消耗后在原位置插入的符号。
@export var sequence_replacement: Array[CardSequence.Symbol] = []
## 结算时额外抽取的牌数。
@export var extra_draw: int = 0
## 启用后，卡牌打出并结算完效果后进入除外堆。
@export var exhaust_on_play: bool = false
## 1 级打出时按数组顺序执行的卡牌效果。
@export var effects: Array[Effect] = []
## 2 级、3 级各一整套效果：下标 0 是 2 级，下标 1 是 3 级。
@export var tiers: Array[CardTier] = []


## 这张牌能达到的最高等级。
func max_level() -> int:
	return mini(MAX_LEVEL, 1 + tiers.size())


## 副本上的当前等级，1 级不需要写 metadata。
func slot_level() -> int:
	return clampi(int(get_meta(META_LEVEL, 1)), 1, max_level())


## 写入当前等级；超出本牌上限时按上限截断。
func set_slot_level(value: int) -> void:
	set_meta(META_LEVEL, clampi(value, 1, max_level()))


## 是否已经到本牌最高等级。
func is_max_level() -> bool:
	return slot_level() >= max_level()


## 卡牌原始 `.tres` 路径；副本靠 metadata 记住它，存档不会丢牌。
func origin_path() -> String:
	var stored := String(get_meta(META_ORIGIN, ""))
	return stored if not stored.is_empty() else resource_path


## 指定档位的配置，1 级或越界时返回 null。
func tier_at(level: int) -> CardTier:
	var index := level - 2
	if index < 0 or index >= tiers.size():
		return null
	return tiers[index]


## 指定等级实际生效的效果；[param level] 小于 0 表示用当前等级。
func effects_at(level: int = -1) -> Array[Effect]:
	var tier := tier_at(slot_level() if level < 0 else level)
	return tier.effects if tier != null else effects


## 指定等级消耗后生成的符号；[param level] 小于 0 表示用当前等级。
func replacement_at(level: int = -1) -> Array[CardSequence.Symbol]:
	var tier := tier_at(slot_level() if level < 0 else level)
	if tier != null and not tier.sequence_replacement.is_empty():
		return tier.sequence_replacement
	return sequence_replacement


## 这张牌当前是否需要玩家指定单个目标。
func requires_target() -> bool:
	return requires_target_at()


## 指定等级是否需要目标；[param level] 小于 0 表示用当前等级。
func requires_target_at(level: int = -1) -> bool:
	for effect in effects_at(level):
		if effect != null and effect.requires_target():
			return true
	return false


## 界面上显示的名称，1 级以上带等级后缀。
func face_name() -> String:
	return display_name + CardText.level_suffix(slot_level())


## 由效果自动生成的说明；等级、攻标记、援助都体现在文案里。
## [param context] 留空时读当前对局的加成（藏品等），让卡面数字和实际结算一致。
func description_text(context: Dictionary = {}) -> String:
	var bonuses := context if not context.is_empty() else CardText.bonus()
	var clauses := PackedStringArray()
	if not display_note.is_empty():
		clauses.append(display_note)
	var cost := _cost_clause()
	if not cost.is_empty():
		clauses.append(cost)
	for effect in effects_at():
		if effect == null:
			continue
		var text := effect.describe(bonuses)
		if not text.is_empty():
			clauses.append(text)
	var replacement := _replacement_clause()
	if not replacement.is_empty():
		clauses.append(replacement)
	if has_meta(META_ATTACK_MARK):
		clauses.append("打出后向序列加入 1 个%s。" % GameText.shared().symbol_red_name)
	if has_meta(META_ASSIST):
		clauses.append("援助：每场战斗第一次打出时，生命上限 +1。")
	if extra_draw > 0:
		clauses.append("额外抽%s张牌。" % CardText.numeral(extra_draw))
	if exhaust_on_play:
		clauses.append("打出后本场除外。")
	return "\n".join(clauses)


## 复制出一份可独立升降级的卡组副本，同时记住来源路径与标记。
## [param level] 小于 0 表示沿用当前等级；[param origin] 为空时沿用已有来源。
func duplicate_slot(level: int = -1, origin: String = "") -> CardData:
	var copy := duplicate() as CardData
	copy.set_meta(META_LEVEL, 1)
	var resolved := origin if not origin.is_empty() else origin_path()
	if not resolved.is_empty():
		copy.set_meta(META_ORIGIN, resolved)
	for key in [META_ATTACK_MARK, META_ASSIST]:
		if has_meta(key):
			copy.set_meta(key, true)
	copy.set_slot_level(slot_level() if level < 0 else level)
	return copy


## 升一级后的新副本；已到上限时返回当前等级的副本。
func upgraded() -> CardData:
	return duplicate_slot(mini(slot_level() + 1, max_level()))


## 存档用的最小结构：来源路径 + 等级 + 标记。
func to_storage_dict() -> Dictionary:
	return {
		"path": origin_path(),
		"level": slot_level(),
		"attack_mark": has_meta(META_ATTACK_MARK),
		"assist": has_meta(META_ASSIST),
	}


## 从存档结构还原一份卡组副本，资源缺失时返回 null。
static func from_storage_dict(data: Dictionary) -> CardData:
	var path := String(data.get("path", ""))
	var card: CardData = load(path) as CardData if not path.is_empty() else null
	if card == null:
		return null
	var copy := card.duplicate_slot(int(data.get("level", 1)))
	if bool(data.get("attack_mark", false)):
		copy.set_meta(META_ATTACK_MARK, true)
	if bool(data.get("assist", false)):
		copy.set_meta(META_ASSIST, true)
	return copy


func _cost_clause() -> String:
	if sequence_cost.is_empty():
		return ""
	var verb := "消耗序列顶的%s" if cost_at_top else "消耗任意位置的%s"
	return verb % _symbol_text(sequence_cost, false)


func _replacement_clause() -> String:
	var symbols := replacement_at()
	if symbols.is_empty():
		return ""
	return "在原位置生成%s。" % _symbol_text(symbols, true)


## 把符号数组写成「攻守」这样的连写；[param counted] 为真时相同符号用中文数字计数。
func _symbol_text(symbols: Array, counted: bool) -> String:
	if symbols.is_empty():
		return ""
	var copy := GameText.shared()
	var same := true
	for symbol in symbols:
		if symbol != symbols[0]:
			same = false
			break
	if counted and same and symbols.size() > 1:
		return "%s个%s" % [CardText.numeral(symbols.size()), copy.symbol_name(symbols[0])]
	var text := ""
	for symbol in symbols:
		text += copy.symbol_name(symbol)
	return text
