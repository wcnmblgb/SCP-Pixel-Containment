extends EnemyBase
## 10 分钟关底大 Boss（三头凋灵魔王）：灾厄式招式循环 AI
## 招式按顺序循环：① 预警冲刺突进 ② 环形骷髅弹幕 ③ 召唤僵尸护卫 ④ 扇形弹幕+区域轰炸
## 半血以下进入狂暴二阶段：招式更快、弹幕更密、召唤更多、远程护甲免疫
## 击杀后触发正式胜利结算

const WITHER_SKULL_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/wither_skull.tscn")
const ZOMBIE_SCENE: PackedScene = preload("res://rogue/scenes/enemies/zombie.tscn")
const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")
const WARNING_BLAST_SCRIPT: Script = preload("res://rogue/scripts/effects/warning_blast.gd")

var _hover_time: float = 0.0
var _is_enraged: bool = false

# --- 招式循环状态 ---
var _move_pattern: int = 0                 # 当前招式索引
var _pattern_timer: float = 1.6            # 招式间隔
var _telegraph_dir: Vector2 = Vector2.RIGHT
var _telegraph_time: float = 0.0           # 冲刺前摇倒计时
var _charge_time: float = 0.0              # 冲刺持续倒计时
var _charge_dir: Vector2 = Vector2.RIGHT
var _charge_speed: float = 0.0
var _recover_time: float = 0.0             # 冲刺后硬直
const PATTERN_ORDER: Array[String] = ["charge", "ring", "summon", "fan"]


func _ready() -> void:
	is_boss = true
	elite_kind = "boss"
	super._ready()
	_pattern_timer = 1.6


func is_immune_to(dmg_kind: String) -> bool:
	return _is_enraged and dmg_kind == "projectile"


func _on_immune_hit(_dmg_kind: String) -> void:
	if _immune_notice_timer <= 0.0:
		_immune_notice_timer = 0.45
		RogueState.spawn_floating_text.emit(global_position + Vector2(0, -18), "凋灵护甲免疫!", Color(0.50, 0.86, 1.0))
		RogueAudio.play("hit", -13.0, 1.65, 0.05)


func _check_enrage_armor() -> void:
	if not _is_enraged and hp > 0 and hp <= max_hp / 2:
		_is_enraged = true
		if _flash_timer <= 0.0:
			_restore_tint()
		RogueState.trigger_camera_shake.emit(6.0)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -24), "凋灵魔王开启凋灵护甲！招式全面强化！", Color(0.55, 0.88, 1.0), "res://assets/textures/items/wither_skull.png")
		queue_redraw()


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	_hover_time += delta
	sprite.position.y = sin(_hover_time * 3.4) * 3.5
	_check_enrage_armor()
	if _is_enraged:
		queue_redraw()

	# --- 冲刺招式进行中：前摇锁定 → 高速突进 → 硬直 ---
	if _telegraph_time > 0.0:
		_telegraph_time -= delta
		queue_redraw()
		if _telegraph_time <= 0.0:
			_launch_charge()  # 前摇结束，发动冲刺
		return Vector2.ZERO  # 前摇期间悬停蓄力
	if _charge_time > 0.0:
		_charge_time -= delta
		return _charge_dir * _charge_speed
	if _recover_time > 0.0:
		_recover_time -= delta
		return Vector2.ZERO  # 硬直窗口（玩家输出机会）

	# --- 招式循环调度 ---
	_pattern_timer -= delta
	if _pattern_timer <= 0.0:
		_cast_next_pattern(to_player)

	# 平时缓慢逼近玩家，保持压迫但不贴脸
	var dir: Vector2 = to_player.normalized()
	var spd: float = move_speed * (1.25 if _is_enraged else 0.9)
	if dist > 120.0:
		return dir * spd
	if dist < 56.0:
		return -dir * spd * 0.6  # 太近则后撤，保持中距离放招
	var tangent: Vector2 = Vector2(-dir.y, dir.x) * 0.5
	return tangent.normalized() * spd * 0.8


func _cast_next_pattern(to_player: Vector2) -> void:
	var pattern: String = PATTERN_ORDER[_move_pattern % PATTERN_ORDER.size()]
	_move_pattern += 1
	var interval: float = 2.1 if _is_enraged else 3.0
	match pattern:
		"charge":
			_begin_telegraph_charge(to_player)
			interval = 2.6 if _is_enraged else 3.4
		"ring":
			_shoot_ring_barrage()
		"summon":
			_summon_minions(3 if _is_enraged else 2)
			interval = 3.2 if _is_enraged else 4.2
		"fan":
			_shoot_barrage(to_player.normalized())
			_spawn_area_blasts()
	_pattern_timer = interval


func _begin_telegraph_charge(to_player: Vector2) -> void:
	_telegraph_dir = to_player.normalized()
	if _telegraph_dir.length_squared() < 0.01:
		_telegraph_dir = Vector2.RIGHT
	_telegraph_time = 0.55 if _is_enraged else 0.75
	RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -22), "凋灵突进！", Color(1.0, 0.35, 0.4), "")
	RogueAudio.play("wither_shoot", -10.0, 0.85, 0.05)


func _launch_charge() -> void:
	_charge_dir = _telegraph_dir
	_charge_speed = 360.0 if _is_enraged else 280.0
	_charge_time = 0.34 if _is_enraged else 0.28
	_recover_time = 0.6 if _is_enraged else 0.9
	RogueAudio.play("bow", -8.0, 1.3, 0.04)


func _shoot_ring_barrage() -> void:
	var container := _get_projectiles_container()
	if container == null:
		return
	var count: int = 14 if _is_enraged else 10
	var base_angle: float = randf() * TAU
	var dmg: int = 4 if _is_enraged else 3
	var spd: float = 128.0 if _is_enraged else 108.0
	for i in range(count):
		var skull: Area2D = WITHER_SKULL_SCENE.instantiate() as Area2D
		var shoot_dir: Vector2 = Vector2.from_angle(base_angle + TAU * float(i) / float(count))
		skull.global_position = global_position + shoot_dir * 14.0
		container.add_child(skull)
		skull.setup(shoot_dir, dmg, spd)
	RogueAudio.play("wither_shoot", -6.0, 1.0, 0.06)


func _shoot_barrage(aim_dir: Vector2) -> void:
	var container := _get_projectiles_container()
	if container == null:
		return
	var base_dir: Vector2 = aim_dir if aim_dir.length_squared() > 0.001 else Vector2.RIGHT
	var offsets_deg: Array = [-20.0, 0.0, 20.0]
	if _is_enraged:
		offsets_deg = [-34.0, -17.0, 0.0, 17.0, 34.0]
	var dmg: int = 4 if _is_enraged else 3
	var spd: float = 132.0 if _is_enraged else 115.0
	for deg in offsets_deg:
		var skull: Area2D = WITHER_SKULL_SCENE.instantiate() as Area2D
		var shoot_dir: Vector2 = base_dir.rotated(deg_to_rad(deg))
		skull.global_position = global_position + shoot_dir * 14.0
		container.add_child(skull)
		skull.setup(shoot_dir, dmg, spd)
	RogueAudio.play("wither_shoot", -6.0, 1.0, 0.06)


func _summon_minions(count: int) -> void:
	var parent := get_parent()
	if parent == null:
		return
	for i in range(count):
		var minion: Node2D = ZOMBIE_SCENE.instantiate() as Node2D
		var ang: float = TAU * float(i) / float(count) + randf_range(-0.3, 0.3)
		minion.global_position = global_position + Vector2.from_angle(ang) * randf_range(40.0, 64.0)
		parent.add_child(minion)
	RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -22), "凋灵召唤僵尸护卫！", Color(0.72, 0.92, 0.55), "res://assets/textures/entities/zombie_sheet.png")
	RogueAudio.play("zombie_hurt", -10.0, 0.8, 0.05)


func _spawn_area_blasts() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects == null:
		return
	var count: int = 4 if _is_enraged else 3
	var dmg: int = 5 if _is_enraged else 4
	for i in range(count):
		var blast := Node2D.new()
		blast.set_script(WARNING_BLAST_SCRIPT)
		var offset := Vector2.ZERO if i == 0 else Vector2.from_angle(randf() * TAU) * randf_range(36.0, 78.0)
		var pos: Vector2 = _player.global_position + offset
		var bnd: float = RogueState.ARENA_PLAYABLE_BOUND - 10.0
		blast.global_position = Vector2(clampf(pos.x, -bnd, bnd), clampf(pos.y, -bnd, bnd))
		blast.z_index = -1
		effects.add_child(blast)
		blast.setup(44.0, 0.95, dmg, Color(1.0, 0.16, 0.22))


func _get_projectiles_container() -> Node:
	var container := get_tree().get_first_node_in_group("projectiles_container")
	if container == null:
		container = get_tree().current_scene
	return container


func _draw() -> void:
	# 前摇预警：朝锁定方向画红色冲刺轨迹
	if _telegraph_time > 0.0:
		var len: float = 120.0
		var dir: Vector2 = _telegraph_dir
		var perp: Vector2 = Vector2(-dir.y, dir.x) * 9.0
		var end: Vector2 = dir * len
		draw_line(perp, end + perp, Color(1.0, 0.18, 0.22, 0.55), 2.0)
		draw_line(-perp, end - perp, Color(1.0, 0.18, 0.22, 0.55), 2.0)
		draw_polyline(PackedVector2Array([perp, end + perp, end - perp, -perp]), Color(1.0, 0.3, 0.3, 0.15), 1.0)
	if _is_enraged:
		var pulse: float = 0.72 + 0.28 * sin(_hover_time * 6.0)
		var r1: float = 25.0 + 1.5 * sin(_hover_time * 4.5)
		draw_circle(Vector2.ZERO, r1, Color(0.28, 0.65, 1.0, 0.16 * pulse))
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 32, Color(0.50, 0.85, 1.0, 0.82 * pulse), 2.2)
		draw_arc(Vector2.ZERO, r1 + 4.5, _hover_time * 2.4, _hover_time * 2.4 + PI * 1.45, 20, Color(0.82, 0.96, 1.0, 0.72 * pulse), 1.6)
		draw_arc(Vector2.ZERO, r1 + 4.5, _hover_time * 2.4 + PI, _hover_time * 2.4 + PI * 2.45, 20, Color(0.82, 0.96, 1.0, 0.72 * pulse), 1.6)


func _restore_tint() -> void:
	if RogueState.enemy_freeze_timer > 0.0:
		sprite.modulate = Color(0.55, 0.92, 1.45, 1.0)
	elif _burn_timer > 0.0:
		sprite.modulate = Color(1.32, 0.78, 0.45, 1.0)
	elif _slow_timer > 0.0:
		sprite.modulate = Color(0.55, 1.0, 0.55, 1.0)
	elif _is_enraged:
		sprite.modulate = Color(0.95, 1.05, 1.45, 1.0)
	else:
		sprite.modulate = Color.WHITE


func _on_damaged_hook() -> void:
	_check_enrage_armor()
	RogueState.boss_hp_changed.emit(hp, max_hp)


func _die(last_hit_dmg: int, cause: String = "killed") -> void:
	if is_dead:
		return
	is_dead = true
	RogueState.begin_boss_victory_transition()
	remove_from_group("enemy")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	RogueState.boss_active = false
	RogueState.boss_hp_changed.emit(0, max_hp)
	RogueState.register_kill(last_hit_dmg)
	died.emit(self, global_position, cause)
	RogueAudio.play("wither_death", -4.0, 1.0, 0.03)
	RogueState.trigger_camera_shake.emit(10.0)
	var boss_dia: int = RogueState.grant_boss_diamond_reward()
	if boss_dia > 0:
		RogueAudio.play("twinkle", -4.0, 1.05, 0.04)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -26), "凋灵魔王已被击败！+%d 钻石" % boss_dia, Color(1.0, 0.85, 0.25), "res://assets/textures/items/wither_skull.png")
	else:
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -26), "凋灵魔王已被击败！", Color(1.0, 0.85, 0.25), "res://assets/textures/items/wither_skull.png")

	_spawn_death_waves()

	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(1.8, 0.7, 2.0, 0.0), 1.05)
	tween.parallel().tween_property(sprite, "scale", Vector2(2.35, 2.35), 1.05)
	tween.finished.connect(_on_death_anim_finished)


func _spawn_death_waves() -> void:
	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects == null:
		return
	var big_wave := Node2D.new()
	big_wave.set_script(EXPLOSION_WAVE_SCRIPT)
	big_wave.global_position = global_position
	big_wave.z_index = 26
	effects.add_child(big_wave)
	big_wave.setup(105.0, Color(0.75, 0.28, 1.0), Color(1.0, 0.72, 1.0))


func _on_death_anim_finished() -> void:
	if is_inside_tree() and not RogueState.is_game_over:
		if RogueState.is_modal_open():
			RogueState.pending_victory_after_chest = true
		else:
			RogueState.finish_game(true)
	queue_free()
