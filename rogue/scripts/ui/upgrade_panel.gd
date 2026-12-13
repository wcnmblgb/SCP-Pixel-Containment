extends CanvasLayer
## 升级三选一面板：Process Mode = Always，弹出时冻结主世界，支持点击与 1/2/3 快捷键选择

@onready var root: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var cards_row: HBoxContainer = $Root/Center/Panel/VBox/CardsRow
@onready var reroll_btn: Button = $Root/Center/Panel/VBox/ActionRow/RerollButton
@onready var skip_btn: Button = $Root/Center/Panel/VBox/ActionRow/SkipButton

var _options: Array = []
var _input_guard: float = 0.0


func _ready() -> void:
	visible = false
	main_panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.08, 0.09, 0.11, 0.96), Color(0.95, 0.82, 0.28)))
	McUiHelper.style_button(reroll_btn)
	McUiHelper.style_button(skip_btn)
	reroll_btn.pressed.connect(_on_reroll_pressed)
	skip_btn.pressed.connect(_on_skip_pressed)
	RogueState.level_up_requested.connect(_on_level_up_requested)
	RogueState.game_finished.connect(_on_game_finished)


func _on_game_finished(_v: bool) -> void:
	visible = false


func _process(delta: float) -> void:
	if visible and _input_guard > 0.0:
		_input_guard -= delta


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_guard > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_1 and _options.size() >= 1:
			_choose_option(0)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_2 and _options.size() >= 2:
			_choose_option(1)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_3 and _options.size() >= 3:
			_choose_option(2)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_5 or ke.keycode == KEY_KP_5:
			_on_reroll_pressed()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_6 or ke.keycode == KEY_KP_6:
			_on_skip_pressed()
			get_viewport().set_input_as_handled()


func _on_level_up_requested(options: Array) -> void:
	if RogueState.is_game_over or options.is_empty():
		RogueState.notify_modal_closed("upgrade")
		return
	_options = options
	_input_guard = 0.22
	_rebuild_cards()
	_refresh_action_buttons()
	get_tree().paused = true
	visible = true


func _refresh_action_buttons() -> void:
	reroll_btn.text = "[5] 重骰选项 (%d/1)" % RogueState.rerolls_left
	reroll_btn.disabled = RogueState.rerolls_left <= 0
	skip_btn.text = "[6] 跳过并回血 +4 (%d/1)" % RogueState.skips_left
	skip_btn.disabled = RogueState.skips_left <= 0


func _on_reroll_pressed() -> void:
	if not visible or _input_guard > 0.0 or RogueState.rerolls_left <= 0:
		return
	var new_opts: Array = RogueState.use_reroll(_options)
	if not new_opts.is_empty():
		_options = new_opts
		_input_guard = 0.15
		_rebuild_cards()
		_refresh_action_buttons()


func _on_skip_pressed() -> void:
	if not visible or _input_guard > 0.0 or RogueState.skips_left <= 0:
		return
	if RogueState.use_skip():
		visible = false
		RogueState.notify_modal_closed("upgrade")


func _rebuild_cards() -> void:
	for c in cards_row.get_children():
		cards_row.remove_child(c)
		c.queue_free()

	for i in range(_options.size()):
		var opt: Dictionary = _options[i]
		var card := _build_card(i, opt)
		cards_row.add_child(card)


func _build_card(index: int, opt: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(235, 296)
	var badge: Dictionary = McUiHelper.describe_option_badge(opt, "[%d] " % (index + 1))
	panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(badge["bg_color"] as Color, badge["border_color"] as Color))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var tag_lbl := Label.new()
	tag_lbl.text = badge["tag_text"] as String
	tag_lbl.add_theme_color_override("font_color", badge["tag_color"] as Color)
	tag_lbl.add_theme_font_size_override("font_size", 15)
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tag_lbl)

	vbox.add_child(McUiHelper.build_option_icon_box(opt, 64.0))

	var name_lbl := Label.new()
	name_lbl.text = opt["name"] as String
	name_lbl.add_theme_font_size_override("font_size", 19)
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
	desc_lbl.custom_minimum_size = Vector2(200, 82)
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90))
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc_lbl)

	var pick_btn := Button.new()
	pick_btn.text = "选择 (%d)" % (index + 1)
	pick_btn.custom_minimum_size = Vector2(160, 38)
	pick_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	McUiHelper.style_button(pick_btn)
	var chosen_idx: int = index
	pick_btn.pressed.connect(func() -> void: _choose_option(chosen_idx))
	vbox.add_child(pick_btn)

	return panel


func _choose_option(index: int) -> void:
	if not visible or _input_guard > 0.0 or index < 0 or index >= _options.size():
		return
	var opt: Dictionary = _options[index]
	visible = false
	RogueState.apply_upgrade(opt, false)
	RogueState.notify_modal_closed("upgrade")
