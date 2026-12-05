@tool
## 同一张牌的某个非 1 级档位：整套替换 [CardData.effects]，不叠加。
class_name CardTier
extends Resource

## 该等级使用的一整套效果。
@export var effects: Array[Effect] = []
## 该等级消耗后生成的符号；留空表示沿用 [member CardData.sequence_replacement]。
@export var sequence_replacement: Array[CardSequence.Symbol] = []
