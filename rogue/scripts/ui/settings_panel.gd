extends CanvasLayer
## 共用 Minecraft 原版「音乐与声音选项」设置面板（主菜单与暂停菜单统一复用）

signal settings_closed()

@onready var dirt_bg: TextureRect = $Root/DirtBg
@onready var dim_bg: ColorRect = $Root/DimBg
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var master_slider: McOptionSlider = $Root/Center/Panel/VBox/SlidersBox/MasterSlider
@onready var bgm_slider: McOptionSlider = $Root/Center/Panel/VBox/SlidersBox/BgmSlider
@onready var sfx_slider: McOptionSlider = $Root/Center/Panel/VBox/SlidersBox/SfxSlider
@onready var track_label: Label = $Root/Center/Panel/VBox/NowPlayingLabel
@onready var reset_btn: Button = $Root/Center/Panel/VBox/BtnRow/ResetButton
@onready var done_btn: Button = $Root/Center/Panel/VBox/BtnRow/DoneButton


func _ready() -> void:
	visible = false
	main_panel.add_theme_stylebox_override("panel", McUiHelper.make_panel_box(Color(0.09, 0.10, 0.12, 0.94), Color(0.62, 0.65, 0.70)))
	McUiHelper.style_button(reset_btn)
	McUiHelper.style_button(done_btn)

	_bind_slider(master_slider, "主音量", "master", false)
	_bind_slider(bgm_slider, "背景音乐", "bgm", false)
	_bind_slider(sfx_slider, "效果音效", "sfx", true)

	reset_btn.pressed.connect(_on_reset_pressed)
	done_btn.pressed.connect(close_settings)
	RogueState.audio_settings_changed.connect(_sync_sliders_from_state)
	RogueAudio.bgm_changed.connect(_on_bgm_changed)
	_sync_sliders_from_state()
	_refresh_now_playing()


func _on_bgm_changed(_k: String) -> void:
	_refresh_now_playing()


func _bind_slider(slider: McOptionSlider, title: String, key: String, play_click_on_commit: bool) -> void:
	slider.option_label = title
	slider.bus_key = key
	slider.value_preview.connect(func(v: float) -> void:
		RogueState.set_audio_volume(key, v, false)
	)
	slider.value_committed.connect(func(v: float) -> void:
		RogueState.set_audio_volume(key, v, true)
		if play_click_on_commit:
			RogueAudio.play("click", -6.0, 1.0, 0.03)
	)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close_settings()
		get_viewport().set_input_as_handled()


func open_settings(in_world: bool = false) -> void:
	dirt_bg.visible = not in_world
	dim_bg.color = Color(0.0, 0.0, 0.0, 0.72) if in_world else Color(0.0, 0.0, 0.0, 0.42)
	_sync_sliders_from_state()
	_refresh_now_playing()
	visible = true
	done_btn.grab_focus()


func close_settings() -> void:
	visible = false
	settings_closed.emit()


func _sync_sliders_from_state() -> void:
	master_slider.set_option_value(RogueState.get_audio_volume("master"))
	bgm_slider.set_option_value(RogueState.get_audio_volume("bgm"))
	sfx_slider.set_option_value(RogueState.get_audio_volume("sfx"))


func _refresh_now_playing() -> void:
	track_label.text = "当前背景音乐：%s" % RogueAudio.get_current_bgm_title()


func _on_reset_pressed() -> void:
	RogueState.reset_audio_settings()
	RogueAudio.play("click", -6.0, 1.0, 0.03)
