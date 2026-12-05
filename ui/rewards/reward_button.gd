extends Button

const FACE := preload("res://cards/templates/sprite_tscn/default_card.tscn")
const STAMP := preload("res://public/ui/kit/result_stamp_fix.png")
const SLOT_STYLE := preload("res://public/ui/styles/cardslot.tres")
@onready var preview: Control = $Preview
signal taken
var take_progress := 0.0:
	set(value):
		take_progress = value
		position.y = -44.0 * value
		modulate.a = 1.0 - value
var collect: Callable
var hover_motion: AnimationPlayer

func configure(category: String, title: String, scene: PackedScene, grant: Callable, card: CardData = null, item: Collectible = null) -> void:
	$Category.text = category
	$Title.text = title
	collect = grant
	var visual_scene := scene
	if item != null:
		visual_scene = item.card_scene
	elif card != null:
		visual_scene = FACE
	if visual_scene != null:
		if item != null:
			var stamp := TextureRect.new()
			stamp.name = "CollectibleStamp"
			stamp.texture = STAMP
			stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stamp.modulate = Color(1, 1, 1, 0.68)
			preview.add_child(stamp)
		var visual := visual_scene.instantiate()
		if visual is CanvasItem:
			preview.add_child(visual)
			if visual is CardView:
				visual.show_card(card)
				visual.set_process(false)
				_enable_choice_hover()
				var available := preview.size - Vector2(8, 12)
				var fit := minf(available.x / visual.size.x, available.y / visual.size.y)
				visual.set_preview_scale(fit)
			elif visual is CollectibleCard:
				visual.item = item
			if visual is Control:
				visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
				for child in visual.find_children("*", "Control", true, false):
					(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
				visual.position = ((preview.size - visual.size * visual.scale) * 0.5).round()
			elif visual is Node2D:
				visual.position = (preview.size * 0.5).round()
				if visual is Sprite2D and visual.texture != null:
					var extent: Vector2 = visual.get_rect().size * visual.scale.abs()
					if extent.x > 0 and extent.y > 0:
						visual.scale *= minf(preview.size.x / extent.x, preview.size.y / extent.y)
		else:
			push_warning("奖励预览需要二维场景：" + visual_scene.resource_path)
			visual.free()
	if item != null:
		pressed.connect(preload("res://ui/rewards/acquisition_detail.gd").present.bind(self, item, _claim))
	else:
		pressed.connect(_claim)

func _enable_choice_hover() -> void:
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	# The button remains a stationary hit target while its complete reward face lifts.
	var face := Panel.new()
	face.name = "Face"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_theme_stylebox_override("panel", SLOT_STYLE)
	add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flat = true
	for child in [preview, $Category, $Title, $Action]:
		child.reparent(face, false)
	var glow := Panel.new()
	glow.name = "Glow"
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.add_theme_stylebox_override("panel", preload("res://public/ui/shop/hover_outline.tres"))
	glow.modulate.a = 0.0
	face.add_child(glow)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hover_motion = AnimationPlayer.new()
	hover_motion.add_animation_library(&"", preload("res://public/animations/cards/selection_hover.tres"))
	add_child(hover_motion)
	mouse_entered.connect(_update_choice_hover)
	mouse_exited.connect(_update_choice_hover)
	focus_entered.connect(_update_choice_hover)
	focus_exited.connect(_update_choice_hover)


func _update_choice_hover() -> void:
	if not disabled and (is_hovered() or has_focus()):
		hover_motion.play(&"hover")
	elif hover_motion.is_playing() or $Face.position.y < 0.0:
		hover_motion.play_backwards(&"hover")


func _claim() -> void:
	if disabled:
		return
	disabled = true
	collect.call()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Motion.play("take")
	await $Motion.animation_finished
	hide()
	taken.emit()
	queue_free()
