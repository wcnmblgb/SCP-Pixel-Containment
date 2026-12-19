extends Control
## 主菜单：Minecraft 原版风格（4 倍放大的泥土平铺背景 + 九宫格按钮 + 描边标题）

const ACCENT := Color(0.45, 0.96, 0.35)
const SUB_COLOR := Color(1.0, 0.92, 0.55)

const TEX_DIRT: Texture2D = preload("res://assets/textures/blocks/dirt.png")
const TEX_BTN_NORMAL: Texture2D = preload("res://assets/textures/ui/btn_normal.png")
const TEX_BTN_HOVER: Texture2D = preload("res://assets/textures/ui/btn_hover.png")
const TEX_BTN_DISABLED: Texture2D = preload("res://assets/textures/ui/btn_disabled.png")

const ICON_ROW: Array[Array] = [
	["res://assets/textures/items/nether_star.png", 44.0],
	["res://assets/textures/items/shield.png", 44.0],
	["res://assets/textures/items/book_enchanted.png", 44.0],
	["res://assets/textures/items/immortal_totem.png", 44.0],
	["res://assets/textures/items/diamond.png", 44.0],
]

var _continue_button: Button
var _delete_button: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	GameState.suspended = false
	Settings.apply_audio()
	_build()


func _build() -> void:
	_build_dirt_bg()
	_build_center()
	_build_footer()


func _build_dirt_bg() -> void:
	# 16x16 泥土放大 4 倍再平铺，得到 MC 主菜单那种 64px 一格的背景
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
	bg.modulate = Color(0.32, 0.32, 0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 四边压暗，模仿 MC 菜单的暗角
	var vignette := ColorRect.new()
	vignette.color = Color(0.0, 0.0, 0.0, 0.28)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)


func _build_center() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_theme_constant_override("separation", 16)
	column.add_child(icon_row)
	for entry: Array in ICON_ROW:
		var rect := TextureRect.new()
		var icon_path: String = entry[0]
		if ResourceLoader.exists(icon_path):
			rect.texture = load(icon_path)
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.custom_minimum_size = Vector2(entry[1], entry[1])
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_row.add_child(rect)

	var title := Label.new()
	title.text = "SCP：像素收容"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	title.add_theme_constant_override("outline_size", 7)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Site-19 · D级人员 D-9341"
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", SUB_COLOR)
	subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	subtitle.add_theme_constant_override("outline_size", 4)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	column.add_child(spacer)

	var start_button := _button("开始新游戏", true, Color.WHITE)
	start_button.pressed.connect(_on_start)
	column.add_child(start_button)

	var continue_button := _button("继续游戏", GameState.has_save(), Color.WHITE)
	continue_button.pressed.connect(_on_continue)
	column.add_child(continue_button)
	_continue_button = continue_button

	var rogue_button := _button("肉鸽模式：我的世界幸存者", true, Color(0.55, 0.96, 1.0))
	rogue_button.pressed.connect(_on_rogue)
	column.add_child(rogue_button)

	var settings_button := _button("选项设置", true, Color.WHITE)
	settings_button.pressed.connect(_on_settings)
	column.add_child(settings_button)

	var delete_button := _button("删除存档", GameState.has_save() or _has_rogue_save(), Color(1.0, 0.62, 0.62))
	delete_button.pressed.connect(_on_delete_save)
	column.add_child(delete_button)
	_delete_button = delete_button

	var quit_button := _button("退出游戏", true, Color.WHITE)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	column.add_child(quit_button)


func _build_footer() -> void:
	var version := Label.new()
	var ver := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	if ver == "":
		ver = "1.0"
	version.text = "SCP：像素收容 v" + ver
	version.add_theme_font_size_override("font_size", 13)
	version.add_theme_color_override("font_color", Color(0.78, 0.8, 0.84))
	version.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	version.add_theme_constant_override("outline_size", 3)
	version.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	version.position = Vector2(18, -32)
	add_child(version)

	var hint := Label.new()
	hint.text = "WASD 移动 · E 交互/拾取 · J/左键 近战 · 1-9 使用物品 · Tab 背包 · Q 丢弃 · Esc 暂停"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.9, 0.92, 0.95))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 3)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.position = Vector2(0, -30)
	add_child(hint)


func _button(text: String, enabled: bool, tint: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(320, 46)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", tint)
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.65))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.45))
	button.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.08))
	button.add_theme_constant_override("outline_size", 4)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_stylebox_override("normal", _btn_box(TEX_BTN_NORMAL))
	button.add_theme_stylebox_override("hover", _btn_box(TEX_BTN_HOVER))
	button.add_theme_stylebox_override("pressed", _btn_box(TEX_BTN_HOVER, Color(0.85, 0.85, 0.85)))
	button.add_theme_stylebox_override("focus", _btn_box(TEX_BTN_HOVER))
	button.add_theme_stylebox_override("disabled", _btn_box(TEX_BTN_DISABLED))
	button.pressed.connect(func() -> void: AudioManager.play("click", -6))
	return button


func _btn_box(tex: Texture2D, tint := Color.WHITE) -> StyleBoxTexture:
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


func _on_start() -> void:
	GameState.new_game()
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_continue() -> void:
	if not GameState.load_game():
		return
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_settings() -> void:
	var panel := preload("res://scripts/ui/settings_panel.gd").new()
	add_child(panel)
	panel.open()


func _has_rogue_save() -> bool:
	return FileAccess.file_exists("user://save_data.json")


func _on_delete_save() -> void:
	var dialog := preload("res://scripts/ui/delete_save_dialog.gd").new()
	add_child(dialog)
	dialog.confirmed.connect(_refresh_save_buttons)
	dialog.open()


func _refresh_save_buttons() -> void:
	if _continue_button != null:
		_continue_button.disabled = not GameState.has_save()
	if _delete_button != null:
		_delete_button.disabled = not (GameState.has_save() or _has_rogue_save())


func _on_rogue() -> void:
	# 进入肉鸽模式：暂停收容模式的收容强度/污染逻辑，避免与肉鸽局内状态互相干扰
	GameState.suspended = true
	RogueAudio.activate()
	get_tree().change_scene_to_file("res://rogue/scenes/ui/main_menu.tscn")
