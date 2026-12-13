extends EnemyBase
## 苦力怕（含雷电充能转化为闪电苦力怕特性）：
## - 始终免疫雷电伤害（圣戟落雷/沉重碎星神锤雷击），受雷击立刻化身为高血高伤高速闪电苦力怕
## - 接近玩家触发引信（Tween 膨胀闪烁），引爆后对敌我双面造成大范围爆炸伤害

const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")
const CHARGED_SHEET: Texture2D = preload("res://assets/textures/entities/creeper_charged_sheet.png")
const FUSE_TIME: float = 1.0
const CHARGED_FUSE_TIME: float = 0.55
const TRIGGER_RADIUS: float = 30.0
const CHARGED_TRIGGER_RADIUS: float = 36.0
const CANCEL_RADIUS: float = 64.0
const EXPLOSION_RADIUS: float = 60.0
const CHARGED_EXPLOSION_MULT: float = 1.45
const EXPLOSION_PLAYER_DAMAGE: int = 6
const CHARGED_PLAYER_DAMAGE: int = 11
const EXPLOSION_ENEMY_DAMAGE: int = 45
const CHARGED_ENEMY_DAMAGE: int = 135
const CHARGED_HP_MULT: float = 2.2
const CHARGED_SPEED_MULT: float = 1.35

var is_charged: bool = false
var _ignited: bool = false
var _fuse_timer: float = FUSE_TIME
var _fuse_tween: Tween = null
var _arc_phase: float = 0.0


func is_immune_to(dmg_kind: String) -> bool:
	return dmg_kind == "lightning" or dmg_kind == "melee_lightning"


func _on_immune_hit(_dmg_kind: String) -> void:
	if not is_charged:
		become_charged()
	elif _immune_notice_timer <= 0.0:
		_immune_notice_timer = 0.55
		RogueState.spawn_floating_text.emit(global_position + Vector2(0, -16), "免疫雷电!", Color(0.45, 0.94, 1.0))
		RogueAudio.play("hit", -13.0, 1.55, 0.06)


func become_charged() -> void:
	if is_dead or is_charged:
		return
	is_charged = true
	max_hp = maxi(max_hp + 1, roundi(float(max_hp) * CHARGED_HP_MULT))
	hp = max_hp
	move_speed *= CHARGED_SPEED_MULT
	contact_damage += 1
	xp_drop = maxi(xp_drop + 2, xp_drop * 2)
	_refresh_dynamic_hp_bar()
	if sprite != null:
		sprite.texture = CHARGED_SHEET
	if _ignited:
		_fuse_timer = minf(_fuse_timer, CHARGED_FUSE_TIME)
		_play_fuse_tween(maxf(0.06, _fuse_timer))
	_restore_tint()
	queue_redraw()
	if is_inside_tree():
		RogueAudio.play("trident_thunder", -8.0, 1.25, 0.1)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -20), "雷电充能! 闪电苦力怕", Color(0.45, 0.94, 1.0), "res://assets/textures/items/starfall_mace.png")
		var effects := get_tree().get_first_node_in_group("effects_container")
		if effects == null:
			effects = get_tree().current_scene
		if effects != null:
			var wave := Node2D.new()
			wave.set_script(EXPLOSION_WAVE_SCRIPT)
			wave.global_position = global_position
			wave.z_index = 24
			effects.add_child(wave)
			wave.setup(30.0, Color(0.32, 0.85, 1.0), Color(0.75, 0.98, 1.0))


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	if is_charged:
		_arc_phase += delta * 10.0
		queue_redraw()
	if _ignited:
		if dist > CANCEL_RADIUS:
			_cancel_fuse()
			return to_player.normalized() * move_speed
		_fuse_timer -= delta
		# 引爆抖动感
		sprite.position = Vector2(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2))
		if _fuse_timer <= 0.0:
			_detonate()
		return Vector2.ZERO

	var trig_r: float = CHARGED_TRIGGER_RADIUS if is_charged else TRIGGER_RADIUS
	if dist <= trig_r:
		_start_fuse()
		return Vector2.ZERO
	return to_player.normalized().rotated(_wander_bias * 0.5) * move_speed


func _start_fuse() -> void:
	_ignited = true
	var f_time: float = CHARGED_FUSE_TIME if is_charged else FUSE_TIME
	_fuse_timer = f_time
	RogueAudio.play("creeper_fuse", -3.0, 1.35 if is_charged else 1.0, 0.03)
	_play_fuse_tween(f_time)


func _play_fuse_tween(f_time: float) -> void:
	if _fuse_tween != null:
		_fuse_tween.kill()
	_fuse_tween = create_tween()
	_fuse_tween.set_parallel(true)
	var target_scale: float = 1.56 if is_charged else 1.48
	_fuse_tween.tween_property(sprite, "scale", Vector2(target_scale, target_scale), f_time).set_trans(Tween.TRANS_SINE)
	# 高频光脉冲提示即将引爆
	var flash_seq := create_tween()
	var step_t: float = 0.06 if is_charged else 0.09
	var loops: int = maxi(1, int(floor(f_time / (step_t * 2.0))))
	flash_seq.set_loops(loops)
	flash_seq.tween_property(sprite, "modulate", Color(1.4, 2.5, 2.8, 1.0) if is_charged else Color(2.4, 2.4, 2.4, 1.0), step_t)
	flash_seq.tween_property(sprite, "modulate", Color.WHITE, step_t)
	_fuse_tween.tween_subtween(flash_seq)
	if RogueState.enemy_freeze_timer > 0.0:
		_fuse_tween.pause()


func _cancel_fuse() -> void:
	_ignited = false
	_fuse_timer = CHARGED_FUSE_TIME if is_charged else FUSE_TIME
	RogueAudio.stop_key("creeper_fuse")
	if _fuse_tween != null:
		_fuse_tween.kill()
		_fuse_tween = null
	sprite.scale = Vector2.ONE
	sprite.position = Vector2.ZERO
	_restore_tint()


func _on_freeze_state_changed(frozen: bool) -> void:
	if _fuse_tween != null and _fuse_tween.is_valid():
		if frozen:
			_fuse_tween.pause()
		else:
			_fuse_tween.play()


func _restore_tint() -> void:
	if RogueState.enemy_freeze_timer > 0.0:
		sprite.modulate = Color(0.55, 0.92, 1.45, 1.0)
		return
	if _ignited:
		return
	super._restore_tint()


func _die(last_hit_dmg: int, cause: String = "killed") -> void:
	if _ignited:
		RogueAudio.stop_key("creeper_fuse")
	if _fuse_tween != null:
		_fuse_tween.kill()
	super._die(last_hit_dmg, cause)


func _detonate() -> void:
	if is_dead or not is_inside_tree():
		return
	if RogueState.is_game_over or RogueState.boss_victory_pending:
		is_dead = true
		if _fuse_tween != null:
			_fuse_tween.kill()
		RogueAudio.stop_key("creeper_fuse")
		queue_free()
		return
	is_dead = true
	if _fuse_tween != null:
		_fuse_tween.kill()

	var base_rad: float = EXPLOSION_RADIUS * (CHARGED_EXPLOSION_MULT if is_charged else 1.0)
	var radius: float = base_rad * (1.15 if is_elite else 1.0)
	var p_dmg: int = (CHARGED_PLAYER_DAMAGE if is_charged else EXPLOSION_PLAYER_DAMAGE) + (2 if (is_elite and is_charged) else (1 if is_elite else 0))
	var e_dmg: int = CHARGED_ENEMY_DAMAGE if is_charged else EXPLOSION_ENEMY_DAMAGE
	RogueAudio.play("explode", -1.0 if is_charged else -2.0, 0.88 if is_charged else 1.0, 0.08)
	RogueState.trigger_camera_shake.emit(11.5 if is_charged else 8.5)

	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var wave := Node2D.new()
		wave.set_script(EXPLOSION_WAVE_SCRIPT)
		wave.global_position = global_position
		wave.z_index = 25
		effects.add_child(wave)
		if is_charged:
			wave.setup(radius, Color(0.32, 0.86, 1.0), Color(0.75, 0.98, 1.0))
		else:
			wave.setup(radius)

	var r2: float = radius * radius
	if _player != null and is_instance_valid(_player):
		if global_position.distance_squared_to(_player.global_position) <= r2:
			if _player.has_method("apply_explosion_damage"):
				_player.apply_explosion_damage(p_dmg, global_position)

	# 爆炸同时伤及并炸飞周围其它怪物
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy == self or not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		if global_position.distance_squared_to(enemy.global_position) <= r2:
			if enemy.has_method("take_damage"):
				var push: Vector2 = (enemy.global_position - global_position).normalized() * (195.0 if is_charged else 145.0)
				enemy.take_damage(e_dmg, push, Color(0.55, 0.95, 1.0) if is_charged else Color(1.0, 0.6, 0.2), "explosion")

	died.emit(self, global_position, "detonate")
	queue_free()


func _draw() -> void:
	if not is_charged:
		return
	var r_arc: float = 12.5 + 1.5 * sin(_arc_phase * 0.9)
	var pulse: float = 0.65 + 0.35 * sin(_arc_phase * 1.4)
	draw_arc(Vector2.ZERO, r_arc, _arc_phase * 0.35, _arc_phase * 0.35 + PI * 1.1, 12, Color(0.45, 0.92, 1.0, 0.82 * pulse), 1.4)
	draw_arc(Vector2.ZERO, r_arc, _arc_phase * 0.35 + PI, _arc_phase * 0.35 + PI * 2.1, 12, Color(0.78, 0.98, 1.0, 0.78 * pulse), 1.4)
