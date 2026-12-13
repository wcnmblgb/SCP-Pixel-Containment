extends CanvasLayer
## HUD：Among Us 式伪 3D 面板，显示生命、污染、收容强度、警报、目标、广播与快捷栏

const ACCENT := Color(1.0, 0.92, 0.55)   # MC 金色强调色
const WARN := Color("#F2C14E")
const DANGER := Color("#F2545B")
# MC 原版红心：每行固定 10 颗，按当前血量比例显示满心 / 半心 / 空心
const TEX_HEART_FULL: Texture2D = preload("res://assets/textures/ui/heart_full.png")
const TEX_HEART_HALF: Texture2D = preload("res://assets/textures/ui/heart_half.png")
const TEX_HEART_BG: Texture2D = preload("res://assets/textures/ui/heart_bg.png")
const HEART_COUNT := 10

var _region_label: Label
var _alarm_label: Label
var _hp_hearts: HBoxContainer
var _hp_num: Label
var _contam_bar: ProgressBar
var _contain_bar: ProgressBar
var _objective_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _toast_label: Label
var _broadcast_box: VBoxContainer
var _hotbar: HBoxContainer
var _death_layer: Control
var _death_cause: Label
var _pause_layer: Control
var _root: Control
var _choice_layer: Control
var _ending_layer: Control
var _choice_pauses_game := false
var _toast_timer := 0.0
var _alarm_flash := 0.0
var _hit_flash: ColorRect
var _hp_tween: Tween
var _inventory_layer: Control
var _inventory_panel: PanelContainer
var _inventory_open := false
var _inv_hotbar_box: HBoxContainer
var _inv_backpack_grid: GridContainer
var _inv_message: Label
var _held_item := ""
var _held_count := 0
var _held_from_hotbar := true
var _press_hotbar := true
var _press_index := 0
var _held_icon: TextureRect
var _boss_layer: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _boss_hint: Label
var _settings_panel: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	_build()
	_connect_signals()
	_refresh_hp(GameState.hp, GameState.max_hp)
	_refresh_contamination(GameState.contamination)
	_refresh_hotbar()
	# 触屏虚拟摇杆与按键（可在设置里开启/调整位置）
	var touch := preload("res://scripts/ui/touch_controls.gd").new()
	touch.name = "TouchControls"
	add_child(touch)


func _panel_style(bg: Color, border: Color, _radius := 8) -> StyleBoxFlat:
	# MC 风格：硬边像素面板（无圆角、无阴影），走统一 McStyle
	return McStyle.panel(bg, border)


func _label(text: String, size := 15, color := Color.WHITE) -> Label:
	return McStyle.label(text, size, color)


func _bar(color: Color, max_value: float) -> ProgressBar:
	var bar := McStyle.bar(color)
	bar.max_value = max_value
	bar.value = max_value
	return bar


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root = root
	add_child(root)

	# 左上状态面板
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.add_theme_stylebox_override("panel", McStyle.panel(Color(0.11, 0.11, 0.13, 0.92), Color(0.46, 0.46, 0.50)))
	root.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	_region_label = _label("D级宿舍区", 18, ACCENT)
	vbox.add_child(_region_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	hp_row.add_child(_label("生命", 13, Color(0.85, 0.9, 0.95)))
	_hp_hearts = HBoxContainer.new()
	_hp_hearts.add_theme_constant_override("separation", 0)
	for i in HEART_COUNT:
		var heart := TextureRect.new()
		heart.texture = TEX_HEART_FULL
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart.custom_minimum_size = Vector2(15, 15)
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_hp_hearts.add_child(heart)
	hp_row.add_child(_hp_hearts)
	_hp_num = _label("100/100", 12, Color(0.72, 0.78, 0.84))
	hp_row.add_child(_hp_num)
	vbox.add_child(hp_row)

	# 血量对应的 MC 红心（顶部状态面板）

	var contam_row := HBoxContainer.new()
	contam_row.add_child(_label("污染", 13, Color(0.85, 0.9, 0.95)))
	_contam_bar = _bar(Color("#B36BD8"), GameState.CONTAMINATION_MAX)
	contam_row.add_child(_contam_bar)
	vbox.add_child(contam_row)

	var contain_row := HBoxContainer.new()
	contain_row.add_child(_label("收容", 13, Color(0.85, 0.9, 0.95)))
	_contain_bar = _bar(Color("#4FA8E0"), GameState.REGION_CONTAINMENT_MAX)
	contain_row.add_child(_contain_bar)
	vbox.add_child(contain_row)

	_alarm_label = _label("警报：绿色", 13, Color("#5BD463"))
	vbox.add_child(_alarm_label)

	# 顶部目标
	_objective_label = _label("目标：开始收容任务", 15, WARN)
	_objective_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_objective_label.position = Vector2(-260, 20)
	_objective_label.custom_minimum_size = Vector2(520, 0)
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_objective_label)

	# 右上广播
	_broadcast_box = VBoxContainer.new()
	_broadcast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_broadcast_box.position = Vector2(-360, 20)
	_broadcast_box.custom_minimum_size = Vector2(340, 0)
	_broadcast_box.add_theme_constant_override("separation", 4)
	root.add_child(_broadcast_box)

	# 底部交互提示
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.position = Vector2(-180, -118)
	_prompt_panel.custom_minimum_size = Vector2(360, 0)
	_prompt_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.11, 0.13, 0.94), Color(0.52, 0.52, 0.56)))
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)
	_prompt_label = _label("按 E 交互", 14, Color.WHITE)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_label)

	# 快捷栏（底部居中，物品栏扩容时自动重新居中）
	var hotbar_wrap := CenterContainer.new()
	hotbar_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hotbar_wrap.offset_top = -100
	hotbar_wrap.offset_bottom = -30
	hotbar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar_wrap)
	_hotbar = HBoxContainer.new()
	_hotbar.add_theme_constant_override("separation", 8)
	hotbar_wrap.add_child(_hotbar)

	# 拾取提示
	_toast_label = _label("", 15, Color("#E8F4FF"))
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_label.position = Vector2(-260, -150)
	_toast_label.custom_minimum_size = Vector2(520, 0)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_toast_label)

	_build_hit_flash(root)
	_build_death_screen(root)
	_build_pause_screen(root)
	_build_inventory_screen(root)
	_build_boss_bar(root)


func _build_boss_bar(root: Control) -> void:
	# 收容失效 Boss 血条：顶部居中
	_boss_layer = VBoxContainer.new()
	_boss_layer.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_layer.position = Vector2(-230, 62)
	_boss_layer.custom_minimum_size = Vector2(460, 0)
	_boss_layer.add_theme_constant_override("separation", 2)
	_boss_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_layer.visible = false
	root.add_child(_boss_layer)

	_boss_name = _label("收容失效", 16, Color("#FF7A7A"))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_layer.add_child(_boss_name)

	_boss_bar = _bar(Color("#F2545B"), 100.0)
	_boss_bar.custom_minimum_size = Vector2(460, 16)
	_boss_layer.add_child(_boss_bar)

	_boss_hint = _label("击败它，封锁闸门才会开启", 11, Color(0.85, 0.88, 0.92))
	_boss_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_layer.add_child(_boss_hint)


func _on_breach_started(_region_id: String, _cid: String, display_name: String, max_hp: float) -> void:
	if _boss_layer == null:
		return
	_boss_layer.visible = true
	_boss_layer.modulate.a = 1.0
	_boss_name.text = "收容失效：" + display_name
	_boss_bar.max_value = maxf(max_hp, 1.0)
	_boss_bar.value = max_hp
	_boss_hint.text = "击败它，封锁闸门才会开启"


func _on_breach_hp_changed(_region_id: String, _cid: String, hp: float, max_hp: float) -> void:
	if _boss_layer == null or not _boss_layer.visible:
		return
	_boss_bar.max_value = maxf(max_hp, 1.0)
	_boss_bar.value = maxf(hp, 0.0)


func _on_breach_cleared(_region_id: String, _cid: String, display_name: String) -> void:
	if _boss_layer == null:
		return
	_boss_name.text = "已重新收容：" + display_name
	_boss_hint.text = "封锁闸门开启"
	_boss_bar.value = 0.0
	var tween := create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(_boss_layer, "modulate:a", 0.0, 0.4)
	tween.tween_callback(func() -> void: _boss_layer.visible = false)


func _build_hit_flash(root: Control) -> void:
	# 受击红屏：怪物攻击时给出明确反馈，避免“没反应就直接死”
	_hit_flash = ColorRect.new()
	_hit_flash.color = Color(0.75, 0.02, 0.03, 0.0)
	_hit_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hit_flash)
	# 放在 HUD 最底层：染红游戏画面，但不遮挡血条与文字
	root.move_child(_hit_flash, 0)



func _mc_button(text: String, min_size := Vector2(240, 44), font_size := 17) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	McStyle.button(button, font_size)
	button.pressed.connect(func() -> void: AudioManager.play("click", -6))
	return button


func _build_death_screen(root: Control) -> void:
	_death_layer = Control.new()
	_death_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_layer.visible = false
	root.add_child(_death_layer)

	var bg := McStyle.dirt_background(Color(0.55, 0.26, 0.26), 0.55)
	_death_layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.position = Vector2(-260, -120)
	vbox.custom_minimum_size = Vector2(520, 0)
	vbox.add_theme_constant_override("separation", 14)
	_death_layer.add_child(vbox)

	var title := _label("你 死 了 ！", 52, Color("#FF5A5A"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := _label("D-9341 · 站点 Site-19", 16, Color(0.95, 0.9, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	_death_cause = _label("死因：未知", 18, Color("#FFD166"))
	_death_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_death_cause)

	var tip := _label("重生后会丢失一件随机物品（进度保留）", 13, Color(0.85, 0.85, 0.9))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tip)

	var button := _mc_button("重新醒来（R）", Vector2(260, 46), 18)
	button.pressed.connect(_on_revive_pressed)
	vbox.add_child(button)


func _build_pause_screen(root: Control) -> void:
	_pause_layer = Control.new()
	_pause_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.visible = false
	root.add_child(_pause_layer)

	var bg := McStyle.dirt_background(Color(0.32, 0.32, 0.35), 0.55)
	_pause_layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.position = Vector2(-150, -110)
	vbox.custom_minimum_size = Vector2(300, 0)
	vbox.add_theme_constant_override("separation", 12)
	_pause_layer.add_child(vbox)

	var title := _label("游戏菜单", 34, Color(0.95, 0.95, 0.95))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var resume := _mc_button("返回游戏", Vector2(260, 44), 17)
	resume.pressed.connect(_toggle_pause)
	vbox.add_child(resume)

	var settings_button := _mc_button("选项设置", Vector2(260, 44), 17)
	settings_button.pressed.connect(_open_settings)
	vbox.add_child(settings_button)

	var quit := _mc_button("保存并退出到标题画面", Vector2(260, 44), 17)
	quit.pressed.connect(_return_to_menu)
	vbox.add_child(quit)


func _open_settings() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.open()
		return
	_settings_panel = preload("res://scripts/ui/settings_panel.gd").new()
	add_child(_settings_panel)
	_settings_panel.open()


func _connect_signals() -> void:
	EventBus.hp_changed.connect(_refresh_hp)
	EventBus.contamination_changed.connect(_refresh_contamination)
	EventBus.interact_prompt_changed.connect(_on_prompt)
	EventBus.pickup_toast.connect(_on_toast)
	EventBus.broadcast_received.connect(_on_broadcast)
	EventBus.region_entered.connect(_on_region_entered)
	EventBus.containment_changed.connect(_on_containment)
	EventBus.alarm_changed.connect(_on_alarm)
	EventBus.objective_changed.connect(_on_objective)
	EventBus.inventory_changed.connect(_refresh_hotbar)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_died.connect(_on_player_died)
	EventBus.breach_started.connect(_on_breach_started)
	EventBus.breach_hp_changed.connect(_on_breach_hp_changed)
	EventBus.breach_cleared.connect(_on_breach_cleared)


func _refresh_hp(value: float, max_value: float) -> void:
	if _hp_hearts == null or _hp_num == null:
		return
	var total := maxf(max_value, 1.0)
	var ratio := clampf(value / total, 0.0, 1.0)
	var per_heart := total / float(HEART_COUNT)
	var children := _hp_hearts.get_children()
	for i in children.size():
		var fill := clampf((value - float(i) * per_heart) / per_heart, 0.0, 1.0)
		var heart := children[i] as TextureRect
		if fill >= 0.75:
			heart.texture = TEX_HEART_FULL
		elif fill >= 0.25:
			heart.texture = TEX_HEART_HALF
		else:
			heart.texture = TEX_HEART_BG
	_hp_num.text = "%d/%d" % [roundi(value), roundi(max_value)]
	# 低血量红心变红，和 MC 低血提示一致
	_hp_hearts.modulate = Color(1, 0.55, 0.55) if ratio <= 0.25 else Color.WHITE


func _on_player_damaged(amount: float, _cause: String) -> void:
	if _hit_flash == null:
		return
	_hit_flash.color.a = clampf(0.22 + amount / 180.0, 0.22, 0.6)


func _refresh_contamination(value: float) -> void:
	if _contam_bar == null:
		return
	_contam_bar.value = value


func _on_prompt(text: String) -> void:
	if _prompt_panel == null:
		return
	_prompt_panel.visible = text != ""
	_prompt_label.text = "E  " + text


func _on_toast(text: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	_toast_timer = 2.6


func _on_broadcast(text: String, urgent: bool) -> void:
	if _broadcast_box == null:
		return
	var label := _label(text, 13, DANGER if urgent else Color(0.75, 0.9, 1.0))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(340, 0)
	_broadcast_box.add_child(label)
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		if is_instance_valid(label):
			label.queue_free()
	)


func _on_region_entered(_region_id: String, display_name: String) -> void:
	_region_label.text = display_name


func _on_containment(region_id: String, value: float) -> void:
	if region_id != GameState.current_region or _contain_bar == null:
		return
	_contain_bar.value = value
	var ratio := value / GameState.REGION_CONTAINMENT_MAX
	_contain_bar.modulate = Color(1, 1, 1) if ratio > 0.5 else WARN


func _on_alarm(level: int, _region_id: String) -> void:
	if _alarm_label == null:
		return
	match level:
		0:
			_alarm_label.text = "警报：绿色"
			_alarm_label.add_theme_color_override("font_color", Color("#5BD463"))
		1:
			_alarm_label.text = "警报：黄色"
			_alarm_label.add_theme_color_override("font_color", WARN)
		_:
			_alarm_label.text = "警报：红色"
			_alarm_label.add_theme_color_override("font_color", DANGER)
			_alarm_flash = 3.0


func _on_objective(text: String) -> void:
	if _objective_label != null:
		_objective_label.text = text


func _refresh_hotbar() -> void:
	if _hotbar == null:
		return
	if _inventory_open:
		_refresh_inventory_panel()
	for child in _hotbar.get_children():
		_hotbar.remove_child(child)
		child.queue_free()
	for i in GameState.hotbar_capacity():
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(56, 56)
		var slot_box := McStyle.panel(Color(0.10, 0.10, 0.12, 0.9), Color(0.40, 0.40, 0.44))
		slot_box.set_content_margin_all(2)
		slot.add_theme_stylebox_override("panel", slot_box)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_child(box)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(30, 30)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if i < GameState.hotbar_capacity():
			var item_id := GameState.hotbar_item(i)
			if item_id == "":
				box.add_child(icon)
			else:
				var def := GameState.item_definition(item_id)
				var icon_path := str(def.get("icon", ""))
				if icon_path != "" and ResourceLoader.exists(icon_path):
					icon.texture = load(icon_path) as Texture2D
				icon.modulate = Color(str(def.get("tint", "#ffffff")))
				box.add_child(icon)
				var name_label := _label("%s x%d" % [str(def.get("name", "")), GameState.item_count(item_id)], 9, Color(0.85, 0.9, 0.95))
				name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				name_label.clip_text = true
				name_label.custom_minimum_size = Vector2(54, 0)
				box.add_child(name_label)
		else:
			box.add_child(icon)
		var key_label := _label(str(i + 1), 11, ACCENT)
		box.add_child(key_label)
		_hotbar.add_child(slot)


func _on_player_died(cause: String) -> void:
	if _death_layer == null:
		return
	_death_layer.visible = true
	_death_cause.text = "死因：" + cause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_revive_pressed() -> void:
	_death_layer.visible = false
	GameState.revive()


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	_pause_layer.visible = paused
	EventBus.game_paused_changed.emit(paused)


func _return_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.text = ""
	if _alarm_flash > 0.0:
		_alarm_flash -= delta
		if _alarm_label != null:
			_alarm_label.modulate = Color(1, 1, 1, 0.5) if int(_alarm_flash * 6) % 2 == 0 else Color.WHITE
	if _hit_flash != null and _hit_flash.color.a > 0.0:
		_hit_flash.color.a = maxf(_hit_flash.color.a - delta * 1.7, 0.0)
	if _held_item != "":
		_update_held_position()
	if Input.is_action_just_pressed("inventory"):
		_toggle_inventory()
	if Input.is_action_just_pressed("pause"):
		# 背包开着时，暂停键（手机上的「暂停」虚拟键 / Esc）先用来关背包
		if _inventory_open:
			_toggle_inventory()
		else:
			_toggle_pause()
	if GameState.dead and Input.is_key_pressed(KEY_R):
		_on_revive_pressed()


func show_choice(title: String, options: Array, callback: Callable) -> void:
	# 终端/协议交互面板：暂停游戏并给出选项
	if _choice_layer != null and is_instance_valid(_choice_layer):
		_choice_layer.queue_free()
	_choice_layer = Control.new()
	_choice_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_choice_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_choice_layer)

	var bg := McStyle.dirt_background(Color(0.30, 0.30, 0.33), 0.6)
	_choice_layer.add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-230, -130)
	panel.custom_minimum_size = Vector2(460, 0)
	panel.add_theme_stylebox_override("panel", McStyle.panel(Color(0.10, 0.10, 0.12, 0.97), Color(0.62, 0.62, 0.66)))
	_choice_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var heading := _label(title, 20, Color(1.0, 0.92, 0.55))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(heading)

	for option: Dictionary in options:
		var button := _mc_button(str(option.get("text", "确认")), Vector2(380, 42), 16)
		var option_id := str(option.get("id", ""))
		button.pressed.connect(func() -> void:
			_choice_layer.queue_free()
			_choice_layer = null
			if _choice_pauses_game:
				get_tree().paused = false
				_choice_pauses_game = false
			callback.call(option_id)
		)
		vbox.add_child(button)

	# 暂停游戏，避免选择期间被实体攻击
	if not get_tree().paused:
		get_tree().paused = true
		_choice_pauses_game = true


func show_ending(ending_id: String) -> void:
	var endings := {
		"restart": {
			"title": "收容重启",
			"body": "你启动了 O5 应急收容协议。异常被重新封锁，Site-19 恢复秩序。D-9341 被晋升为研究员。",
			"color": Color("#5BD463"),
		},
		"nuke": {
			"title": "核爆",
			"body": "你按下核爆开关。Site-19 在一道白光中蒸发，异常与站点同归于尽。地面上只剩一个巨大的坑。",
			"color": Color("#FF7A4A"),
		},
		"snake": {
			"title": "蛇之手",
			"body": "你循着通风管道里的衔尾蛇标记离开站点，加入了蛇之手。从此基金会名单上多了一个失踪的 D 级。",
			"color": Color("#B36BD8"),
		},
	}
	var data: Dictionary = endings.get(ending_id, {"title": "未知结局", "body": "", "color": ACCENT})
	if _ending_layer != null and is_instance_valid(_ending_layer):
		_ending_layer.queue_free()
	_ending_layer = Control.new()
	_ending_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_ending_layer)

	var bg := McStyle.dirt_background(Color(0.26, 0.26, 0.30), 0.62)
	_ending_layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.position = Vector2(-290, -150)
	vbox.custom_minimum_size = Vector2(580, 0)
	vbox.add_theme_constant_override("separation", 16)
	_ending_layer.add_child(vbox)

	var title := _label("结局：" + str(data["title"]), 42, data["color"])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var body := _label(str(data["body"]), 16, Color(0.92, 0.94, 0.96))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(560, 0)
	vbox.add_child(body)

	var button := _mc_button("返回主菜单", Vector2(260, 46), 18)
	button.pressed.connect(_return_to_menu)
	vbox.add_child(button)

	get_tree().paused = true


# --- 背包面板（MC 风格，拖拽移动） ---

func _build_inventory_screen(root: Control) -> void:
	_inventory_layer = Control.new()
	_inventory_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inventory_layer.visible = false
	_inventory_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_inventory_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.8)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.process_mode = Node.PROCESS_MODE_ALWAYS
	_inventory_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.process_mode = Node.PROCESS_MODE_ALWAYS
	_inventory_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 0)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.1, 0.98), Color(0.4, 0.42, 0.46, 0.9), 6))
	center.add_child(panel)
	_inventory_panel = panel

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var title := _label("背包", 18, Color(0.95, 0.95, 0.95))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := _label("点击物品拾起 → 点击物品栏/背包目标格放下 · 放进物品栏后按 1-9 使用 · 拖出面板外松手丢弃", 10, Color(0.62, 0.68, 0.74))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	vbox.add_child(_label("物品栏", 12, Color(0.85, 0.9, 0.95)))
	_inv_hotbar_box = HBoxContainer.new()
	_inv_hotbar_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_inv_hotbar_box)

	vbox.add_child(_label("背包", 12, Color(0.85, 0.9, 0.95)))
	_inv_backpack_grid = GridContainer.new()
	_inv_backpack_grid.columns = 9
	_inv_backpack_grid.add_theme_constant_override("h_separation", 4)
	_inv_backpack_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(_inv_backpack_grid)

	_inv_message = _label("", 11, WARN)
	_inv_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_inv_message)

	# 关闭按钮：手机端没有 Tab 键，且背包打开时虚拟按键会被暂停逻辑收起，
	# 必须给一个面板内的关闭入口，否则点开背包后关不掉
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var close_button := _mc_button("关闭（Tab / 暂停键）", Vector2(220, 38), 15)
	close_button.pressed.connect(_toggle_inventory)
	footer.add_child(close_button)
	vbox.add_child(footer)


func _toggle_inventory() -> void:
	if _inventory_layer == null or GameState.dead:
		return
	if _pause_layer.visible:
		return
	if not _inventory_open and _ending_layer != null and is_instance_valid(_ending_layer):
		return
	if not _inventory_open and _choice_layer != null and is_instance_valid(_choice_layer):
		return
	_inventory_open = not _inventory_open
	_inventory_layer.visible = _inventory_open
	get_tree().paused = _inventory_open
	EventBus.inventory_toggled.emit(_inventory_open)
	if _inventory_open:
		_inv_message.text = ""
		_refresh_inventory_panel()
	else:
		# 关闭面板时把手上拿着的物品放回原容器，避免丢失
		_clear_held(true)


func _make_slot(item_id: String, in_hotbar: bool, index: int) -> Control:
	var slot := InventorySlot.new()
	slot.setup(item_id, in_hotbar, self, index)
	return slot


func _refresh_inventory_panel() -> void:
	if _inv_hotbar_box == null or _inv_backpack_grid == null:
		return
	for child in _inv_hotbar_box.get_children():
		_inv_hotbar_box.remove_child(child)
		child.queue_free()
	for i in GameState.hotbar_capacity():
		var item_id := GameState.hotbar_item(i)
		_inv_hotbar_box.add_child(_make_slot(item_id, true, i))
	for child in _inv_backpack_grid.get_children():
		_inv_backpack_grid.remove_child(child)
		child.queue_free()
	for i in GameState.BACKPACK_SIZE:
		var item_id := GameState.backpack_item(i)
		_inv_backpack_grid.add_child(_make_slot(item_id, false, i))


func _show_message(text: String, color: Color) -> void:
	if _inv_message != null:
		_inv_message.text = text
		_inv_message.add_theme_color_override("font_color", color)


func _on_slot_pressed(item_id: String, in_hotbar: bool, slot_index: int) -> void:
	if _held_item == "":
		if item_id == "" or GameState.item_count(item_id) <= 0:
			return
		# 拾起：立即从原格子取出，原格变空，图标跟随鼠标
		_held_count = GameState.item_count(item_id)
		_held_from_hotbar = in_hotbar
		_press_hotbar = in_hotbar
		_press_index = slot_index
		GameState.remove_item(item_id, _held_count)
		_show_held_icon(item_id)
		_refresh_inventory_panel()
		_show_message("已拾起 %d 个「%s」，点击目标格放下（点回原格=放回）" % [_held_count, str(GameState.item_definition(item_id).get("name", item_id))], Color(0.75, 0.85, 0.95))
		return
	# 放下到点击的那个格子：空=放入，同种=叠加，不同=交换（不会自动跳到别的空格）
	var result := GameState.exchange_slot(_held_item, _held_count, in_hotbar, slot_index)
	if not bool(result.get("ok", false)):
		_show_message("这个格子无法放入", WARN)
		return
	var displaced := str(result.get("displaced", ""))
	var displaced_count := int(result.get("displaced_count", 0))
	if displaced != "" and displaced_count > 0:
		var old_name := str(GameState.item_definition(_held_item).get("name", _held_item))
		var new_name := str(GameState.item_definition(displaced).get("name", displaced))
		_held_count = displaced_count
		_show_held_icon(displaced)
		_refresh_inventory_panel()
		_show_message("已交换：「%s」放进了格子，「%s」现在在你手上" % [old_name, new_name], ACCENT)
	else:
		_clear_held(false)
		_refresh_inventory_panel()
		_show_message("已放入" + ("物品栏" if in_hotbar else "背包"), ACCENT)


func _cancel_held() -> void:
	if _held_item != "" and _held_count > 0:
		GameState.place_item(_held_item, _held_count, _held_from_hotbar, _press_index)
	_clear_held(false)
	_refresh_inventory_panel()
	_show_message("已放回原处", Color(0.75, 0.85, 0.95))


func _show_held_icon(item_id: String) -> void:
	if _inventory_layer == null:
		return
	if _held_icon != null and is_instance_valid(_held_icon):
		_held_icon.queue_free()
		_held_icon = null
	var def := GameState.item_definition(item_id)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2(38, 38)
	var icon_path := str(def.get("icon", ""))
	if icon_path != "" and ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path) as Texture2D
	icon.modulate = Color(str(def.get("tint", "#ffffff")))
	icon.modulate.a = 0.9
	_inventory_layer.add_child(icon)
	_held_icon = icon
	_held_item = item_id
	_update_held_position()


func _clear_held(return_item := false) -> void:
	if return_item and _held_item != "" and _held_count > 0:
		# 优先放回原位；原位被占则放进第一个空格
		if not GameState.place_item(_held_item, _held_count, _held_from_hotbar, _press_index):
			GameState.place_item(_held_item, _held_count, _held_from_hotbar)
	_held_item = ""
	_held_count = 0
	if _held_icon != null and is_instance_valid(_held_icon):
		_held_icon.queue_free()
	_held_icon = null


func _update_held_position() -> void:
	if _held_icon == null or not is_instance_valid(_held_icon):
		return
	_held_icon.position = get_viewport().get_mouse_position() - Vector2(19, 19)


func _input(event: InputEvent) -> void:
	# 松开鼠标：落在别的格子 = 放下；拖出面板 = 丢弃；落在按下时的原格 = 保持拾起
	if _held_item == "" or _inventory_layer == null or not _inventory_open:
		return
	if not (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered is InventorySlot:
		if hovered.in_hotbar == _press_hotbar and hovered.slot_index == _press_index:
			return
		_on_slot_pressed(hovered.item_id, hovered.in_hotbar, hovered.slot_index)
		return
	if _inventory_panel != null and not _inventory_panel.get_global_rect().has_point(get_viewport().get_mouse_position()):
		EventBus.item_dropped.emit(_held_item, _held_count)
		_show_message("已丢弃到地上（按 E 捡回）", WARN)
		_clear_held(false)
