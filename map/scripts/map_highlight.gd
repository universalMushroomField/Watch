class_name MapHighlight
extends MeshInstance3D

## 标记形态。
enum Kind {
	## 还能前往的节点：细实线环，轻微呼吸。
	REACHABLE,
	## 鼠标指向的节点：更粗、更亮的环。
	HOVER,
	## 玩家所在节点：节点上方的向下箭头。
	CURRENT,
}

## 每种形态的环参数，键名与着色器的 uniform 一致。半径与线宽的单位是贴片 UV，
## 贴片边长 2.4（世界单位），所以 1 UV = 2.4 世界单位：半径必须小于 0.5，否则环会被贴片边缘切掉。
const KIND_STYLE := {
	Kind.REACHABLE: {
		"ring_radius": 0.354,
		"ring_width": 0.0375,
		"inner_ring_radius": 0.0,
		"inner_ring_width": 0.0,
		"disc_radius": 0.0,
		"disc_feather": 0.02,
		"dash_count": 0.0,
		"dash_speed": 0.0,
		"pulse_speed": 2.2,
		"pulse_amount": 0.08,
		"pulse_alpha": 0.35,
	},
	Kind.HOVER: {
		"ring_radius": 0.383,
		"ring_width": 0.064,
		"inner_ring_radius": 0.0,
		"inner_ring_width": 0.0,
		"disc_radius": 0.0,
		"disc_feather": 0.02,
		"dash_count": 0.0,
		"dash_speed": 0.0,
		"pulse_speed": 3.4,
		"pulse_amount": 0.05,
		"pulse_alpha": 0.3,
	},

}

## 当前形态。
var kind: Kind = Kind.REACHABLE


func _ready() -> void:
	visible = false


## 显示标记。[param next_kind] 决定形状，[param color] 是圆底与环的填充色，
## [param stroke_color] 只换环的颜色（玩家节点用近白色的环压在红底上）；留空表示与 [param color] 同色。
func apply(next_kind: Kind, color: Color, stroke_color: Color = Color.TRANSPARENT) -> void:
	var material := material_override as ShaderMaterial
	if material == null:
		return
	kind = next_kind
	material.set_shader_parameter("current_arrow", next_kind == Kind.CURRENT)
	var style: Dictionary = KIND_STYLE.get(next_kind, {})
	for uniform in style:
		material.set_shader_parameter(uniform, style[uniform])
	material.set_shader_parameter("fill_color", color if stroke_color.a <= 0.0 else stroke_color)
	material.set_shader_parameter("disc_color", color)
	visible = true


## 隐藏标记。
func clear() -> void:
	visible = false
