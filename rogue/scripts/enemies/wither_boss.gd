extends EnemyBase
## 10 分钟关底大 Boss（三头凋灵魔王）：半血以下进入狂暴二阶段，发射扇形骷髅头弹幕；击杀后触发正式胜利结算

const WITHER_SKULL_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/wither_skull.tscn")
const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")
const WARNING_BLAST_SCRIPT: Script = preload("res://rogue/scripts/effects/warning_blast.gd")

var _hover_time: float = 0.0
var _shoot_timer: float = 1.4
var _blast_timer: float = 4.2
var _is_enraged: bool = false


func _ready() -> void:
	is_boss = true
	elite_kind = "boss"
	super._ready()
	_shoot_timer = 1.4
	_blast_timer = 4.0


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
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -24), "凋灵魔王开启凋灵护甲！免疫远程弹幕，狂暴强化！", Color(0.55, 0.88, 1.0), "res://assets/textures/items/wither_skull.png")
		queue_redraw()


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	_hover_time += delta
	sprite.position.y = sin(_hover_time * 3.4) * 3.5

	_check_enrage_armor()
	if _is_enraged:
		queue_redraw()

	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_shoot_timer = 1.45 if _is_enraged else 2.1
		_shoot_barrage(to_player.normalized())

	_blast_timer -= delta
	if _blast_timer <= 0.0:
		_blast_timer = 3.5 if _is_enraged else 5.0
		_spawn_area_blasts()

	var dir: Vector2 = to_player.normalized()
	var spd: float = move_speed * (1.42 if _is_enraged else 1.0)
	if dist > 95.0:
		return dir * spd
	if dist > 42.0:
		var tangent: Vector2 = Vector2(-dir.y, dir.x) * 0.42
		return (dir * 0.8 + tangent).normalized() * spd
	return dir * spd * 0.85


func _shoot_barrage(aim_dir: Vector2) -> void:
	var container := get_tree().get_first_node_in_group("projectiles_container")
	if container == null:
		container = get_tree().current_scene
	if container == null:
		return

	var base_dir: Vector2 = aim_dir if aim_dir.length_squared() > 0.001 else Vector2.RIGHT
	var offsets_deg: Array = [-18.0, 0.0, 18.0]
	if _is_enraged:
		offsets_deg = [-32.0, -16.0, 0.0, 16.0, 32.0]
	var dmg: int = 4 if _is_enraged else 3
	var spd: float = 132.0 if _is_enraged else 115.0

	for deg in offsets_deg:
		var skull: Area2D = WITHER_SKULL_SCENE.instantiate() as Area2D
		var shoot_dir: Vector2 = base_dir.rotated(deg_to_rad(deg))
		skull.global_position = global_position + shoot_dir * 14.0
		container.add_child(skull)
		skull.setup(shoot_dir, dmg, spd)

	RogueAudio.play("wither_shoot", -6.0, 1.0, 0.06)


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


func _draw() -> void:
	if not _is_enraged:
		return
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
