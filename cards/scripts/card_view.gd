@tool
class_name CardView
extends Control

const UP := &"card_animation/card_up_move"
const DOWN := &"card_animation/card_down_move"

@onready var artwork: Control = $Artwork
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _hovered := false
var hand_card: CardInstance:
	set(value):
		hand_card = value
		var face := get_node_or_null("Artwork") as Control
		if face != null:
			face.mouse_filter = Control.MOUSE_FILTER_PASS if value != null else Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)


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
	var inside := is_visible_in_tree() and (
		artwork.get_global_rect().has_point(cursor)
		or (_hovered and get_global_rect().has_point(cursor))
	)
	if inside == _hovered:
		return
	_hovered = inside
	animation_player.play(UP if _hovered else DOWN)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_instance_valid(hand_card):
		return null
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
	return hand_card
