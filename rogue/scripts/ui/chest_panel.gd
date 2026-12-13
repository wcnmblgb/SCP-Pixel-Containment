extends CanvasLayer
## 精英宝箱连抽面板：Process Mode = Always，展示随机 1 / 3 / 5 件宝箱奖励

@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var title_label: Label = $Root/Center/Panel/VBox/TitleLabel
@onready var chest_icon: TextureRect = $Root/Center/Panel/VBox/ChestIcon
@onready var rewards_row: HBoxContainer = $Root/Center/Panel/VBox/RewardsRow
@onready var claim_btn: Button = $Root/Center/Panel/VBox/ActionRow/ClaimButton
@onready var decline_all_btn: Button = $Root/Center/Panel/VBox/ActionRow/DeclineAllButton

var _input_guard: float = 0.0
var _rewards: Array = []
var _card_tweens: Array[Tween] = []


func _ready() -> void:
	visible = false
	main_panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.09, 0.08, 0.12, 0.96), Color(1.0, 0.84, 0.22)))
	McUiHelper.style_button(claim_btn)
	McUiHelper.style_button(decline_all_btn)
	claim_btn.pressed.connect(_on_claim_pressed)
	decline_all_btn.pressed.connect(_on_decline_all_pressed)
	RogueState.chest_opened.connect(_on_chest_opened)
	RogueState.game_finished.connect(_on_game_finished)


func _on_game_finished(_v: bool) -> void:
	_kill_card_tweens()
	visible = false


func _kill_card_tweens() -> void:
	for tw: Tween in _card_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_card_tweens.clear()


func _process(delta: float) -> void:
	if visible and _input_guard > 0.0:
		_input_guard -= delta


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_guard > 0.0:
		return
	if event.is_action_pressed("ui_accept"):
		_on_claim_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_on_decline_all_pressed()
		get_viewport().set_input_as_handled()


func _on_chest_opened(rewards: Array) -> void:
	if RogueState.is_game_over or rewards.is_empty():
		RogueState.notify_modal_closed("chest")
		return
	_input_guard = 0.32
	_rewards = rewards.duplicate()
	title_label.text = "秘境宝箱开启 · 获得 %d 件宝物！" % _rewards.size()
	claim_btn.text = "全部收下 (%d) [空格]" % _rewards.size()
	_rebuild_reward_cards(_rewards)

	get_tree().paused = true
	visible = true
	claim_btn.grab_focus()

	# 宝箱开箱弹跳动画 + 逐张弹出卡片特效
	_kill_card_tweens()
	chest_icon.scale = Vector2(0.5, 0.5)
	var chest_tween := create_tween()
	chest_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	chest_tween.tween_property(chest_icon, "scale", Vector2(1.18, 1.18), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	chest_tween.tween_property(chest_icon, "scale", Vector2.ONE, 0.12)
	_card_tweens.append(chest_tween)

	var cards: Array[Node] = rewards_row.get_children()
	for i in range(cards.size()):
		var card := cards[i] as Control
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(0.12 * float(i))
		tw.tween_callback(func() -> void: RogueAudio.play("twinkle", -5.0, 1.0 + 0.06 * float(i), 0.0))
		tw.tween_property(card, "modulate:a", 1.0, 0.22)
		_card_tweens.append(tw)


func _rebuild_reward_cards(rewards: Array) -> void:
	for c in rewards_row.get_children():
		rewards_row.remove_child(c)
		c.queue_free()

	for i in range(rewards.size()):
		rewards_row.add_child(_build_reward_card(i, rewards[i] as Dictionary))


func _build_reward_card(index: int, opt: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(174, 236)
	var badge: Dictionary = McUiHelper.describe_option_badge(opt, "[%d] " % (index + 1))
	panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(badge["bg_color"] as Color, badge["border_color"] as Color))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var tag_lbl := Label.new()
	tag_lbl.text = badge["tag_text"] as String
	tag_lbl.add_theme_color_override("font_color", badge["tag_color"] as Color)
	tag_lbl.add_theme_font_size_override("font_size", 13)
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tag_lbl)

	vbox.add_child(McUiHelper.build_option_icon_box(opt, 56.0))

	var name_lbl := Label.new()
	name_lbl.text = opt["name"] as String
	name_lbl.add_theme_font_size_override("font_size", 16)
	var title_col: Color = Color.WHITE
	if opt.get("type", "") == "enchant":
		title_col = opt.get("enchant_color", Color.WHITE)
	elif opt.get("type", "") == "evolution":
		title_col = Color(1.0, 0.84, 0.28)
	name_lbl.add_theme_color_override("font_color", title_col)
	name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	name_lbl.add_theme_constant_override("outline_size", 3)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = opt["desc"] as String
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(148, 72)
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90))
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc_lbl)

	return panel


func _on_claim_pressed() -> void:
	if not visible or _input_guard > 0.0:
		return
	_kill_card_tweens()
	for reward in _rewards:
		RogueState.apply_upgrade(reward as Dictionary, false)
	visible = false
	RogueState.notify_modal_closed("chest")


func _on_decline_all_pressed() -> void:
	if not visible or _input_guard > 0.0:
		return
	_kill_card_tweens()
	visible = false
	RogueState.notify_modal_closed("chest")
