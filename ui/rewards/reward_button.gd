extends Button

const FACE := preload("res://cards/templates/sprite_tscn/default_card.tscn")
@onready var preview: Control = $Preview
signal taken
var take_progress := 0.0:
	set(value):
		take_progress = value
		position.y = -44.0 * value
		modulate.a = 1.0 - value
var collect: Callable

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
		var visual := visual_scene.instantiate()
		if visual is CanvasItem:
			preview.add_child(visual)
			if visual is CardView:
				visual.show_card(card)
				visual.set_process(false)
				visual.ready.connect(func() -> void: visual.set_process(false), CONNECT_ONE_SHOT)
				mouse_entered.connect(visual.set_hovered.bind(true))
				mouse_exited.connect(visual.set_hovered.bind(false))
				var available := preview.size - Vector2(8, 12)
				var fit := minf(available.x / visual.size.x, available.y / visual.size.y)
				visual.scale = Vector2(fit, fit)
			elif visual is CollectibleCard:
				visual.item = item
			if visual is Control:
				visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
				for child in visual.find_children("*", "Control", true, false):
					(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
				visual.position = (preview.size - visual.size * visual.scale) * 0.5
			elif visual is Node2D:
				visual.position = preview.size * 0.5
				if visual is Sprite2D and visual.texture != null:
					var extent: Vector2 = visual.get_rect().size * visual.scale.abs()
					if extent.x > 0 and extent.y > 0:
						visual.scale *= minf(preview.size.x / extent.x, preview.size.y / extent.y)
		else:
			push_warning("奖励预览需要二维场景：" + visual_scene.resource_path)
			visual.free()
	pressed.connect(_claim)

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
