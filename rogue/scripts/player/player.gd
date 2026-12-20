extends CharacterBody2D
## 玩家控制角色（Steve）：8 向归一化移动、帧动画、相机震屏、受击无敌帧与两段式拾取检测

const BASE_SPEED: float = 82.0
const INVINCIBLE_DURATION: float = 0.65
const SPEAR_DASH_POST_INVINCIBLE: float = 0.20
const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")
const SHIELD_TEX: Texture2D = preload("res://assets/textures/items/shield.png")
const ARMOR_SHEETS: Dictionary = {
	"leather": preload("res://assets/textures/entities/armor_leather_sheet.png"),
	"copper": preload("res://assets/textures/entities/armor_copper_sheet.png"),
	"chainmail": preload("res://assets/textures/entities/armor_chainmail_sheet.png"),
	"gold": preload("res://assets/textures/entities/armor_gold_sheet.png"),
	"iron": preload("res://assets/textures/entities/armor_iron_sheet.png"),
	"diamond": preload("res://assets/textures/entities/armor_diamond_sheet.png"),
	"netherite": preload("res://assets/textures/entities/armor_netherite_sheet.png"),
}

var facing_dir: Vector2 = Vector2.RIGHT
var facing_x: float = 1.0  # 记录最后水平朝向（1.0=右, -1.0=左），供铁剑左右挥砍使用
var aim_dir: Vector2 = Vector2.RIGHT  # 攻击朝向：电脑端全程跟随鼠标（移动/冲刺时也一样），纯触屏才回退为移动朝向
var _mouse_aim_active: bool = true  # 当前是否由鼠标接管瞄准（键鼠操作始终为 true，不受触屏开关影响）
var _last_vp_mouse_pos: Vector2 = Vector2.ZERO
var _touch_input_timer: float = 0.0
var move_input_dir: Vector2 = Vector2.ZERO
var is_actively_moving: bool = false
var _walk_time: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _is_invincible: bool = false
var _is_totem_shield: bool = false
var _is_dash_shield: bool = false
var _is_block_shield: bool = false
var _invincible_timer: float = 0.0
var _shield_cd_timer: float = 0.0
var _shield_flash_timer: float = 0.0
var _proj_swift_timer: float = 0.0
var _enchant_notice_cd: float = 0.0
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_speed: float = 0.0
var _shake_strength: float = 0.0

# --- 主动翻滚 / 冲刺（无长矛=短翻滚，有长矛=长冲刺，随长矛等级增强）---
const ROLL_COOLDOWN: float = 1.1
const ROLL_DURATION: float = 0.16
const ROLL_SPEED: float = 168.0
const DASH_BASE_SPEED: float = 250.0
const DASH_BASE_DURATION: float = 0.22
var _skill_cd_timer: float = 0.0
var _skill_afterimage_timer: float = 0.0
var _skill_kind: String = ""  # "roll" / "dash"
var _night_light: PointLight2D = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var armor_sprite: Sprite2D = $Sprite2D/ArmorSprite
@onready var camera: Camera2D = $Camera2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var magnet_shape: CollisionShape2D = $MagnetArea/CollisionShape2D
@onready var collect_area: Area2D = $CollectArea
@onready var hp_bar_fill: ColorRect = $MiniHpBar/Fill


func _ready() -> void:
	add_to_group("player")
	# 没有触屏的设备（电脑）默认由鼠标接管瞄准；有触屏时由实际输入设备动态切换
	_mouse_aim_active = not DisplayServer.is_touchscreen_available()
	_last_vp_mouse_pos = get_viewport().get_mouse_position()
	var cdef: Dictionary = RogueState.get_character_def()
	var sheet_path: String = cdef.get("sheet", "")
	if sheet_path != "" and ResourceLoader.exists(sheet_path):
		sprite.texture = load(sheet_path)

	hurtbox.area_entered.connect(_on_hurtbox_area_entered)
	hurtbox.body_entered.connect(_on_hurtbox_body_entered)
	$MagnetArea.area_entered.connect(_on_magnet_area_entered)
	collect_area.area_entered.connect(_on_collect_area_entered)

	RogueState.stats_changed.connect(_update_magnet_radius)
	RogueState.inventory_changed.connect(_update_armor_visual)
	RogueState.hp_changed.connect(_on_hp_changed)
	RogueState.trigger_camera_shake.connect(_add_camera_shake)
	RogueState.totem_activated.connect(_on_totem_activated)

	_update_magnet_radius()
	_update_armor_visual()
	_on_hp_changed(RogueState.hp, RogueState.max_hp)
	_setup_night_light()
	var lim: int = int(RogueState.MAP_HALF_PX)
	camera.limit_left = -lim
	camera.limit_top = -lim
	camera.limit_right = lim
	camera.limit_bottom = lim


func _setup_night_light() -> void:
	_night_light = PointLight2D.new()
	_night_light.texture = RogueState.get_soft_light_texture()
	_night_light.texture_scale = 2.6
	_night_light.color = Color(1.0, 0.92, 0.78)
	_night_light.blend_mode = Light2D.BLEND_MODE_ADD
	_night_light.energy = 0.0
	add_child(_night_light)


func _physics_process(delta: float) -> void:
	if RogueState.is_game_over:
		is_actively_moving = false
		move_input_dir = Vector2.ZERO
		_dash_timer = 0.0
		velocity = Vector2.ZERO
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# 手机端：虚拟摇杆优先（Settings 由 SCP 模式共用，触屏开关/灵敏度/位置都在设置里）
	var joy := Settings.get_joystick_vector()
	if joy.length() > 0.12:
		input_vec = joy.limit_length(1.0)
	# 输入设备判定：鼠标一动就由鼠标接管瞄准；摇杆/触屏操作才切回触屏瞄准
	_touch_input_timer = maxf(0.0, _touch_input_timer - delta)
	var vp_mouse: Vector2 = get_viewport().get_mouse_position()
	if _touch_input_timer <= 0.0 and vp_mouse.distance_squared_to(_last_vp_mouse_pos) > 0.25:
		_mouse_aim_active = true
	_last_vp_mouse_pos = vp_mouse
	if joy.length() > 0.12:
		_mouse_aim_active = false
	if input_vec.length_squared() > 0.01:
		is_actively_moving = true
		move_input_dir = input_vec.normalized()
		if _dash_timer <= 0.0 and not _mouse_aim_active:
			facing_dir = move_input_dir
			if absf(input_vec.x) > 0.05:
				facing_x = signf(input_vec.x)
				sprite.flip_h = facing_x < 0.0
		_walk_time += delta * 10.0
		sprite.frame = int(_walk_time) % 4
	else:
		is_actively_moving = false
		move_input_dir = Vector2.ZERO
		if _dash_timer <= 0.0:
			_walk_time = 0.0
			sprite.frame = 0

	# 攻击朝向：电脑端全程跟随鼠标（移动时也不会被方向键改写），纯触屏回退为移动/水平朝向
	_update_aim_dir()

	if _proj_swift_timer > 0.0:
		_proj_swift_timer = maxf(0.0, _proj_swift_timer - delta)
	if _enchant_notice_cd > 0.0:
		_enchant_notice_cd = maxf(0.0, _enchant_notice_cd - delta)
	if _skill_cd_timer > 0.0:
		_skill_cd_timer = maxf(0.0, _skill_cd_timer - delta)

	# 主动翻滚 / 冲刺：键盘 Shift（dash 动作）或手机触屏按钮调用 try_roll_dash()
	if Input.is_action_just_pressed("dash"):
		try_roll_dash(input_vec)

	if _skill_afterimage_timer > 0.0:
		_skill_afterimage_timer -= delta
		if _skill_afterimage_timer <= 0.0 and _dash_timer > 0.0:
			_spawn_afterimage()

	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		_knockback = Vector2.ZERO
		velocity = _dash_dir * _dash_speed
		sprite.frame = 1
	else:
		_knockback = _knockback.move_toward(Vector2.ZERO, 260.0 * delta)
		var swift_boost: float = 1.15 if _proj_swift_timer > 0.0 else 1.0
		velocity = input_vec * (BASE_SPEED * RogueState.speed_mult * swift_boost) + _knockback
	_sync_armor_pose()
	move_and_slide()

	if _is_invincible:
		_invincible_timer -= delta
		if _is_totem_shield:
			sprite.modulate = Color(1.0, 0.92, 0.30, 0.88) if int(_invincible_timer * 20.0) % 2 == 0 else Color.WHITE
		elif _is_dash_shield:
			sprite.modulate = Color(0.75, 0.96, 1.0, 0.92) if (_dash_timer > 0.0 or int(_invincible_timer * 18.0) % 2 == 0) else Color.WHITE
		elif _is_block_shield:
			sprite.modulate = Color(0.82, 0.95, 1.0, 0.96)
		else:
			sprite.modulate = Color(1.0, 0.45, 0.45, 0.75) if int(_invincible_timer * 20.0) % 2 == 0 else Color.WHITE
		if _invincible_timer <= 0.0:
			_is_invincible = false
			_is_totem_shield = false
			_is_dash_shield = false
			_is_block_shield = false
			sprite.modulate = Color(0.68, 1.0, 0.58, 1.0) if RogueState.poison_timer > 0.0 else Color.WHITE
			_check_overlapping_enemies()
	else:
		if hurtbox.has_overlapping_bodies():
			_check_overlapping_enemies()
		if RogueState.poison_timer > 0.0:
			sprite.modulate = Color(0.68, 1.0, 0.58, 1.0)
		elif _proj_swift_timer > 0.0:
			sprite.modulate = Color(0.82, 0.96, 1.0, 1.0)
		elif sprite.modulate != Color.WHITE:
			sprite.modulate = Color.WHITE


func _process(delta: float) -> void:
	if _shield_cd_timer > 0.0:
		_shield_cd_timer = maxf(0.0, _shield_cd_timer - delta)
	if _shield_flash_timer > 0.0:
		_shield_flash_timer = maxf(0.0, _shield_flash_timer - delta)
	if RogueState.get_passive_level("shield") > 0 or _shield_flash_timer > 0.0:
		queue_redraw()
	if _night_light != null:
		_night_light.energy = 0.42 * RogueState.get_night_intensity()
	if _shake_strength > 0.05:
		camera.offset = Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
		_shake_strength = lerpf(_shake_strength, 0.0, 12.0 * delta)
	else:
		_shake_strength = 0.0
		camera.offset = Vector2.ZERO


func _add_camera_shake(intensity: float) -> void:
	_shake_strength = maxf(_shake_strength, intensity)


func _update_magnet_radius() -> void:
	if magnet_shape.shape is CircleShape2D:
		(magnet_shape.shape as CircleShape2D).radius = 48.0 * RogueState.pickup_radius_mult


func _update_armor_visual() -> void:
	var armor_lv: int = RogueState.get_passive_level("armor")
	if armor_lv <= 0:
		armor_sprite.visible = false
		armor_sprite.texture = null
		return
	var tier: String = str(RogueState.get_armor_tier_info(armor_lv).get("tier", "leather"))
	var tex: Texture2D = ARMOR_SHEETS.get(tier, null) as Texture2D
	armor_sprite.texture = tex
	armor_sprite.visible = (tex != null)
	_sync_armor_pose()


func _sync_armor_pose() -> void:
	armor_sprite.frame = sprite.frame
	armor_sprite.flip_h = sprite.flip_h


func _on_hp_changed(current_hp: int, max_hp: int) -> void:
	var ratio: float = clampf(float(current_hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	hp_bar_fill.size.x = 16.0 * ratio
	hp_bar_fill.color = Color(0.25, 0.9, 0.3) if ratio > 0.4 else Color(0.95, 0.25, 0.2)


func _on_magnet_area_entered(area: Area2D) -> void:
	if area.has_method("start_magnet"):
		area.call_deferred("start_magnet", self)


func _on_collect_area_entered(area: Area2D) -> void:
	if area.has_method("collect"):
		area.call_deferred("collect")


func _on_hurtbox_body_entered(body: Node2D) -> void:
	if not _is_invincible and body.is_in_group("enemy"):
		_handle_enemy_body_hit(body)


func _on_hurtbox_area_entered(area: Area2D) -> void:
	if not _is_invincible and area.is_in_group("enemy_attack"):
		var dmg: int = area.get("damage") if area.get("damage") != null else 2
		_apply_hit(dmg, area.global_position, 95.0, "projectile")
		if area.has_method("on_hit_player"):
			area.call_deferred("on_hit_player")


func _check_overlapping_enemies() -> void:
	for body in hurtbox.get_overlapping_bodies():
		if body.is_in_group("enemy"):
			if _handle_enemy_body_hit(body):
				return


func _handle_enemy_body_hit(body: Node2D) -> bool:
	if body.get("is_neutral_golem") == true and body.get("is_provoked") == false:
		return false
	var dmg: int = body.get("contact_damage") if body.get("contact_damage") != null else 2
	var took_hit: bool = _apply_hit(dmg, body.global_position)
	if took_hit and body.get("applies_poison") == true:
		var pdur: float = float(body.get("poison_duration")) if body.get("poison_duration") != null else 4.0
		var pdps: int = int(body.get("poison_damage")) if body.get("poison_damage") != null else 1
		RogueState.apply_poison(pdur, pdps)
	return took_hit or _is_invincible


func apply_explosion_damage(amount: int, source_pos: Vector2) -> void:
	if _is_invincible:
		return
	_apply_hit(amount, source_pos, 140.0, "explosion")


func is_dashing() -> bool:
	return _dash_timer > 0.0


## 供触屏冲刺按钮显示冷却（0=就绪，1=刚用完）
func get_skill_cooldown_ratio() -> float:
	var total: float = ROLL_COOLDOWN
	if RogueState.weapons.has("spear"):
		var lv: int = RogueState.get_weapon_level("spear")
		total = maxf(0.55, ROLL_COOLDOWN - float(lv - 1) * 0.1)
	return clampf(_skill_cd_timer / total, 0.0, 1.0)


## 玩家主动位移：无长矛=短翻滚，有长矛=长冲刺（距离/速度随长矛等级提升）
## 返回是否成功触发，供触屏按钮判断反馈
func try_roll_dash(preferred_dir: Vector2 = Vector2.ZERO) -> bool:
	if RogueState.is_game_over or _skill_cd_timer > 0.0:
		return false
	var has_spear: bool = RogueState.weapons.has("spear")
	var dir: Vector2 = preferred_dir
	if dir.length_squared() < 0.01:
		dir = move_input_dir
	if dir.length_squared() < 0.01:
		dir = facing_dir
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT

	if has_spear:
		# 长矛冲刺：等级越高，速度越快、持续越久、冷却越短
		var lv: int = RogueState.get_weapon_level("spear")
		var speed: float = DASH_BASE_SPEED + float(lv - 1) * 42.0
		var duration: float = DASH_BASE_DURATION + float(lv - 1) * 0.022
		_skill_cd_timer = maxf(0.55, ROLL_COOLDOWN - float(lv - 1) * 0.1)
		_skill_kind = "dash"
		start_spear_dash(dir, speed, duration, true)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -18), "长矛冲刺!", Color(0.62, 0.92, 1.0), "res://assets/textures/items/wooden_spear.png")
		RogueAudio.play("bow", -9.0, 1.5, 0.05)
	else:
		# 无长矛：短距离翻滚
		_skill_cd_timer = ROLL_COOLDOWN
		_skill_kind = "roll"
		start_spear_dash(dir, ROLL_SPEED, ROLL_DURATION, true)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -18), "翻滚", Color(0.92, 0.92, 0.72), "")

	_skill_afterimage_timer = 0.045
	_spawn_afterimage()
	return true


func _spawn_afterimage() -> void:
	if not is_inside_tree():
		return
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.hframes = sprite.hframes
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.position = Vector2.ZERO
	ghost.modulate = Color(0.55, 0.9, 1.0, 0.5) if _skill_kind == "dash" else Color(1.0, 0.95, 0.7, 0.42)
	ghost.z_index = -1
	add_child(ghost)
	var tween := create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.28)
	tween.parallel().tween_property(ghost, "scale", sprite.scale * 1.15, 0.28)
	tween.tween_callback(ghost.queue_free)


func start_spear_dash(dir: Vector2, dash_speed: float, duration: float, grant_invincible: bool = true) -> bool:
	if RogueState.is_game_over or duration <= 0.0:
		return false
	var norm_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.01 else facing_dir
	if norm_dir.length_squared() < 0.01:
		norm_dir = Vector2.RIGHT
	_dash_dir = norm_dir
	_dash_speed = maxf(dash_speed, BASE_SPEED)
	_dash_timer = duration
	facing_dir = _dash_dir
	if absf(_dash_dir.x) > 0.05:
		facing_x = signf(_dash_dir.x)
		sprite.flip_h = facing_x < 0.0
	_sync_armor_pose()
	if grant_invincible:
		_is_invincible = true
		_invincible_timer = maxf(_invincible_timer, duration + SPEAR_DASH_POST_INVINCIBLE)
		if not _is_totem_shield:
			_is_dash_shield = true
	return true


func steer_spear_dash(new_dir: Vector2) -> void:
	if _dash_timer <= 0.0 or new_dir.length_squared() < 0.01:
		return
	_dash_dir = new_dir.normalized()
	facing_dir = _dash_dir
	if absf(_dash_dir.x) > 0.05:
		facing_x = signf(_dash_dir.x)
		sprite.flip_h = facing_x < 0.0
	_sync_armor_pose()


func _on_totem_activated(revive_hp: int) -> void:
	_is_invincible = true
	_is_totem_shield = true
	_is_dash_shield = false
	_is_block_shield = false
	_invincible_timer = 2.0
	var is_immortal: bool = RogueState._consumed_evos.has("evo_immortal_totem") and revive_hp >= RogueState.max_hp
	var notice_txt: String = ("金果图腾满血复活! +%d 生命" if is_immortal else "不死图腾复活! +%d 生命") % revive_hp
	var icon_p: String = "res://assets/textures/items/immortal_totem.png" if is_immortal else "res://assets/textures/items/totem.png"
	RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -18), notice_txt, Color(1.0, 0.92, 0.30), icon_p)

	# 释放金绿色神圣冲击波震飞周边怪物
	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var wave := Node2D.new()
		wave.set_script(EXPLOSION_WAVE_SCRIPT)
		wave.global_position = global_position
		wave.z_index = 25
		effects.add_child(wave)
		wave.setup(105.0, Color(0.55, 1.0, 0.45), Color(1.0, 0.88, 0.25))

	var push_r2: float = 110.0 * 110.0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		if global_position.distance_squared_to(enemy.global_position) <= push_r2 and enemy.has_method("take_damage"):
			var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = Vector2.UP
			enemy.take_damage(1, push_dir * 185.0, Color(1.0, 0.92, 0.35), "melee")


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch_input_timer = 0.5
		_mouse_aim_active = false
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		# device == -1 是触屏模拟出来的鼠标事件，不能算作鼠标操作
		if event.device != -1:
			_mouse_aim_active = true


## 电脑端攻击朝向全程跟随鼠标（移动、冲刺时也由鼠标决定）；纯触屏才回退为移动朝向
func _update_aim_dir() -> void:
	if _mouse_aim_active:
		var md: Vector2 = get_global_mouse_position() - global_position
		if md.length() > 4.0:
			aim_dir = md.normalized()
			# 人物贴图只有左右翻转；冲刺期间不改翻转，朝向仍由冲刺方向接管
			if _dash_timer <= 0.0 and absf(aim_dir.x) > 0.05:
				facing_x = signf(aim_dir.x)
				sprite.flip_h = facing_x < 0.0
				facing_dir = aim_dir
			return
	# 触屏：跟随移动朝向
	if move_input_dir.length_squared() > 0.01:
		aim_dir = move_input_dir.normalized()
	else:
		aim_dir = Vector2(facing_x, 0.0)


## 供武器读取攻击朝向
func get_aim_dir() -> Vector2:
	return aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.RIGHT


func get_shield_dir() -> Vector2:
	return get_aim_dir()


func _try_shield_block(source_pos: Vector2) -> bool:
	var shield_lv: int = RogueState.get_passive_level("shield")
	if shield_lv <= 0 or _shield_cd_timer > 0.0:
		return false
	var s_dir: Vector2 = get_shield_dir()
	var delta_vec: Vector2 = source_pos - global_position
	var attack_dir: Vector2 = delta_vec.normalized() if delta_vec.length_squared() > 0.01 else s_dir
	var half_ang: float = RogueState.get_shield_half_angle_rad(shield_lv)
	if absf(s_dir.angle_to(attack_dir)) > half_ang:
		return false

	_shield_cd_timer = RogueState.SHIELD_COOLDOWN
	_shield_flash_timer = 0.25
	_is_invincible = true
	_is_totem_shield = false
	_is_dash_shield = false
	_is_block_shield = true
	_invincible_timer = maxf(_invincible_timer, 0.22)

	var kb: float = RogueState.get_shield_knockback(shield_lv)
	var knock_r2: float = 52.0 * 52.0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		if global_position.distance_squared_to(enemy.global_position) <= knock_r2:
			var rel: Vector2 = enemy.global_position - global_position
			var rdir: Vector2 = rel.normalized() if rel.length_squared() > 0.01 else s_dir
			if absf(s_dir.angle_to(rdir)) <= half_ang + 0.35 and enemy.has_method("take_damage"):
				enemy.take_damage(maxi(1, shield_lv * 2), rdir * kb, Color(0.75, 0.90, 1.0), "melee")

	RogueAudio.play("shield_block", -3.0, 1.0, 0.06)
	RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -18), "盾牌格挡!", Color(0.72, 0.92, 1.0), "res://assets/textures/items/shield.png")
	queue_redraw()
	return true


func _draw() -> void:
	var shield_lv: int = RogueState.get_passive_level("shield")
	if shield_lv <= 0 and _shield_flash_timer <= 0.0:
		return
	var s_dir: Vector2 = get_shield_dir()
	var half_ang: float = RogueState.get_shield_half_angle_rad(maxi(1, shield_lv))
	var ready: bool = _shield_cd_timer <= 0.0

	draw_set_transform(Vector2.ZERO, s_dir.angle(), Vector2.ONE)
	if _shield_flash_timer > 0.0:
		var a_f: float = clampf(_shield_flash_timer / 0.25, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 15.0, -half_ang, half_ang, 18, Color(0.92, 0.98, 1.0, 0.92 * a_f), 3.0)
	elif ready:
		draw_arc(Vector2.ZERO, 13.0, -half_ang, half_ang, 18, Color(0.76, 0.90, 1.0, 0.62), 1.8)
		draw_texture_rect(SHIELD_TEX, Rect2(Vector2(7.0, -5.0), Vector2(10.0, 10.0)), false, Color(1.0, 1.0, 1.0, 0.92))
	else:
		draw_arc(Vector2.ZERO, 12.5, -half_ang, half_ang, 16, Color(0.55, 0.60, 0.68, 0.28), 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not ready and shield_lv > 0:
		var ratio: float = clampf(1.0 - _shield_cd_timer / RogueState.SHIELD_COOLDOWN, 0.0, 1.0)
		draw_rect(Rect2(Vector2(-8.0, -15.5), Vector2(16.0, 2.2)), Color(0.08, 0.10, 0.14, 0.80))
		draw_rect(Rect2(Vector2(-8.0, -15.5), Vector2(16.0 * ratio, 2.2)), Color(0.86, 0.88, 0.95, 0.90))


func _try_armor_enchant_nullify(dmg_kind: String) -> bool:
	var enchant_id: String = ""
	var notice_txt: String = ""
	var notice_col := Color.WHITE
	var pitch: float = 1.15
	if dmg_kind == "projectile" and RogueState.has_enchant("armor", "proj_prot"):
		enchant_id = "proj_prot"
		notice_txt = "弹射物无效!"
		notice_col = Color(0.45, 0.84, 1.0)
		pitch = 1.28
		_proj_swift_timer = 1.5
	elif dmg_kind == "explosion" and RogueState.has_enchant("armor", "blast_prot"):
		enchant_id = "blast_prot"
		notice_txt = "爆炸无效!"
		notice_col = Color(1.0, 0.72, 0.34)
		pitch = 0.96
	if enchant_id == "":
		return false
	if _enchant_notice_cd <= 0.0:
		_enchant_notice_cd = 0.45
		RogueAudio.play("shield_block", -8.0, pitch, 0.06)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -18), notice_txt, notice_col, "res://assets/textures/items/book_enchanted.png")
	return true


func _apply_hit(damage: int, source_pos: Vector2, knock_power: float = 95.0, dmg_kind: String = "melee") -> bool:
	if RogueState.is_game_over or RogueState.boss_victory_pending or _is_invincible:
		return false
	if _try_armor_enchant_nullify(dmg_kind):
		return false
	if _try_shield_block(source_pos):
		return false
	_is_invincible = true
	_is_totem_shield = false
	_is_dash_shield = false
	_is_block_shield = false
	_invincible_timer = INVINCIBLE_DURATION
	var push_dir: Vector2 = (global_position - source_pos).normalized()
	if push_dir.length_squared() < 0.01:
		push_dir = Vector2.UP
	_knockback = push_dir * knock_power
	var actual_damage: int = RogueState.calc_taken_damage(damage, dmg_kind)
	RogueAudio.play("player_hurt", -4.0, 1.0, 0.08)
	RogueState.spawn_floating_text.emit(global_position + Vector2(0, -10), "-%d" % actual_damage, Color(1.0, 0.3, 0.3))
	RogueState.take_damage(actual_damage)
	return true
