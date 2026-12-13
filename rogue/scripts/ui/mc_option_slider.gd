extends Control
class_name McOptionSlider
## Minecraft 原版风格选项滑块：使用原版 slider / slider_handle 像素切图，文字居中叠印且支持点拖与方向键步进

signal value_preview(new_value: float)
signal value_committed(new_value: float)

const TEX_SLIDER: Texture2D = preload("res://assets/textures/ui/slider.png")
const TEX_SLIDER_HOVER: Texture2D = preload("res://assets/textures/ui/slider_hover.png")
const TEX_HANDLE: Texture2D = preload("res://assets/textures/ui/slider_handle.png")
const TEX_HANDLE_HOVER: Texture2D = preload("res://assets/textures/ui/slider_handle_hover.png")

@export var option_label: String = "选项"
@export var bus_key: String = ""

var value: float = 1.0
var _hovered: bool = false
var _dragging: bool = false
var _sb_normal: StyleBoxTexture = null
var _sb_hover: StyleBoxTexture = null
var _text_lbl: Label = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(360, 42)

	_sb_normal = _make_track_box(TEX_SLIDER)
	_sb_hover = _make_track_box(TEX_SLIDER_HOVER)

	_text_lbl = Label.new()
	_text_lbl.anchor_right = 1.0
	_text_lbl.anchor_bottom = 1.0
	_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_lbl.add_theme_font_size_override("font_size", 17)
	_text_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.08))
	_text_lbl.add_theme_constant_override("outline_size", 4)
	add_child(_text_lbl)

	mouse_entered.connect(func() -> void:
		_hovered = true
		_refresh_visual()
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		_refresh_visual()
	)
	focus_entered.connect(_refresh_visual)
	focus_exited.connect(_refresh_visual)
	_refresh_visual()


func _make_track_box(tex: Texture2D) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.texture_margin_left = 4.0
	box.texture_margin_top = 4.0
	box.texture_margin_right = 4.0
	box.texture_margin_bottom = 4.0
	return box


func set_option_value(val: float) -> void:
	value = clampf(val, 0.0, 1.0)
	_refresh_visual()


func _is_highlighted() -> bool:
	return _hovered or _dragging or has_focus()


func _refresh_visual() -> void:
	if _text_lbl != null:
		var pct: int = roundi(value * 100.0)
		var val_text: String = "关闭" if pct <= 0 else "%d%%" % pct
		_text_lbl.text = "%s：%s" % [option_label, val_text]
		_text_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 0.65) if _is_highlighted() else Color.WHITE)
	queue_redraw()


func _draw() -> void:
	var track_sb: StyleBoxTexture = _sb_hover if _is_highlighted() else _sb_normal
	if track_sb != null:
		track_sb.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	var handle_w: float = clampf(roundf(size.y * 0.4), 12.0, 20.0)
	var span: float = maxf(1.0, size.x - handle_w)
	var hx: float = clampf(value, 0.0, 1.0) * span
	var handle_tex: Texture2D = TEX_HANDLE_HOVER if _is_highlighted() else TEX_HANDLE
	draw_texture_rect(handle_tex, Rect2(hx, 0.0, handle_w, size.y), false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				_dragging = true
				_apply_from_x(mb.position.x, false)
				accept_event()
			elif _dragging:
				_dragging = false
				_apply_from_x(mb.position.x, true)
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_apply_from_x(mm.position.x, false)
		accept_event()
	elif event.is_action_pressed("ui_left"):
		_nudge(-0.05)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		_nudge(0.05)
		accept_event()


func _apply_from_x(pos_x: float, is_commit: bool) -> void:
	var handle_w: float = clampf(roundf(size.y * 0.4), 12.0, 20.0)
	var span: float = maxf(1.0, size.x - handle_w)
	var ratio: float = clampf((pos_x - handle_w * 0.5) / span, 0.0, 1.0)
	ratio = roundf(ratio * 100.0) / 100.0
	var changed: bool = not is_equal_approx(ratio, value)
	value = ratio
	_refresh_visual()
	if changed:
		value_preview.emit(value)
	if is_commit:
		value_committed.emit(value)


func _nudge(delta_val: float) -> void:
	var next_v: float = clampf(roundf((value + delta_val) * 20.0) / 20.0, 0.0, 1.0)
	if not is_equal_approx(next_v, value):
		value = next_v
		_refresh_visual()
		value_preview.emit(value)
		value_committed.emit(value)
