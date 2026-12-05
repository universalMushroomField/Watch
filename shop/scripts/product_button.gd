extends Button

const Sfx := preload("res://components/ui_sfx.gd")

var face := Control.new()
var glow := Panel.new()
var motion := AnimationPlayer.new()
var _card_hover := false


func setup_card(card: CardData, display_scale: float) -> void:
	var view := preload("res://cards/templates/sprite_tscn/default_card.tscn").instantiate() as CardView
	view.show_card(card)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in view.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	setup(view, display_scale, card.face_name())
	tooltip_text = card.face_name() + "\n" + card.description_text()


func setup(visual: Control, display_scale: float, title: String) -> void:
	_set_card_hover(visual is CardView)
	flat = true
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tooltip_text = title
	accessibility_name = title
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base_size := visual.get_combined_minimum_size()
	if base_size.x < 1.0 or base_size.y < 1.0:
		base_size = Vector2(160, 160)
	custom_minimum_size = (base_size * display_scale).round()
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.size = custom_minimum_size
	face.z_index = 1
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)
	face.name = "Face"
	glow.name = "Glow"
	glow.add_theme_stylebox_override("panel", preload("res://public/ui/shop/hover_outline.tres"))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.position = -Vector2.ONE * 2
	glow.size = face.size + Vector2.ONE * 4
	glow.modulate.a = 0
	if visual is CardView:
		visual.set_preview_scale(display_scale)
	else:
		visual.custom_minimum_size = custom_minimum_size
		visual.size = custom_minimum_size
	face.add_child(visual)
	if not visual is CardView:
		# 藏品卡等普通 Control 自带最小尺寸，入树后强制填满商品按钮的 face。
		visual.custom_minimum_size = Vector2.ZERO
		visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.add_child(glow)
	motion.add_animation_library(&"", preload("res://public/animations/cards/selection_hover.tres"))
	add_child(motion)
	if visual is CardView:
		add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
		visual.ready.connect(visual.set_process.bind(false), CONNECT_ONE_SHOT)
	mouse_entered.connect(_update_hover)
	mouse_exited.connect(_update_hover)
	focus_entered.connect(_update_hover)
	focus_exited.connect(_update_hover)


func _set_card_hover(enabled: bool) -> void:
	_card_hover = enabled
	Sfx.tag_hover(self, Sfx.CARD if enabled else Sfx.BUTTON)
	if enabled and not mouse_entered.is_connected(_on_card_hover):
		mouse_entered.connect(_on_card_hover)


func _on_card_hover() -> void:
	if _card_hover:
		Sfx.play_card_hover(self)


func _update_hover() -> void:
	var active := not disabled and (is_hovered() or has_focus())
	if active:
		motion.play(&"hover")
	elif face.position.y < 0.0 or motion.is_playing():
		motion.play_backwards(&"hover")



func mark_unavailable(reason: String) -> void:
	disabled = true
	tooltip_text = reason
	face.modulate = Color(0.58, 0.58, 0.58)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if is_inside_tree():
		_update_hover()
