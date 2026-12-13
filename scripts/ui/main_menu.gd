extends Control
## 主菜单：Among Us 式伪 3D 面板

const ACCENT := Color("#63E6C4")
const DANGER := Color("#F2545B")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	GameState.suspended = false
	Settings.apply_audio()
	_build()


func _panel_style(bg: Color, border: Color, radius := 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 5)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _button(text: String, enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(320, 54)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _panel_style(Color(0.09, 0.32, 0.28, 0.95), ACCENT))
	button.add_theme_stylebox_override("hover", _panel_style(Color(0.14, 0.46, 0.38, 0.98), Color.WHITE))
	button.add_theme_stylebox_override("pressed", _panel_style(Color(0.07, 0.24, 0.22, 1.0), ACCENT))
	button.add_theme_stylebox_override("disabled", _panel_style(Color(0.1, 0.11, 0.13, 0.9), Color(1, 1, 1, 0.15)))
	return button


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 背景装饰：巨大的 SCP 字样
	var watermark := Label.new()
	watermark.text = "SCP"
	watermark.add_theme_font_size_override("font_size", 360)
	watermark.add_theme_color_override("font_color", Color(0.12, 0.18, 0.2, 0.55))
	watermark.set_anchors_preset(Control.PRESET_CENTER)
	watermark.position = Vector2(-420, -260)
	add_child(watermark)

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.position = Vector2(-200, -190)
	column.custom_minimum_size = Vector2(400, 0)
	column.add_theme_constant_override("separation", 16)
	add_child(column)

	var title := Label.new()
	title.text = "SCP：像素收容"
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Site-19 · D级人员 D-9341"
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color(0.75, 0.85, 0.9))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	column.add_child(spacer)

	var start_button := _button("开始新游戏")
	start_button.pressed.connect(_on_start)
	column.add_child(start_button)

	var continue_button := _button("继续游戏", GameState.has_save())
	continue_button.pressed.connect(_on_continue)
	column.add_child(continue_button)

	var rogue_button := _button("肉鸽模式：我的世界幸存者")
	rogue_button.pressed.connect(_on_rogue)
	column.add_child(rogue_button)

	var settings_button := _button("设置")
	settings_button.pressed.connect(_on_settings)
	column.add_child(settings_button)

	var quit_button := _button("退出")
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	column.add_child(quit_button)

	var hint := Label.new()
	hint.text = "WASD 移动 · E 交互/拾取 · J/左键 近战 · 1-9 使用物品 · Tab 背包 · Q 丢弃 · Esc 暂停"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.6, 0.68, 0.72))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.position = Vector2(0, -46)
	add_child(hint)


func _on_start() -> void:
	GameState.new_game()
	AudioManager.play("click", -4)
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_continue() -> void:
	if not GameState.load_game():
		return
	AudioManager.play("click", -4)
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_settings() -> void:
	AudioManager.play("click", -6)
	var panel := preload("res://scripts/ui/settings_panel.gd").new()
	add_child(panel)
	panel.open()


func _on_rogue() -> void:
	# 进入肉鸽模式：暂停收容模式的收容强度/污染逻辑，避免与肉鸽局内状态互相干扰
	AudioManager.play("click", -4)
	GameState.suspended = true
	RogueAudio.activate()
	get_tree().change_scene_to_file("res://rogue/scenes/ui/main_menu.tscn")
