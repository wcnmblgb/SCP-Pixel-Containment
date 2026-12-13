extends CanvasLayer
## 局内 MC 风格 HUD：红心血条、顶部统计时钟、左下角装备格、底部经典绿经验条

signal pause_button_pressed

const HEART_BG: Texture2D = preload("res://assets/textures/ui/heart_bg.png")
const HEART_BG_BLINK: Texture2D = preload("res://assets/textures/ui/heart_bg_blink.png")
const HEART_FULL: Texture2D = preload("res://assets/textures/ui/heart_full.png")
const HEART_HALF: Texture2D = preload("res://assets/textures/ui/heart_half.png")
const HEART_FULL_BLINK: Texture2D = preload("res://assets/textures/ui/heart_full_blink.png")
const HEART_HALF_BLINK: Texture2D = preload("res://assets/textures/ui/heart_half_blink.png")
const HEART_POISON_FULL: Texture2D = preload("res://assets/textures/ui/heart_poison_full.png")
const HEART_POISON_HALF: Texture2D = preload("res://assets/textures/ui/heart_poison_half.png")
const HEART_GOLD_FULL: Texture2D = preload("res://assets/textures/ui/heart_gold_full.png")
const HEART_GOLD_HALF: Texture2D = preload("res://assets/textures/ui/heart_gold_half.png")
const SLOT_BG: Texture2D = preload("res://assets/textures/ui/weapon_slot.png")
const COMPASS_ARROW_TEX: Texture2D = preload("res://assets/textures/items/compass_arrow.png")
const CHEST_ICON_TEX: Texture2D = preload("res://assets/textures/items/chest.png")
const WITHER_ICON_TEX: Texture2D = preload("res://assets/textures/items/wither_skull.png")
const GOLEM_ICON_TEX: Texture2D = preload("res://assets/textures/items/iron_ingot.png")
const CREEPER_ICON_TEX: Texture2D = preload("res://assets/textures/items/gunpowder.png")
const WITCH_ICON_TEX: Texture2D = preload("res://assets/textures/items/splash_potion_poison.png")
const ENDER_ICON_TEX: Texture2D = preload("res://assets/textures/items/ender_pearl.png")

@onready var root_ctrl: Control = $Root
@onready var hearts_row: GridContainer = $Root/TopLeft/HeartsRow
@onready var gold_hearts_row: GridContainer = $Root/TopLeft/GoldHeartsRow
@onready var hp_text: Label = $Root/TopLeft/HpLabel
@onready var poison_box: HBoxContainer = $Root/TopLeft/PoisonBox
@onready var poison_label: Label = $Root/TopLeft/PoisonBox/PoisonLabel
@onready var timer_label: Label = $Root/TopRight/TimerLabel
@onready var mc_clock_label: Label = $Root/TopRight/McClockLabel
@onready var wave_label: Label = $Root/TopRight/StatsRow/WaveLabel
@onready var kills_label: Label = $Root/TopRight/StatsRow/KillsLabel
@onready var diamonds_label: Label = $Root/TopRight/StatsRow/DiaBox/DiamondsLabel
@onready var pause_btn: Button = $Root/TopRight/PauseButton
@onready var xp_bar: TextureProgressBar = $Root/BottomCenter/XpBar
@onready var level_label: Label = $Root/BottomCenter/LevelLabel
@onready var slots_grid: GridContainer = $Root/BottomLeft/SlotsGrid
@onready var freeze_overlay: ColorRect = $Root/FreezeOverlay
@onready var freeze_box: HBoxContainer = $Root/FreezeBox
@onready var freeze_label: Label = $Root/FreezeBox/FreezeLabel
@onready var boss_bar_box: VBoxContainer = $Root/BossBarBox
@onready var boss_name_label: Label = $Root/BossBarBox/BossNameLabel
@onready var boss_bar_fill: ColorRect = $Root/BossBarBox/BossBarBg/BossBarFill
@onready var compass_layer: Control = $Root/CompassLayer

var _compass_markers: Array[Control] = []
var _heart_slots: Array[Control] = []
var _enchant_glow_nodes: Array[CanvasItem] = []
var _last_total_hp: int = -1
var _last_base_cap: int = -1
var _last_gold_hp: int = -1
var _hurt_flash_timer: float = 0.0
var _low_hp_jitter_timer: float = 0.0


func _ready() -> void:
	McUiHelper.style_button(pause_btn)
	pause_btn.pressed.connect(func() -> void: pause_button_pressed.emit())

	RogueState.hp_changed.connect(_on_hp_changed)
	RogueState.xp_changed.connect(_on_xp_changed)
	RogueState.stats_changed.connect(_refresh_stats)
	RogueState.weapons_changed.connect(_refresh_slots)
	RogueState.inventory_changed.connect(_refresh_slots)
	RogueState.upgrade_applied.connect(_on_upgrade_applied)
	RogueState.enemy_freeze_changed.connect(_on_freeze_changed)
	RogueState.boss_spawned.connect(_on_boss_spawned)
	RogueState.boss_hp_changed.connect(_on_boss_hp_changed)
	RogueState.diamonds_changed.connect(_on_diamonds_changed)
	RogueState.poison_changed.connect(_on_poison_changed)

	_on_hp_changed(RogueState.hp, RogueState.max_hp)
	_on_xp_changed(RogueState.xp, RogueState.xp_to_next, RogueState.level)
	_on_freeze_changed(RogueState.enemy_freeze_timer)
	_on_poison_changed(RogueState.poison_timer)
	boss_bar_box.visible = RogueState.boss_active
	_refresh_stats()
	_refresh_slots()


func _on_upgrade_applied(_id: String) -> void:
	_refresh_slots()


func _on_diamonds_changed(_v: int) -> void:
	_refresh_stats()


func _process(delta: float) -> void:
	var dur: float = RogueState.get_match_duration()
	if RogueState.boss_active:
		timer_label.text = "BOSS战!"
		timer_label.add_theme_color_override("font_color", Color(0.95, 0.45, 1.0))
		wave_label.text = "终极决战"
	else:
		var remain: float = maxf(0.0, dur - RogueState.elapsed_time)
		timer_label.text = RogueState.format_time(remain)
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
		wave_label.text = "黎明再临" if RogueState.elapsed_time >= dur else "第 %d 波" % RogueState.current_wave

	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
		_refresh_hearts_visual()

	if RogueState.hp > 0 and RogueState.hp <= 4:
		_low_hp_jitter_timer -= delta
		if _low_hp_jitter_timer <= 0.0:
			_low_hp_jitter_timer = 0.09
			for slot: Control in _heart_slots:
				var icon := slot.get_child(0) as Control
				icon.position.y = -3.0 if (randi() % 3 == 0) else 0.0
	else:
		for slot: Control in _heart_slots:
			var icon := slot.get_child(0) as Control
			if icon.position.y != 0.0:
				icon.position.y = 0.0

	_refresh_mc_clock()
	_update_compass_markers()
	if not _enchant_glow_nodes.is_empty():
		var pulse: float = 0.55 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.005)
		for gnode: CanvasItem in _enchant_glow_nodes:
			if is_instance_valid(gnode):
				gnode.modulate.a = pulse


func _refresh_mc_clock() -> void:
	var phase: String = RogueState.get_mc_phase_name()
	mc_clock_label.text = "%s %s" % [phase, RogueState.format_mc_clock()]
	var h: float = RogueState.get_mc_day_hours()
	if h < 5.0 or h >= 20.5:
		mc_clock_label.add_theme_color_override("font_color", Color(0.62, 0.78, 1.0))
	elif h < 7.5:
		mc_clock_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.48))
	elif h < 16.5:
		mc_clock_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.75))
	else:
		mc_clock_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.42))


func _on_poison_changed(remaining: float) -> void:
	var active: bool = remaining > 0.0
	poison_box.visible = active
	if active:
		poison_label.text = "剧毒效果：%.1fs" % remaining
	hearts_row.modulate = Color.WHITE
	_refresh_hearts_visual()


func _on_hp_changed(current_hp: int, max_hp: int) -> void:
	var absorb: int = RogueState.absorption_hp
	if absorb > 0:
		hp_text.text = "生命 %d/%d (+%d 黄心)" % [current_hp, max_hp, absorb]
	else:
		hp_text.text = "生命 %d/%d" % [current_hp, max_hp]
	var total_hp: int = RogueState.get_effective_total_hp()
	if _last_total_hp >= 0 and total_hp < _last_total_hp:
		_hurt_flash_timer = 0.36
	_last_total_hp = total_hp

	var base_cap: int = maxi(2, max_hp)
	if base_cap != _last_base_cap:
		_last_base_cap = base_cap
		_rebuild_heart_slots(base_cap)
	_refresh_hearts_visual()


func _rebuild_heart_slots(base_cap: int) -> void:
	_heart_slots.clear()
	for c in hearts_row.get_children():
		hearts_row.remove_child(c)
		c.queue_free()

	var heart_count: int = ceili(float(base_cap) / 2.0)
	for _i in range(heart_count):
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(27, 27)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.size = Vector2(27, 27)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		hearts_row.add_child(slot)
		_heart_slots.append(slot)


func _refresh_hearts_visual() -> void:
	var base_hp: int = maxi(0, RogueState.hp)
	var extra_hp: int = maxi(0, RogueState.absorption_hp)
	var base_hearts: int = ceili(float(RogueState.get_base_max_hp()) / 2.0)
	var poisoned: bool = RogueState.poison_timer > 0.0
	var blinking: bool = _hurt_flash_timer > 0.0 and (int(_hurt_flash_timer * 14.0) % 2 == 0)

	for i in range(_heart_slots.size()):
		var icon := _heart_slots[i].get_child(0) as TextureRect
		var heart_hp: int = base_hp - i * 2
		var is_gold_slot: bool = i >= base_hearts
		if heart_hp >= 2:
			if is_gold_slot:
				icon.texture = HEART_GOLD_FULL
			elif poisoned:
				icon.texture = HEART_POISON_FULL
			elif blinking:
				icon.texture = HEART_FULL_BLINK
			else:
				icon.texture = HEART_FULL
		elif heart_hp == 1:
			if is_gold_slot:
				icon.texture = HEART_GOLD_HALF
			elif poisoned:
				icon.texture = HEART_POISON_HALF
			elif blinking:
				icon.texture = HEART_HALF_BLINK
			else:
				icon.texture = HEART_HALF
		else:
			icon.texture = HEART_BG_BLINK if blinking else HEART_BG

	if extra_hp != _last_gold_hp:
		_last_gold_hp = extra_hp
		_rebuild_gold_hearts(extra_hp)


func _rebuild_gold_hearts(extra_hp: int) -> void:
	for c in gold_hearts_row.get_children():
		gold_hearts_row.remove_child(c)
		c.queue_free()

	if extra_hp <= 0:
		gold_hearts_row.visible = false
		return

	gold_hearts_row.visible = true
	var gold_count: int = ceili(float(extra_hp) / 2.0)
	for i in range(gold_count):
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(27, 27)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.size = Vector2(27, 27)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var seg_hp: int = extra_hp - i * 2
		icon.texture = HEART_GOLD_FULL if seg_hp >= 2 else HEART_GOLD_HALF
		slot.add_child(icon)
		gold_hearts_row.add_child(slot)


func _on_xp_changed(current_xp: int, xp_to_next: int, level: int) -> void:
	xp_bar.max_value = maxf(1.0, float(xp_to_next))
	xp_bar.value = float(current_xp)
	level_label.text = "Lv.%d" % level


func _refresh_stats() -> void:
	kills_label.text = "击杀: %d" % RogueState.kills
	diamonds_label.text = "%d" % RogueState.run_diamonds


func _on_boss_spawned(boss_node: Node) -> void:
	boss_bar_box.visible = true
	if boss_node != null and boss_node.get("max_hp") != null:
		var mhp: int = int(boss_node.get("max_hp"))
		_on_boss_hp_changed(mhp, mhp)


func _on_boss_hp_changed(current_hp: int, max_hp: int) -> void:
	var ratio: float = clampf(float(current_hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	boss_bar_fill.size.x = 460.0 * ratio
	boss_name_label.text = "凋灵魔王（%d / %d）" % [maxi(0, current_hp), max_hp]
	if current_hp <= 0:
		boss_bar_box.visible = false


func _update_compass_markers() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player):
		for m in _compass_markers:
			m.visible = false
		return

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	var cam_center: Vector2 = cam.get_screen_center_position() if cam != null else player.global_position
	var zoom_vec: Vector2 = cam.zoom if cam != null else Vector2(3.0, 3.0)
	var vp_size: Vector2 = root_ctrl.size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(1280.0, 720.0)
	var half_vp: Vector2 = vp_size * 0.5

	# 收集所有需要指示的高优先级目标（宝箱、关底 Boss、精英怪）
	var targets: Array[Dictionary] = []
	for chest in get_tree().get_nodes_in_group("treasure_chest"):
		if is_instance_valid(chest):
			targets.append({"pos": (chest as Node2D).global_position, "kind": "chest"})
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		if enemy.get("is_boss") == true:
			targets.append({"pos": (enemy as Node2D).global_position, "kind": "boss"})
		elif enemy.get("is_elite") == true:
			var ekind: String = str(enemy.get("elite_kind")) if enemy.get("elite_kind") != null else "elite"
			targets.append({"pos": (enemy as Node2D).global_position, "kind": ekind})

	var visible_idx: int = 0
	var pad_x: float = half_vp.x - 48.0
	var pad_y: float = half_vp.y - 82.0

	for t: Dictionary in targets:
		var world_pos: Vector2 = t["pos"] as Vector2
		var screen_pos: Vector2 = (world_pos - cam_center) * zoom_vec + half_vp
		# 已进入画面内时不显示边缘箭头
		if screen_pos.x >= 20.0 and screen_pos.x <= vp_size.x - 20.0 and screen_pos.y >= 20.0 and screen_pos.y <= vp_size.y - 20.0:
			continue

		var delta: Vector2 = screen_pos - half_vp
		if delta.length_squared() < 1.0:
			delta = Vector2.RIGHT
		var scale_x: float = pad_x / maxf(0.001, absf(delta.x))
		var scale_y: float = pad_y / maxf(0.001, absf(delta.y))
		var edge_pos: Vector2 = half_vp + delta * minf(scale_x, scale_y)
		# 避让右上角暂停栏、左下角装备槽以及 Boss 战顶部血条区，确保图标与距离数字不被控件遮挡
		if edge_pos.x > vp_size.x - 190.0 and edge_pos.y < 142.0:
			edge_pos.y = 142.0
		elif edge_pos.x < 245.0 and edge_pos.y > vp_size.y - 122.0:
			edge_pos.y = vp_size.y - 122.0
		elif RogueState.boss_active and edge_pos.y < 114.0 and absf(edge_pos.x - half_vp.x) < 255.0:
			edge_pos.y = 114.0

		var marker: Control = _get_or_create_marker(visible_idx)
		_apply_marker_visual(marker, edge_pos, delta.angle(), t["kind"] as String, world_pos.distance_to(player.global_position))
		visible_idx += 1

	for j in range(visible_idx, _compass_markers.size()):
		_compass_markers[j].visible = false


func _get_or_create_marker(idx: int) -> Control:
	while _compass_markers.size() <= idx:
		var root_m := Control.new()
		root_m.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var arrow := TextureRect.new()
		arrow.name = "Arrow"
		arrow.texture = COMPASS_ARROW_TEX
		arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		arrow.size = Vector2(28, 28)
		arrow.position = Vector2(-14, -14)
		arrow.pivot_offset = Vector2(14, 14)
		root_m.add_child(arrow)

		var badge := TextureRect.new()
		badge.name = "Badge"
		badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		badge.size = Vector2(22, 22)
		badge.position = Vector2(-11, -34)
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		root_m.add_child(badge)

		var dist_lbl := Label.new()
		dist_lbl.name = "DistLabel"
		dist_lbl.position = Vector2(-24, 14)
		dist_lbl.size = Vector2(48, 18)
		dist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dist_lbl.add_theme_font_size_override("font_size", 11)
		dist_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		dist_lbl.add_theme_constant_override("outline_size", 3)
		root_m.add_child(dist_lbl)

		compass_layer.add_child(root_m)
		_compass_markers.append(root_m)
	return _compass_markers[idx]


func _apply_marker_visual(marker: Control, edge_pos: Vector2, angle_rad: float, kind: String, dist_px: float) -> void:
	marker.visible = true
	marker.position = edge_pos
	var arrow := marker.get_node("Arrow") as TextureRect
	var badge := marker.get_node("Badge") as TextureRect
	var dist_lbl := marker.get_node("DistLabel") as Label

	arrow.rotation = angle_rad
	var meters: int = maxi(1, roundi(dist_px / 16.0))
	dist_lbl.text = "%dm" % meters

	if kind == "chest":
		badge.texture = CHEST_ICON_TEX
		arrow.modulate = Color(1.0, 0.90, 0.35)
		dist_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	elif kind == "iron_golem":
		badge.texture = GOLEM_ICON_TEX
		arrow.modulate = Color(0.85, 0.90, 0.96)
		dist_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	elif kind == "creeper_squad":
		badge.texture = CREEPER_ICON_TEX
		arrow.modulate = Color(0.45, 1.0, 0.45)
		dist_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55))
	elif kind == "witch":
		badge.texture = WITCH_ICON_TEX
		arrow.modulate = Color(0.85, 0.40, 1.0)
		dist_lbl.add_theme_color_override("font_color", Color(0.90, 0.55, 1.0))
	elif kind == "enderman_squad":
		badge.texture = ENDER_ICON_TEX
		arrow.modulate = Color(0.75, 0.38, 1.0)
		dist_lbl.add_theme_color_override("font_color", Color(0.82, 0.52, 1.0))
	else:
		badge.texture = WITHER_ICON_TEX
		arrow.modulate = Color(1.0, 0.40, 0.85) if kind == "boss" else Color(1.0, 0.55, 0.45)
		dist_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.95))


func _on_freeze_changed(remaining: float) -> void:
	var active: bool = remaining > 0.0
	freeze_overlay.visible = active
	freeze_box.visible = active
	if active:
		freeze_label.text = "全屏冻结中：%.1fs" % remaining


func _refresh_slots() -> void:
	_enchant_glow_nodes.clear()
	for c in slots_grid.get_children():
		slots_grid.remove_child(c)
		c.queue_free()

	# 第一行固定 5 个武器槽位
	var weapon_keys: Array = RogueState.weapons.keys()
	for i in range(RogueState.MAX_WEAPON_SLOTS):
		if i < weapon_keys.size():
			var wid: String = weapon_keys[i]
			var lv: int = RogueState.weapons[wid]
			var disp: Dictionary = RogueState.get_item_display_info("weapon", wid, lv)
			_add_gear_slot(wid, disp["icon"] as String, lv, Color(1.0, 0.92, 0.45))
		else:
			_add_empty_slot()

	# 第二行固定 5 个被动槽位
	var passive_keys: Array = RogueState.passives.keys()
	for i in range(RogueState.MAX_PASSIVE_SLOTS):
		if i < passive_keys.size():
			var pid: String = passive_keys[i]
			var lv: int = RogueState.passives[pid]
			var disp_p: Dictionary = RogueState.get_item_display_info("passive", pid, lv)
			_add_gear_slot(pid, disp_p["icon"] as String, lv, Color(0.6, 0.95, 1.0))
		else:
			_add_empty_slot()


func _add_empty_slot() -> void:
	var frame := TextureRect.new()
	frame.texture = SLOT_BG
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.custom_minimum_size = Vector2(36, 36)
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.modulate = Color(1.0, 1.0, 1.0, 0.35)
	slots_grid.add_child(frame)


func _add_gear_slot(item_id: String, icon_path: String, lv: int, lv_color: Color) -> void:
	var frame := TextureRect.new()
	frame.texture = SLOT_BG
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.custom_minimum_size = Vector2(36, 36)
	frame.stretch_mode = TextureRect.STRETCH_SCALE

	var is_evo: bool = RogueState.is_evolution_weapon(item_id)
	var enc_id: String = RogueState.get_item_enchant(item_id)
	var has_enc: bool = not is_evo and enc_id != "" and RogueState.ENCHANT_DEFS.has(enc_id)
	if is_evo or has_enc:
		var glow := Panel.new()
		glow.anchor_right = 1.0
		glow.anchor_bottom = 1.0
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		if is_evo:
			sb.bg_color = Color(0.55, 0.22, 0.05, 0.36)
			sb.border_color = Color(1.0, 0.65, 0.18, 0.96)
		else:
			sb.bg_color = Color(0.45, 0.16, 0.85, 0.34)
			sb.border_color = Color(0.80, 0.42, 1.0, 0.96)
		sb.set_border_width_all(2)
		glow.add_theme_stylebox_override("panel", sb)
		frame.add_child(glow)
		if has_enc:
			_enchant_glow_nodes.append(glow)

	var icon := TextureRect.new()
	icon.texture = load(icon_path)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.anchor_left = 0.14
	icon.anchor_top = 0.14
	icon.anchor_right = 0.86
	icon.anchor_bottom = 0.86
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(icon)

	if has_enc:
		var edef: Dictionary = RogueState.ENCHANT_DEFS[enc_id]
		var enc_lbl := Label.new()
		enc_lbl.text = str(edef.get("short", "魔"))
		enc_lbl.add_theme_font_size_override("font_size", 10)
		enc_lbl.add_theme_color_override("font_color", edef.get("color", Color(0.85, 0.55, 1.0)))
		enc_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		enc_lbl.add_theme_constant_override("outline_size", 3)
		enc_lbl.anchor_left = 0.06
		enc_lbl.anchor_top = 0.02
		enc_lbl.anchor_right = 0.55
		enc_lbl.anchor_bottom = 0.50
		frame.add_child(enc_lbl)

	var lbl := Label.new()
	lbl.text = "极" if is_evo else "%d" % lv
	lbl.add_theme_font_size_override("font_size", 11 if is_evo else 12)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28) if is_evo else lv_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.anchor_left = 0.5
	lbl.anchor_top = 0.42
	lbl.anchor_right = 0.94
	lbl.anchor_bottom = 0.98
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	frame.add_child(lbl)

	slots_grid.add_child(frame)
