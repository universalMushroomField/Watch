@tool
class_name CardView
extends Control

signal hover_changed(hovered: bool)
signal drag_started(card: CardInstance)
signal drag_ended

const UP := &"card_animation/card_up_move"
const DOWN := &"card_animation/card_down_move"

@onready var artwork: Control = $Artwork
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _hovered := false
var _visible_before_drag := true
var _preview_font_sizes: Dictionary[Label, int] = {}
var hand_card: CardInstance:
	set(value):
		hand_card = value
		var face := get_node_or_null("Artwork") as Control
		if face != null:
			face.mouse_filter = Control.MOUSE_FILTER_PASS if value != null else Control.MOUSE_FILTER_IGNORE
		if is_node_ready():
			_update_hand_hover()


func _ready() -> void:
	_update_hand_hover()


## Lay out fixed previews at their destination size so glyphs and borders render on the pixel grid.
func set_preview_scale(factor: float) -> void:
	if _preview_font_sizes.is_empty():
		for label: Label in [$Artwork/CardName, $Artwork/ArtFrame/ArtGlyph, $Artwork/Description]:
			_preview_font_sizes[label] = label.get_theme_font_size(&"font_size")
	for label: Label in _preview_font_sizes:
		label.add_theme_font_size_override(&"font_size", maxi(1, roundi(_preview_font_sizes[label] * factor)))
	custom_minimum_size = (Vector2(128, 192) * factor).round()
	size = custom_minimum_size


func _update_hand_hover() -> void:
	# 非手牌的卡面（角色选择、牌堆浏览）也保留悬停动画；是否可拖动仍由
	# hand_card 决定，因此这里不再把手牌作为唯一条件。
	var can_hover := not Engine.is_editor_hint()
	set_process(can_hover)
	if not can_hover and (_hovered or animation_player.is_playing()):
		_hovered = false
		hover_changed.emit(false)
		animation_player.stop()
		artwork.position = Vector2.ZERO


## 供把卡面放进按钮的界面（奖励预览、三选一弹窗）驱动悬停动画。
func set_hovered(value: bool) -> void:
	if Engine.is_editor_hint() or _hovered == value:
		return
	_hovered = value
	hover_changed.emit(_hovered)
	animation_player.play(UP if _hovered else DOWN)


func show_card(card: CardData) -> void:
	if card == null:
		$Artwork/CardName.text = ""
		$Artwork/Description.text = ""
		$Artwork/ArtFrame/ArtTexture.texture = null
		$Artwork/ArtFrame/ArtTexture.hide()
		$Artwork/ArtFrame/ArtGlyph.text = ""
		tooltip_text = ""
		return
	$Artwork/CardName.text = card.display_name
	$Artwork/Description.text = card.description
	$Artwork/ArtFrame/ArtTexture.texture = card.art
	$Artwork/ArtFrame/ArtTexture.visible = card.art != null
	$Artwork/ArtFrame/ArtGlyph.visible = card.art == null
	$Artwork/ArtFrame/ArtGlyph.text = _kind_glyph(card.kind)
	$Artwork/ArtFrame/ArtGlyph.add_theme_color_override("font_color", _kind_color(card.kind))
	tooltip_text = card.display_name + "\n" + card.description
	mouse_filter = Control.MOUSE_FILTER_PASS


func _kind_glyph(kind: CardData.Kind) -> String:
	var copy := GameText.shared()
	match kind:
		CardData.Kind.RED:
			return copy.symbol_red_name
		CardData.Kind.BLUE:
			return copy.symbol_blue_name
	return "术"


func _kind_color(kind: CardData.Kind) -> Color:
	match kind:
		CardData.Kind.RED:
			return Color(0.7254902, 0.50196078, 0.53333333, 1)
		CardData.Kind.BLUE:
			return Color(0.44705882, 0.58431373, 0.64313725, 1)
	return Color(0.83529412, 0.83921569, 0.60784314, 1)


func _process(_delta: float) -> void:
	var cursor := get_global_mouse_position()
	var hovered_control := get_viewport().gui_get_hovered_control()
	var owns_pointer := true
	if hovered_control != null:
		owns_pointer = hovered_control == self or is_ancestor_of(hovered_control)
	var inside := is_visible_in_tree() and owns_pointer and (
		artwork.get_global_rect().has_point(cursor)
		or (_hovered and get_global_rect().has_point(cursor))
	)
	if inside == _hovered:
		return
	_hovered = inside
	hover_changed.emit(_hovered)
	animation_player.play(UP if _hovered else DOWN)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		visible = _visible_before_drag
		drag_ended.emit()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_instance_valid(hand_card):
		return null
	drag_started.emit(hand_card)
	var preview := duplicate() as CardView
	preview.hand_card = null
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.set_process(false)
	preview.get_node("Artwork").position = Vector2.ZERO
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(preview)
	preview.position = -size * 0.5
	set_drag_preview(holder)
	_visible_before_drag = visible
	hide()
	return hand_card
