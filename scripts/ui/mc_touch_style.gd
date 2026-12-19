extends RefCounted
class_name McTouchStyle
## Minecraft 基岩版手机端风格的虚拟摇杆 / 按钮绘制工具
## 半透明磨砂深灰底盘 + 白色细描边 + 浅灰摇杆头，收容与肉鸽两套触控共用

const BASE_FILL := Color(0.10, 0.10, 0.12, 0.34)
const BASE_FILL_HOVER := Color(0.16, 0.16, 0.18, 0.44)
const BASE_BORDER := Color(0.95, 0.95, 0.97, 0.45)
const BASE_BORDER_EDIT := Color(1.0, 0.82, 0.32, 0.95)
const KNOB_FILL := Color(0.82, 0.82, 0.85, 0.48)
const KNOB_BORDER := Color(1.0, 1.0, 1.0, 0.62)
const GUIDE_RING := Color(1.0, 1.0, 1.0, 0.10)
const TEXT_COLOR := Color(1.0, 1.0, 1.0, 0.88)
const DISABLED_COLOR := Color(0.78, 0.78, 0.82, 0.42)


## 画基岩版摇杆：底盘 + 内导向环 + 可拖动摇杆头
static func draw_joystick(ctrl: CanvasItem, center: Vector2, radius: float, knob_offset: Vector2, editing := false) -> void:
	var fill: Color = BASE_FILL_HOVER if _is_hover(ctrl) else BASE_FILL
	ctrl.draw_circle(center, radius, fill)
	var border: Color = BASE_BORDER_EDIT if editing else BASE_BORDER
	ctrl.draw_arc(center, radius, 0.0, TAU, 40, border, 2.0, true)
	# 内导向环：基岩版摇杆底盘里有一圈更淡的刻度环
	ctrl.draw_arc(center, radius * 0.66, 0.0, TAU, 36, GUIDE_RING, 1.0, true)
	# 摇杆头
	var kc: Vector2 = center + knob_offset
	ctrl.draw_circle(kc, radius * 0.44, KNOB_FILL)
	ctrl.draw_arc(kc, radius * 0.44, 0.0, TAU, 24, KNOB_BORDER, 1.5, true)


## 画基岩版圆形按钮：底盘 + 描边 + 文字（可选冷却扇形）
static func draw_button(ctrl: CanvasItem, center: Vector2, radius: float, caption: String, pressed := false, editing := false, cd_ratio := 0.0) -> void:
	var fill: Color = BASE_FILL_HOVER if pressed else BASE_FILL
	ctrl.draw_circle(center, radius, fill)
	var border: Color = BASE_BORDER_EDIT if editing else BASE_BORDER
	ctrl.draw_arc(center, radius, 0.0, TAU, 40, border, 2.0, true)
	if cd_ratio > 0.0:
		# 冷却扇形（顺时针亮起）
		ctrl.draw_arc(center, radius - 2.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - cd_ratio), 28, Color(0.55, 0.92, 1.0, 0.5), 3.0)
	var font := ThemeDB.fallback_font
	var size := 14
	var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var col: Color = TEXT_COLOR if cd_ratio <= 0.0 else DISABLED_COLOR
	ctrl.draw_string(font, center - Vector2(w * 0.5, -size * 0.36), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func _is_hover(ctrl: CanvasItem) -> bool:
	if ctrl is Control:
		return (ctrl as Control).has_meta("mc_hover") and bool((ctrl as Control).get_meta("mc_hover"))
	return false
