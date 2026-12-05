extends CanvasLayer

const PALETTE: ColorPalette = preload("res://public/color_base.tres")


func _ready() -> void:
	# Pack 32 blue slices side by side. A single lookup protects the ramp of
	# palette-authored pixels even when the screen copy rounds a channel.
	var mask := Image.create_empty(1024, 32, false, Image.FORMAT_L8)
	mask.fill(Color.BLACK)
	for color in PALETTE.colors:
		mask.set_pixel((color.b8 >> 3) * 32 + (color.r8 >> 3), color.g8 >> 3, Color.WHITE)
	var dither := $ColorDither.material as ShaderMaterial
	dither.set_shader_parameter("palette_mask", ImageTexture.create_from_image(mask))
