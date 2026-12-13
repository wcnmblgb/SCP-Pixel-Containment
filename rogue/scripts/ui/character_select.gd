extends Control
## 角色选择界面：展示 Steve / Alex / Ari / Efe 动态外观、属性与联动商店的初始武器

const SLOT_BG: Texture2D = preload("res://assets/textures/ui/weapon_slot.png")
const CHAR_ORDER: Array[String] = ["steve", "alex", "ari", "efe"]

var _card_refs: Dictionary = {}
var _anim_time: float = 0.0

@onready var main_panel: PanelContainer = $CenterBox/Panel
@onready var cards_row: HBoxContainer = $CenterBox/Panel/VBox/CardsRow
@onready var back_btn: Button = $CenterBox/Panel/VBox/BtnRow/BackButton
@onready var shop_btn: Button = $CenterBox/Panel/VBox/BtnRow/ShopButton
@onready var start_btn: Button = $CenterBox/Panel/VBox/BtnRow/StartButton
@onready var diamonds_lbl: Label = $TopBar/DiamondsLabel
@onready var mode_btn: Button = $TopLeftModeBtn
@onready var shop_panel: CanvasLayer = $ShopPanel


func _ready() -> void:
	get_tree().paused = false
	if not RogueState.is_character_unlocked(RogueState.selected_character):
		RogueState.selected_character = "steve"
	main_panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.08, 0.09, 0.11, 0.94), Color(0.45, 0.72, 0.35)))
	McUiHelper.style_button(back_btn)
	McUiHelper.style_button(shop_btn)
	McUiHelper.style_button(start_btn)
	McUiHelper.style_button(mode_btn)

	back_btn.pressed.connect(_on_back_pressed)
	shop_btn.pressed.connect(func() -> void: shop_panel.open_shop())
	start_btn.pressed.connect(_on_start_pressed)
	mode_btn.pressed.connect(func() -> void: RogueState.set_game_mode("normal" if RogueState.is_fast_mode() else "fast"))
	shop_panel.shop_closed.connect(func() -> void: start_btn.grab_focus())
	RogueState.game_mode_changed.connect(_on_game_mode_changed)
	_refresh_mode_btn()

	RogueState.diamonds_changed.connect(_on_diamonds_changed)
	RogueState.meta_changed.connect(_on_meta_updated)
	RogueState.unlocks_changed.connect(_on_unlocks_changed)

	_refresh_diamonds()
	_build_cards()
	_refresh_selection_ui()
	start_btn.grab_focus()


func _on_diamonds_changed(_v: int) -> void:
	_refresh_diamonds()


func _on_game_mode_changed(_m: String) -> void:
	_refresh_mode_btn()


func _refresh_diamonds() -> void:
	diamonds_lbl.text = "%d 钻石" % RogueState.diamonds


func _refresh_mode_btn() -> void:
	if not RogueState.is_mode_unlocked("fast"):
		mode_btn.disabled = true
		mode_btn.text = "快速模式（通关标准解锁）"
		mode_btn.modulate = Color(0.68, 0.70, 0.75, 0.88)
		mode_btn.tooltip_text = "通关标准模式（20:00）后解锁快速模式"
	elif RogueState.is_fast_mode():
		mode_btn.disabled = false
		mode_btn.text = "模式：快速 10 分钟 ⇄"
		mode_btn.modulate = Color(0.55, 0.96, 1.0)
		mode_btn.tooltip_text = ""
	else:
		mode_btn.disabled = false
		mode_btn.text = "模式：标准 20 分钟 ⇄"
		mode_btn.modulate = Color(1.0, 0.95, 0.55)
		mode_btn.tooltip_text = ""


func _on_unlocks_changed() -> void:
	_refresh_mode_btn()
	_build_cards()
	_refresh_selection_ui()


func _on_meta_updated() -> void:
	_refresh_diamonds()
	_build_cards()
	_refresh_selection_ui()


func _process(delta: float) -> void:
	_anim_time += delta * 6.0
	var walk_frame: int = int(_anim_time) % 4
	for cid: String in _card_refs.keys():
		var refs: Dictionary = _card_refs[cid]
		var atlas: AtlasTexture = refs["atlas"] as AtlasTexture
		if cid == RogueState.selected_character and RogueState.is_character_unlocked(cid):
			atlas.region = Rect2(float(walk_frame) * 24.0, 0.0, 24.0, 24.0)
		else:
			atlas.region = Rect2(0.0, 0.0, 24.0, 24.0)


func _unhandled_input(event: InputEvent) -> void:
	if shop_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_1:
			_select_character("steve")
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_2:
			_select_character("alex")
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_3:
			_select_character("ari")
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_4:
			_select_character("efe")
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_LEFT or ke.keycode == KEY_A:
			_cycle_character(-1)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_RIGHT or ke.keycode == KEY_D:
			_cycle_character(1)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ESCAPE:
			_on_back_pressed()
			get_viewport().set_input_as_handled()


func _cycle_character(step: int) -> void:
	var cur_idx: int = CHAR_ORDER.find(RogueState.selected_character)
	if cur_idx < 0:
		cur_idx = 0
	for _i in range(CHAR_ORDER.size()):
		cur_idx = (cur_idx + step + CHAR_ORDER.size()) % CHAR_ORDER.size()
		var cand: String = CHAR_ORDER[cur_idx]
		if RogueState.is_character_unlocked(cand):
			_select_character(cand)
			return


func _build_cards() -> void:
	for c in cards_row.get_children():
		cards_row.remove_child(c)
		c.queue_free()
	_card_refs.clear()

	for idx in range(CHAR_ORDER.size()):
		var cid: String = CHAR_ORDER[idx]
		var cdef: Dictionary = RogueState.get_character_def(cid)
		cards_row.add_child(_create_character_card(idx, cdef))


func _create_character_card(index: int, cdef: Dictionary) -> PanelContainer:
	var cid: String = cdef["id"] as String
	var starter_id: String = cdef["starter_weapon"] as String
	var disp: Dictionary = RogueState.get_item_display_info("weapon", starter_id, 1)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(262, 395)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_select_character(cid)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(header)

	var atlas := AtlasTexture.new()
	atlas.atlas = load(cdef["sheet"] as String)
	atlas.region = Rect2(0.0, 0.0, 24.0, 24.0)

	var avatar := TextureRect.new()
	avatar.texture = atlas
	avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar.custom_minimum_size = Vector2(68, 68)
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(avatar)

	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(title_box)

	var name_lbl := Label.new()
	name_lbl.text = "[%d] %s" % [index + 1, cdef["name"]]
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	name_lbl.add_theme_constant_override("outline_size", 4)
	title_box.add_child(name_lbl)

	var role_lbl := Label.new()
	role_lbl.text = cdef["title"] as String
	role_lbl.add_theme_font_size_override("font_size", 15)
	role_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title_box.add_child(role_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = cdef["desc"] as String
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(236, 44)
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90))
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc_lbl)

	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.08, 0.09, 0.12, 0.9), Color(0.28, 0.30, 0.36)))
	vbox.add_child(stats_box)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 4)
	stats_box.add_child(stats_vbox)

	var hp_val: int = int(cdef.get("base_hp", 20))
	_add_stat_row(stats_vbox, "基础生命", "%d (%d 颗红心)" % [hp_val, hp_val / 2], Color(1.0, 0.72, 0.72))

	var spd_highlight: bool = float(cdef.get("base_speed_mult", 1.0)) > 1.0
	_add_stat_row(stats_vbox, "移动速度", cdef["speed_text"] as String, Color(0.45, 1.0, 0.55) if spd_highlight else Color(0.88, 0.88, 0.9))

	var mag_highlight: bool = float(cdef.get("base_pickup_mult", 1.0)) > 1.0
	_add_stat_row(stats_vbox, "拾取范围", cdef["pickup_text"] as String, Color(0.45, 0.92, 1.0) if mag_highlight else Color(0.88, 0.88, 0.9))

	var weapon_box := PanelContainer.new()
	weapon_box.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.08, 0.09, 0.12, 0.9), Color(0.32, 0.34, 0.40)))
	vbox.add_child(weapon_box)

	var weapon_hbox := HBoxContainer.new()
	weapon_hbox.add_theme_constant_override("separation", 10)
	weapon_box.add_child(weapon_hbox)

	var slot_frame := TextureRect.new()
	slot_frame.texture = SLOT_BG
	slot_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slot_frame.custom_minimum_size = Vector2(42, 42)
	slot_frame.stretch_mode = TextureRect.STRETCH_SCALE
	weapon_hbox.add_child(slot_frame)

	var w_icon := TextureRect.new()
	w_icon.texture = load(disp["icon"] as String)
	w_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	w_icon.anchor_left = 0.14
	w_icon.anchor_top = 0.14
	w_icon.anchor_right = 0.86
	w_icon.anchor_bottom = 0.86
	w_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	slot_frame.add_child(w_icon)

	var w_text_box := VBoxContainer.new()
	w_text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_hbox.add_child(w_text_box)

	var w_title := Label.new()
	w_title.text = "初始武器：%s" % disp["name"]
	w_title.add_theme_font_size_override("font_size", 14)
	w_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	w_text_box.add_child(w_title)

	var w_desc := Label.new()
	w_desc.text = disp["desc"] as String
	w_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w_desc.custom_minimum_size = Vector2(168, 40)
	w_desc.add_theme_font_size_override("font_size", 11)
	w_desc.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	w_text_box.add_child(w_desc)

	var select_btn := Button.new()
	select_btn.custom_minimum_size = Vector2(150, 36)
	select_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	McUiHelper.style_button(select_btn)
	select_btn.pressed.connect(func() -> void: _select_character(cid))
	vbox.add_child(select_btn)

	_card_refs[cid] = {
		"panel": panel,
		"btn": select_btn,
		"atlas": atlas,
		"avatar": avatar
	}
	return panel


func _add_stat_row(parent: VBoxContainer, key_text: String, val_text: String, val_color: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)

	var k_lbl := Label.new()
	k_lbl.text = key_text
	k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k_lbl.add_theme_font_size_override("font_size", 13)
	k_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	row.add_child(k_lbl)

	var v_lbl := Label.new()
	v_lbl.text = val_text
	v_lbl.add_theme_font_size_override("font_size", 13)
	v_lbl.add_theme_color_override("font_color", val_color)
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v_lbl)


func _select_character(cid: String) -> void:
	if not RogueState.is_character_unlocked(cid):
		RogueAudio.play("click", -10.0, 0.65, 0.0)
		return
	if RogueState.selected_character == cid:
		return
	RogueState.selected_character = cid
	RogueAudio.play("click", -6.0, 1.05, 0.03)
	_refresh_selection_ui()


func _refresh_selection_ui() -> void:
	if not RogueState.is_character_unlocked(RogueState.selected_character):
		RogueState.selected_character = "steve"
	for cid: String in _card_refs.keys():
		var refs: Dictionary = _card_refs[cid]
		var panel: PanelContainer = refs["panel"] as PanelContainer
		var btn: Button = refs["btn"] as Button
		var avatar: TextureRect = refs["avatar"] as TextureRect
		var unlocked: bool = RogueState.is_character_unlocked(cid)
		var is_selected: bool = unlocked and (cid == RogueState.selected_character)

		if not unlocked:
			panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.07, 0.08, 0.10, 0.90), Color(0.28, 0.28, 0.34)))
			panel.mouse_default_cursor_shape = Control.CURSOR_ARROW
			btn.disabled = true
			var hint: String = RogueState.get_character_unlock_hint(cid)
			btn.text = hint if hint != "" else "尚未解锁"
			btn.modulate = Color(0.70, 0.72, 0.76, 0.90)
			avatar.modulate = Color(0.24, 0.24, 0.28, 0.92)
		elif is_selected:
			panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.14, 0.16, 0.21, 1.0), Color(0.98, 0.84, 0.28)))
			panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.disabled = false
			btn.text = "✓ 当前已选择"
			btn.modulate = Color(1.0, 0.96, 0.72)
			avatar.modulate = Color.WHITE
		else:
			panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.10, 0.11, 0.14, 0.9), Color(0.36, 0.38, 0.44)))
			panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.disabled = false
			btn.text = "选择该角色"
			btn.modulate = Color.WHITE
			avatar.modulate = Color(0.75, 0.75, 0.80)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://rogue/scenes/ui/main_menu.tscn")


func _on_start_pressed() -> void:
	if not RogueState.is_character_unlocked(RogueState.selected_character):
		RogueState.selected_character = "steve"
	get_tree().change_scene_to_file("res://rogue/scenes/world/game_world.tscn")
