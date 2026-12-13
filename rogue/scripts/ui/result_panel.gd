extends CanvasLayer
## 胜负结算界面：Process Mode = Always，展示生存时长、击杀数、构筑武器与一键重开

@onready var dim_bg: ColorRect = $Root/DimBg
@onready var panel: PanelContainer = $Root/Center/Panel
@onready var title_label: Label = $Root/Center/Panel/VBox/TitleLabel
@onready var summary_label: Label = $Root/Center/Panel/VBox/SummaryLabel
@onready var diamonds_label: Label = $Root/Center/Panel/VBox/DiamondsRow/DiamondsLabel
@onready var retry_btn: Button = $Root/Center/Panel/VBox/BtnRow/RetryButton
@onready var menu_btn: Button = $Root/Center/Panel/VBox/BtnRow/MenuButton


func _ready() -> void:
	visible = false
	McUiHelper.style_button(retry_btn)
	McUiHelper.style_button(menu_btn)

	retry_btn.pressed.connect(_on_retry)
	menu_btn.pressed.connect(_on_menu)
	RogueState.game_finished.connect(_on_game_finished)


func _on_game_finished(victory: bool) -> void:
	if victory:
		dim_bg.color = Color(0.05, 0.14, 0.08, 0.65)
		panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.08, 0.11, 0.10, 0.96), Color(0.98, 0.85, 0.25)))
		title_label.text = "黎明已至 · 生存胜利！"
		title_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		RogueAudio.play("levelup", -2.0, 1.0, 0.0)
	else:
		dim_bg.color = Color(0.32, 0.03, 0.03, 0.62)
		panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.12, 0.08, 0.08, 0.96), Color(0.85, 0.25, 0.25)))
		title_label.text = "你死了！（Game Over）"
		title_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.32))

	var weapon_names: Array[String] = []
	for wid: String in RogueState.weapons.keys():
		var lv: int = RogueState.weapons[wid]
		if lv > 0:
			var disp: Dictionary = RogueState.get_item_display_info("weapon", wid, lv)
			if RogueState.is_evolution_weapon(wid):
				weapon_names.append("%s [超武]" % disp["name"])
			else:
				weapon_names.append("%s Lv.%d" % [disp["name"], lv])

	var cdef: Dictionary = RogueState.get_character_def()
	var mode_text: String = "快速模式 (10:00)" if RogueState.is_fast_mode() else "标准模式 (20:00)"
	var weapons_text: String = "、".join(weapon_names) if not weapon_names.is_empty() else "无"
	var unlock_line: String = ""
	if victory and not RogueState.last_run_unlocks.is_empty():
		unlock_line = "\n本局新解锁：%s" % "、".join(RogueState.last_run_unlocks)
	summary_label.text = "出战角色：%s（%s）  |  %s\n存活时间：%s / %s\n最终等级：Lv.%d  |  击杀：%d 只  |  累计伤害：%d\n装备武器：%s%s" % [
		cdef["name"],
		cdef["title"],
		mode_text,
		RogueState.format_time(RogueState.elapsed_time),
		RogueState.format_time(RogueState.get_match_duration()),
		RogueState.level,
		RogueState.kills,
		RogueState.total_damage,
		weapons_text,
		unlock_line
	]
	diamonds_label.text = "本局获得钻石：+%d（当前总计：%d）" % [RogueState.run_diamonds, RogueState.diamonds]

	get_tree().paused = true
	visible = true
	retry_btn.grab_focus()


func _on_retry() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://rogue/scenes/ui/main_menu.tscn")
