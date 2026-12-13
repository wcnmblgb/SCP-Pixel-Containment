extends WeaponBase
## 新武器：震荡重锤（蓄势重砸地面引发近战破甲冲击波与内圈 1.5x 粉碎暴击）

const COOLDOWNS: Array[float] = [2.50, 2.38, 2.25, 2.12, 2.00]
const DAMAGES: Array[float] = [22.0, 30.0, 40.0, 48.0, 62.0]
const RADII: Array[float] = [40.0, 45.0, 50.0, 55.0, 60.0]
const SLAM_COUNTS: Array[int] = [1, 1, 1, 2, 2]
const KNOCKBACKS: Array[float] = [170.0, 185.0, 200.0, 220.0, 245.0]


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	return COOLDOWNS[idx] * RogueState.cooldown_mult


func _try_fire() -> bool:
	var primary: Node2D = find_dense_cluster_target(180.0, 56.0)
	if primary == null:
		return false

	var idx: int = mini(weapon_level - 1, DAMAGES.size() - 1)
	var count: int = SLAM_COUNTS[idx]
	# 移速冲锋加成：移动速度越高，重锤落地粉碎威力越高（封顶 +35%）
	var spd_bonus: float = 1.0 + clampf((RogueState.speed_mult - 1.0) * 0.85, 0.0, 0.35)
	var dmg: int = calc_damage(DAMAGES[idx] * spd_bonus)
	var rad: float = calc_area(RADII[idx])
	var kb: float = KNOCKBACKS[idx]
	if get_projectiles_container() == null:
		return false

	_spawn_slam(primary.global_position, dmg, rad, kb)

	if count >= 2:
		var dir_from_player: Vector2 = (primary.global_position - global_position).normalized()
		if dir_from_player.length_squared() < 0.01:
			dir_from_player = Vector2.RIGHT
		var second_pos: Vector2 = global_position - dir_from_player * clampf(rad * 0.85, 36.0, 78.0)
		var back_enemy: Node2D = find_nearest_enemy(170.0)
		if back_enemy != null and back_enemy != primary:
			second_pos = back_enemy.global_position
		schedule_burst(0.16, func() -> void:
			if is_inside_tree() and not RogueState.is_game_over:
				_spawn_slam(second_pos, dmg, rad, kb)
		)
	return true


func _spawn_slam(pos: Vector2, dmg: int, rad: float, kb: float) -> void:
	if not is_inside_tree() or RogueState.is_game_over:
		return
	var container: Node = get_projectiles_container()
	if container == null or not is_instance_valid(container):
		return
	var slam := MaceSlamVfx.new()
	slam.setup(pos, dmg, rad, 0.50, kb, false)
	container.add_child(slam)
	RogueAudio.play("sweep", -9.0, 0.72, 0.06)
