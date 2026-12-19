extends CanvasLayer
## 删除存档二次确认对话框（MC 像素风）：删除剧情 + 肉鸽两份进度存档，保留设置

signal confirmed()   ## 用户确认删除后发出
signal cancelled()   ## 用户取消 / Esc 关闭时发出

const WARN := Color("#F2C14E")
const DANGER := Color("#FF6B6B")
const ACCENT := Color("#73D85A")

var _done_label: Label
var _done_button: Button
var _cancel_button: Button
var _confirm_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	_build()
	visible = false


func open() -> void:
	visible = true
	AudioManager.play("click", -6)


func close() -> void:
	visible = false
	cancelled.emit()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", McStyle.panel(Color(0.10, 0.10, 0.12, 0.98), Color(0.62, 0.30, 0.30)))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := McStyle.label("删除存档", 24, DANGER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var desc := McStyle.label("将永久删除以下存档，且无法恢复：", 15, WARN)
	vbox.add_child(desc)

	var detail := McStyle.label(
		"• 剧情进度（区域、背包、门禁、收容进度、彩蛋记录）\n" +
		"• 肉鸽进度（钻石、升级、角色与模式解锁）\n\n" +
		"设置（音量、按键、触屏布局）会保留。",
		14, Color(0.92, 0.92, 0.95))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(detail)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 20)
	vbox.add_child(btn_row)

	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(170, 44)
	McStyle.button(cancel, 17)
	cancel.pressed.connect(close)
	btn_row.add_child(cancel)

	var confirm := Button.new()
	confirm.text = "确认删除"
	confirm.custom_minimum_size = Vector2(170, 44)
	McStyle.button(confirm, 17)
	confirm.add_theme_color_override("font_color", DANGER)
	confirm.pressed.connect(_on_confirm)
	btn_row.add_child(confirm)

	_done_label = McStyle.label("✓ 存档已删除", 18, ACCENT)
	_done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_done_label.visible = false
	vbox.add_child(_done_label)

	_done_button = Button.new()
	_done_button.text = "完成"
	_done_button.custom_minimum_size = Vector2(170, 44)
	McStyle.button(_done_button, 17)
	_done_button.visible = false
	_done_button.pressed.connect(close)
	btn_row.add_child(_done_button)
	_cancel_button = cancel
	_confirm_button = confirm


func _on_confirm() -> void:
	GameState.delete_save()
	GameState.new_game()      # 重置剧情内存状态，避免删档后残留旧进度
	RogueState.delete_save()  # 删肉鸽局外存档 + 重置其内存状态
	_confirm_button.visible = false
	_cancel_button.visible = false
	_done_label.visible = true
	_done_button.visible = true
	_done_button.grab_focus()
	confirmed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
