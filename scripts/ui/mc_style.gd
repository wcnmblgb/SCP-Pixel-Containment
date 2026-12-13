extends RefCounted
class_name McStyle
## SCP 模式的 Minecraft 风格 UI 工具：九宫格按钮、硬边像素面板、描边文字、红心血条、泥土背景
## 与肉鸽的 McUiHelper 外观一致，但不依赖 RogueAudio（点击音由调用方用 AudioManager 播）

const TEX_BTN_NORMAL: Texture2D = preload("res://assets/textures/ui/btn_normal.png")
const TEX_BTN_HOVER: Texture2D = preload("res://assets/textures/ui/btn_hover.png")
const TEX_BTN_DISABLED: Texture2D = preload("res://assets/textures/ui/btn_disabled.png")
const TEX_DIRT: Texture2D = preload("res://assets/textures/blocks/dirt.png")

const TEXT_OUTLINE := Color(0.05, 0.05, 0.05)


static func button(btn: Button, font_size := 16) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", _btn_box(TEX_BTN_NORMAL))
	btn.add_theme_stylebox_override("hover", _btn_box(TEX_BTN_HOVER))
	btn.add_theme_stylebox_override("pressed", _btn_box(TEX_BTN_HOVER, Color(0.82, 0.82, 0.82)))
	btn.add_theme_stylebox_override("focus", _btn_box(TEX_BTN_HOVER))
	btn.add_theme_stylebox_override("disabled", _btn_box(TEX_BTN_DISABLED))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.65))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.45))
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.62, 0.66))
	btn.add_theme_color_override("font_outline_color", TEXT_OUTLINE)
	btn.add_theme_constant_override("outline_size", 4)


static func _btn_box(tex: Texture2D, tint := Color.WHITE) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.modulate_color = tint
	box.texture_margin_left = 4.0
	box.texture_margin_top = 4.0
	box.texture_margin_right = 4.0
	box.texture_margin_bottom = 4.0
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


static func panel(bg := Color(0.10, 0.10, 0.12, 0.94), border := Color(0.44, 0.45, 0.50)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(0)
	box.set_content_margin_all(12)
	return box


static func label(text: String, size := 15, color := Color.WHITE) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", TEXT_OUTLINE)
	lbl.add_theme_constant_override("outline_size", 3)
	return lbl


static func bar(color: Color) -> ProgressBar:
	## MC 风格小条：硬边方角 + 2px 深色描边
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(190, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.07, 0.92)
	bg.set_corner_radius_all(0)
	bg.border_color = Color(0, 0, 0, 0.85)
	bg.set_border_width_all(2)
	bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(0)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


static func dirt_background(dim := Color(0.32, 0.32, 0.35), shade_alpha := 0.45) -> Control:
	## 16x16 泥土放大 4 倍平铺 + 压暗，用在暂停/死亡/设置这些全屏菜单上
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tex: Texture2D = TEX_DIRT
	var img := TEX_DIRT.get_image()
	if img != null and not img.is_empty():
		var scaled := img.duplicate() as Image
		scaled.resize(maxi(1, img.get_width() * 4), maxi(1, img.get_height() * 4), Image.INTERPOLATE_NEAREST)
		tex = ImageTexture.create_from_image(scaled)

	var bg := TextureRect.new()
	bg.texture = tex
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.modulate = dim
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, shade_alpha)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shade)
	return holder
