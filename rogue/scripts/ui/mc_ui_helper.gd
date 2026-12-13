extends RefCounted
class_name McUiHelper
## MC 风格 UI 样式辅助工具：复用原版按钮九宫格贴图与像素硬边面板样式

const TEX_BTN_NORMAL: Texture2D = preload("res://assets/textures/ui/btn_normal.png")
const TEX_BTN_HOVER: Texture2D = preload("res://assets/textures/ui/btn_hover.png")
const TEX_BTN_DISABLED: Texture2D = preload("res://assets/textures/ui/btn_disabled.png")


static func style_button(btn: Button) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", _make_btn_box(TEX_BTN_NORMAL))
	btn.add_theme_stylebox_override("hover", _make_btn_box(TEX_BTN_HOVER))
	btn.add_theme_stylebox_override("pressed", _make_btn_box(TEX_BTN_HOVER, Color(0.85, 0.85, 0.85)))
	btn.add_theme_stylebox_override("focus", _make_btn_box(TEX_BTN_HOVER))
	btn.add_theme_stylebox_override("disabled", _make_btn_box(TEX_BTN_DISABLED))

	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.65))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.45))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.08))
	btn.add_theme_constant_override("outline_size", 4)

	if not btn.pressed.is_connected(_play_click):
		btn.pressed.connect(_play_click)


static func _make_btn_box(tex: Texture2D, tint: Color = Color.WHITE) -> StyleBoxTexture:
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


static func make_panel_box(bg_color: Color = Color(0.11, 0.11, 0.13, 0.94), border_color: Color = Color(0.55, 0.55, 0.60)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(3)
	box.set_corner_radius_all(2)
	box.set_content_margin_all(16)
	return box


static func describe_option_badge(opt: Dictionary, prefix: String = "") -> Dictionary:
	var otype: String = str(opt.get("type", ""))
	var is_replace: bool = bool(opt.get("is_replace", false))
	var is_new: bool = bool(opt.get("is_new", false))
	var next_lv: int = int(opt.get("next_level", 1))
	if otype == "evolution":
		return {
			"tag_text": "%s二合一进化！" % prefix,
			"tag_color": Color(1.0, 0.82, 0.28),
			"border_color": Color(1.0, 0.48, 0.14),
			"bg_color": Color(0.20, 0.10, 0.10, 1.0),
		}
	if otype == "enchant":
		var tag: String = "%s附魔替换" % prefix if is_replace else "%s附魔书" % prefix
		var col: Color = Color(0.95, 0.60, 1.0) if is_replace else Color(0.78, 0.58, 1.0)
		return {
			"tag_text": tag,
			"tag_color": col,
			"border_color": Color(0.72, 0.34, 0.98),
			"bg_color": Color(0.15, 0.11, 0.22, 1.0),
		}
	if otype == "consumable":
		return {
			"tag_text": "%s黄金补给" % prefix,
			"tag_color": Color(0.45, 1.0, 0.45),
			"border_color": Color(0.45, 1.0, 0.50),
			"bg_color": Color(0.14, 0.15, 0.19, 1.0),
		}
	if is_replace:
		return {
			"tag_text": "%s满级替换 (Lv.%d)" % [prefix, next_lv],
			"tag_color": Color(1.0, 0.58, 1.0),
			"border_color": Color(0.95, 0.45, 0.95),
			"bg_color": Color(0.16, 0.13, 0.20, 1.0),
		}
	if is_new:
		return {
			"tag_text": "%s新解锁!" % prefix,
			"tag_color": Color(1.0, 0.88, 0.30),
			"border_color": Color(0.95, 0.80, 0.25),
			"bg_color": Color(0.14, 0.15, 0.19, 1.0),
		}
	return {
		"tag_text": "%sLv.%d -> Lv.%d" % [prefix, next_lv - 1, next_lv],
		"tag_color": Color(0.55, 0.92, 1.0),
		"border_color": Color(0.45, 0.82, 0.95),
		"bg_color": Color(0.14, 0.15, 0.19, 1.0),
	}


static func build_option_icon_box(opt: Dictionary, box_size: float = 64.0) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(box_size, box_size)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var icon := TextureRect.new()
	icon.texture = load(str(opt.get("icon", "")))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.anchor_right = 1.0
	icon.anchor_bottom = 1.0
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	holder.add_child(icon)

	var otype: String = str(opt.get("type", ""))
	if otype == "evolution":
		var bsz: float = maxf(20.0, box_size * 0.36)
		var mat_paths: Array[String] = [str(opt.get("mat_a_icon", "")), str(opt.get("mat_b_icon", ""))]
		var positions: Array[Vector2] = [
			Vector2(-4.0, box_size - bsz + 4.0),
			Vector2(box_size - bsz + 4.0, box_size - bsz + 4.0),
		]
		for i in range(2):
			if mat_paths[i] == "":
				continue
			holder.add_child(_make_mini_badge_box(mat_paths[i], positions[i], bsz, Color(1.0, 0.62, 0.22)))
	elif otype == "enchant":
		var lapis_path: String = str(opt.get("badge_icon", ""))
		if lapis_path != "":
			var lapis := TextureRect.new()
			lapis.texture = load(lapis_path)
			lapis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var lsz: float = maxf(18.0, box_size * 0.34)
			lapis.position = Vector2(-2.0, -2.0)
			lapis.size = Vector2(lsz, lsz)
			lapis.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			holder.add_child(lapis)
		var target_path: String = str(opt.get("target_icon", ""))
		if target_path != "":
			var bsz: float = maxf(24.0, box_size * 0.44)
			holder.add_child(_make_mini_badge_box(target_path, Vector2(box_size - bsz + 4.0, box_size - bsz + 4.0), bsz, Color(0.75, 0.42, 1.0)))
	return holder


static func _make_mini_badge_box(icon_path: String, pos: Vector2, bsz: float, border_col: Color) -> PanelContainer:
	var badge_bg := PanelContainer.new()
	badge_bg.position = pos
	badge_bg.size = Vector2(bsz, bsz)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.12, 0.95)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_content_margin_all(2)
	badge_bg.add_theme_stylebox_override("panel", sb)
	var t_icon := TextureRect.new()
	t_icon.texture = load(icon_path)
	t_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge_bg.add_child(t_icon)
	return badge_bg


static func _play_click() -> void:
	RogueAudio.play("click", -6.0, 1.0, 0.03)
